import { Body, Controller, Delete, Get, HttpCode, Ip, Param, Post, Req, Res, UseGuards } from '@nestjs/common';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { IsEmail, IsString, Length, Matches, MaxLength } from 'class-validator';
import { randomBytes } from 'node:crypto';
import type { Request, Response } from 'express';
import type { User } from '../generated/prisma/client.js';
import { Auth, CurrentUser, SessionService, sha256 } from '../common/auth.js';
import { fail } from '../common/errors.js';
import { userView } from '../common/user-view.js';
import { PrismaService } from '../database/prisma.service.js';
import { EmailOtpService } from './email-otp.service.js';
import { IdentitiesService } from './identities.service.js';
import { issueSession, optionalUser } from './session-issue.js';

const HANDOFF_TTL_S = 60;

class EmailStartDto {
  @IsEmail({}, { message: 'E-mail inválido.' }) @MaxLength(254)
  email!: string;
}

class EmailVerifyDto extends EmailStartDto {
  @Matches(/^\d{6}$/, { message: 'O código tem 6 números.' })
  code!: string;
}

class HandoffRedeemDto {
  @IsString() @Length(43, 43)
  code!: string;
}

/** `cardReplaced: true` = a conta logada foi juntada em outra e o cartão Orange dela mudou: o app avisa e atualiza a Wallet. */
export const linkedView = (before: User, after: User) => ({ user: userView(after), linked: true, cardReplaced: before.cardNfcId !== after.cardNfcId });

const norm = (email: string) => email.trim().toLowerCase();

/** Entrar/vincular por código no e-mail e passar a sessão do app para o site. */
@Controller('auth')
@UseGuards(ThrottlerGuard)
export class IdentityAuthController {
  constructor(
    private readonly emailOtp: EmailOtpService,
    private readonly identities: IdentitiesService,
    private readonly sessions: SessionService,
    private readonly prisma: PrismaService,
  ) {}

  @Post('email/start')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 5 } })
  emailStart(@Body() body: EmailStartDto, @Ip() ip: string) {
    return this.emailOtp.start(norm(body.email), ip);
  }

  /** Sem sessão: entra. Com sessão: vincula o e-mail (ex.: "Já comprou pelo site?" no app). */
  @Post('email/verify')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 10 } })
  async emailVerify(@Body() body: EmailVerifyDto, @Req() req: Request, @Res({ passthrough: true }) res: Response) {
    const email = norm(body.email);
    await this.emailOtp.consume(email, body.code);
    const current = await optionalUser(this.sessions, req);
    if (current) return linkedView(current, await this.identities.link(current, 'email', email));
    const { user, isNew } = await this.identities.signIn('email', email);
    return issueSession(this.sessions, req, res, user, { isNew });
  }

  /** App logado → código de uso único (60 s) para abrir o site já logado. */
  @Post('handoff')
  @HttpCode(200)
  @Auth()
  async handoff(@CurrentUser() user: User) {
    // Equipe entra no painel web com senha + MFA; a sessão do app (só WhatsApp) não vira cookie do painel.
    if (user.role !== 'CUSTOMER') fail(403, 'forbidden', 'Contas da equipe entram no site com senha e verificação em duas etapas.');
    const code = randomBytes(32).toString('base64url');
    await this.prisma.handoffCode.deleteMany({ where: { OR: [{ userId: user.id }, { expiresAt: { lte: new Date() } }] } });
    await this.prisma.handoffCode.create({ data: { codeHash: sha256(code), userId: user.id, expiresAt: new Date(Date.now() + HANDOFF_TTL_S * 1000) } });
    return { code, expiresIn: HANDOFF_TTL_S };
  }

  /** Site troca o código por cookie de sessão (sempre sessão web de 12 h). */
  @Post('handoff/redeem')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 10 } })
  async redeem(@Body() body: HandoffRedeemDto, @Req() req: Request, @Res({ passthrough: true }) res: Response) {
    const row = await this.prisma.handoffCode.findUnique({ where: { codeHash: sha256(body.code) }, include: { user: true } });
    const used = row ? await this.prisma.handoffCode.deleteMany({ where: { id: row.id } }) : { count: 0 };
    if (!row || used.count !== 1 || row.expiresAt <= new Date()) fail(410, 'code_expired', 'Esse link venceu. Abra de novo pelo app.');
    req.headers['x-client'] = 'web';
    return issueSession(this.sessions, req, res, row.user);
  }
}

/** Formas de entrar da conta logada. */
@Controller('me/identities')
@Auth()
export class IdentitiesController {
  constructor(private readonly identities: IdentitiesService) {}

  @Get()
  list(@CurrentUser() user: User) {
    return this.identities.list(user);
  }

  @Delete(':id')
  @HttpCode(204)
  async remove(@CurrentUser() user: User, @Param('id') id: string) {
    await this.identities.remove(user, id);
  }
}
