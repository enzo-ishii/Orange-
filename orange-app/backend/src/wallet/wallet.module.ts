import { Body, Controller, Get, HttpCode, Module, Param, Post, Res, UseGuards } from '@nestjs/common';
import { IsIn, IsInt, IsOptional, IsString, Length, Max, Min } from 'class-validator';
import type { Response } from 'express';
import type { LedgerKind, User } from '../generated/prisma/client.js';
import { Auth, CurrentUser } from '../common/auth.js';
import { fail } from '../common/errors.js';
import { PrismaService } from '../database/prisma.service.js';
import { MachineKeyGuard } from './machine-key.guard.js';
import { WalletPassService } from './wallet-pass.service.js';

export const FOUNDERS_LIMIT = 1000;
const BOTTLE_CREDIT_CENTS = 100; // R$ 1,00 por garrafa devolvida

const KIND: Record<LedgerKind, string> = { CASHBACK: 'credit', SPEND: 'spend', BOTTLE_RETURN: 'bottle_return', ADJUSTMENT: 'adjust' };
const MACHINE_STATUS = { OPEN: 'online', CLOSED: 'offline', MAINTENANCE: 'maintenance' } as const;

class MachineTapDto {
  @IsString() @Length(32, 32)
  nfcId!: string;

  /** Id único do toque gerado pela máquina: reenvio com o mesmo id não credita/debita de novo. */
  @IsString() @Length(8, 64)
  requestId!: string;

  @IsIn(['spend', 'return'])
  action!: 'spend' | 'return';

  @IsOptional() @IsInt() @Min(1) @Max(100_000)
  amountCents?: number;

  @IsOptional() @IsInt() @Min(1) @Max(50)
  bottles?: number;
}

/** Saldo = soma do wallet_ledger (entra positivo, sai negativo). */
async function balanceCents(prisma: PrismaService, userId: string) {
  const agg = await prisma.walletLedgerEntry.aggregate({ where: { userId }, _sum: { amountCents: true } });
  return agg._sum.amountCents ?? 0;
}

@Controller()
export class WalletController {
  constructor(private readonly prisma: PrismaService, private readonly passes: WalletPassService) {}

  @Get('wallet')
  @Auth()
  async wallet(@CurrentUser() user: User) {
    const [balance, entries] = await Promise.all([
      balanceCents(this.prisma, user.id),
      this.prisma.walletLedgerEntry.findMany({ where: { userId: user.id }, orderBy: { createdAt: 'desc' }, take: 100 }),
    ]);
    return {
      balanceCents: balance,
      entries: entries.map((e) => ({ id: e.id, kind: KIND[e.kind], amountCents: e.amountCents, description: e.description, createdAt: e.createdAt })),
    };
  }

  /** Cartão Orange para a Apple Wallet (só identificação, lido por NFC; sem QR). */
  @Get('wallet/pass')
  @Auth()
  async pass(@CurrentUser() user: User, @Res() res: Response) {
    const buffer = await this.passes.build(user, await balanceCents(this.prisma, user.id));
    res.setHeader('Content-Type', 'application/vnd.apple.pkpass');
    res.setHeader('Content-Disposition', 'attachment; filename="orange.pkpass"');
    res.send(buffer);
  }

  @Get('founders')
  async founders() {
    const taken = await this.prisma.user.count({ where: { foundersNumber: { not: null } } });
    return { total: FOUNDERS_LIMIT, taken, available: Math.max(0, FOUNDERS_LIMIT - taken) };
  }

  @Get('machines')
  async machines() {
    const list = await this.prisma.machine.findMany({ orderBy: { name: 'asc' } });
    return {
      machines: list.map((m) => ({
        id: m.id, name: m.name, address: m.address, lat: m.latitude, lng: m.longitude, status: MACHINE_STATUS[m.status],
        hours: m.hours, hasJuice: m.hasJuice, acceptsReturns: m.acceptsReturns, bottlesAvailable: m.bottlesAvailable,
      })),
    };
  }

  /** Leitor da máquina leu o cartão Orange (header X-Machine-Key). */
  @Post('machines/:id/tap')
  @HttpCode(200)
  @UseGuards(MachineKeyGuard)
  async tap(@Param('id') machineId: string, @Body() dto: MachineTapDto) {
    const user = await this.prisma.user.findUnique({ where: { cardNfcId: dto.nfcId } });
    if (!user) fail(404, 'not_found', 'Cartão não encontrado.');
    const requestId = `${machineId}:${dto.requestId}`;
    const done = await this.prisma.walletLedgerEntry.findUnique({ where: { requestId } });
    if (!done) {
      await this.prisma.$transaction(async (tx) => {
        // Trava a linha do usuário: dois toques ao mesmo tempo não gastam o saldo duas vezes.
        await tx.$queryRaw`SELECT id FROM users WHERE id = ${user.id} FOR UPDATE`;
        if (dto.action === 'return') {
          const n = dto.bottles ?? 1;
          await tx.walletLedgerEntry.create({
            data: { userId: user.id, kind: 'BOTTLE_RETURN', amountCents: n * BOTTLE_CREDIT_CENTS, description: n > 1 ? `${n} garrafas devolvidas` : '1 garrafa devolvida', machineId, requestId },
          });
          return;
        }
        const amount = dto.amountCents ?? 0;
        const agg = await tx.walletLedgerEntry.aggregate({ where: { userId: user.id }, _sum: { amountCents: true } });
        if (amount <= 0 || amount > (agg._sum.amountCents ?? 0)) fail(409, 'insufficient_balance', 'Saldo insuficiente.');
        await tx.walletLedgerEntry.create({ data: { userId: user.id, kind: 'SPEND', amountCents: -amount, description: 'Usado na máquina', machineId, requestId } });
      });
    }
    return { name: user.name, balanceCents: await balanceCents(this.prisma, user.id) };
  }
}

@Module({ controllers: [WalletController], providers: [WalletPassService, MachineKeyGuard] })
export class WalletModule {}
