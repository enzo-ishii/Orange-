import { Body, Controller, Get, Module, Param, Patch, Query } from '@nestjs/common';
import { IsIn } from 'class-validator';
import type { User, UserRole } from '../generated/prisma/client.js';
import { Auth, CurrentUser } from '../common/auth.js';
import { fail } from '../common/errors.js';
import { paging } from '../common/paging.js';
import { ROLE_RANK, userView } from '../common/user-view.js';
import { PrismaService } from '../database/prisma.service.js';
import { PaymentsModule } from '../payments/payments.module.js';
import { PaymentsService } from '../payments/payments.service.js';

class ChangeRoleDto {
  @IsIn(['customer', 'staff', 'manager', 'owner'])
  role!: string;
}

/**
 * Painel adm (mesmo login do app). O papel é conferido aqui no servidor em toda rota.
 * Pedidos, retiradas, estoque e cupons entram com a loja (fase 2); assinaturas com o módulo de pagamentos.
 */
@Controller('admin')
export class AdminController {
  constructor(private readonly prisma: PrismaService, private readonly payments: PaymentsService) {}

  @Get('summary')
  @Auth('STAFF')
  async summary(@CurrentUser() user: User) {
    const openTickets = await this.prisma.supportTicket.count({ where: { status: { in: ['OPEN', 'IN_PROGRESS'] } } });
    return {
      salesTodayCents: ROLE_RANK[user.role] >= ROLE_RANK.MANAGER ? 0 : null, // staff não vê faturamento
      ordersPending: 0,
      pickupsToday: 0,
      pickups: [],
      openTickets,
    };
  }

  @Get('customers')
  @Auth('STAFF')
  async customers(@Query('q') q?: string, @Query('page') page?: string) {
    const p = paging(page);
    const term = q?.trim();
    const where = {
      role: 'CUSTOMER' as const,
      ...(term ? { OR: [{ name: { contains: term } }, { phone: { contains: term } }, { email: { contains: term } }] } : {}),
    };
    const [rows, total] = await Promise.all([
      this.prisma.user.findMany({
        where, orderBy: { createdAt: 'desc' }, skip: p.skip, take: p.take,
        include: { _count: { select: { tickets: { where: { status: { in: ['OPEN', 'IN_PROGRESS'] } } } } } },
      }),
      this.prisma.user.count({ where }),
    ]);
    return {
      customers: rows.map((u) => ({
        id: u.id, name: u.name, subtitle: u.phone ?? u.email, state: u._count.tickets > 0 ? 'support' : 'none',
      })),
      page: p.page, pageSize: p.pageSize, total,
    };
  }

  @Get('customers/:id')
  @Auth('STAFF')
  async customer(@Param('id') id: string) {
    const u = await this.prisma.user.findFirst({
      where: { id, role: 'CUSTOMER' },
      include: { tickets: { orderBy: { updatedAt: 'desc' }, take: 20 } },
    });
    if (!u) fail(404, 'not_found', 'Cliente não encontrado.');
    const [balance, sub] = await Promise.all([
      this.prisma.walletLedgerEntry.aggregate({ where: { userId: id }, _sum: { amountCents: true } }),
      this.payments.adminView(id),
    ]);
    return {
      customer: {
        id: u.id, name: u.name, phone: u.phone, email: u.email, foundersNumber: u.foundersNumber, createdAt: u.createdAt,
        plan: sub.plan, subscriptionPaused: sub.subscriptionPaused, walletBalanceCents: balance._sum.amountCents ?? 0, orders: [],
        tickets: u.tickets.map((t) => ({ id: t.id, subject: t.subject, status: t.status.toLowerCase(), createdAt: t.createdAt })),
      },
    };
  }

  @Get('team')
  @Auth('OWNER')
  async team() {
    const members = await this.prisma.user.findMany({ where: { role: { not: 'CUSTOMER' } }, orderBy: { createdAt: 'asc' } });
    return { members: members.map((m) => ({ id: m.id, name: m.name, phone: m.phone, email: m.email, role: m.role.toLowerCase() })) };
  }

  /** Só o dono troca papéis, e nunca o próprio (evita ficar sem nenhum dono). */
  @Patch('team/:userId')
  @Auth('OWNER')
  async changeRole(@CurrentUser() me: User, @Param('userId') userId: string, @Body() body: ChangeRoleDto) {
    if (userId === me.id) fail(409, 'conflict', 'Você não pode trocar o seu próprio papel.');
    const updated = await this.prisma.user.update({ where: { id: userId }, data: { role: body.role.toUpperCase() as UserRole } });
    if (updated.role === 'CUSTOMER') await this.prisma.authSession.deleteMany({ where: { userId } }); // tira o acesso na hora
    return { member: userView(updated) };
  }
}

@Module({ imports: [PaymentsModule], controllers: [AdminController] })
export class AdminModule {}
