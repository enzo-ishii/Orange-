import {
  applyDecorators, CanActivate, createParamDecorator, ExecutionContext, Global, Injectable, Module, SetMetadata, UseGuards,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { createHash, randomBytes } from 'node:crypto';
import type { Request } from 'express';
import type { User } from '../generated/prisma/client.js';
import { PrismaService } from '../database/prisma.service.js';
import { fail } from './errors.js';
import { DbRole, ROLE_RANK } from './user-view.js';

export const SESSION_COOKIE_NAME = 'orange_session';
export const APP_SESSION_TTL_MS = 180 * 24 * 3600_000; // app: ~6 meses
export const WEB_SESSION_TTL_MS = 12 * 3600_000;        // site/painel web: 12 h

export const sha256 = (s: string) => createHash('sha256').update(s).digest('hex');

export function readCookie(header: string | undefined, name: string) {
  const item = header?.split(';').map((p) => p.trim()).find((p) => p.startsWith(`${name}=`));
  if (!item) return null;
  try { return decodeURIComponent(item.slice(name.length + 1)); } catch { return null; }
}

/** Token da sessão: Bearer (app) ou cookie (web). */
export function tokenFrom(req: Request) {
  const h = req.headers.authorization ?? '';
  return h.startsWith('Bearer ') ? h.slice(7).trim() : readCookie(req.headers.cookie, SESSION_COOKIE_NAME);
}

/** Sessões de app e web na mesma tabela (auth_sessions), token guardado só como sha256. */
@Injectable()
export class SessionService {
  constructor(private readonly prisma: PrismaService) {}

  async create(userId: string, ttlMs = APP_SESSION_TTL_MS) {
    const token = randomBytes(32).toString('base64url');
    const expiresAt = new Date(Date.now() + ttlMs);
    await this.prisma.authSession.deleteMany({ where: { userId, expiresAt: { lte: new Date() } } });
    await this.prisma.authSession.create({ data: { tokenHash: sha256(token), userId, expiresAt } });
    return { token, expiresAt };
  }

  async user(token: string): Promise<User> {
    const s = await this.prisma.authSession.findUnique({ where: { tokenHash: sha256(token) }, include: { user: true } });
    if (!s || s.expiresAt <= new Date()) fail(401, 'unauthenticated', 'Entre de novo na sua conta.');
    return s.user;
  }

  revoke(token: string) {
    return this.prisma.authSession.deleteMany({ where: { tokenHash: sha256(token) } });
  }

  revokeAll(userId: string) {
    return this.prisma.authSession.deleteMany({ where: { userId } });
  }
}

const MIN_ROLE = 'orange:minRole';
export type AuthedRequest = Request & { user: User };

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(private readonly sessions: SessionService, private readonly reflector: Reflector) {}

  async canActivate(ctx: ExecutionContext) {
    const req = ctx.switchToHttp().getRequest<AuthedRequest>();
    const token = tokenFrom(req);
    if (!token) fail(401, 'unauthenticated', 'Entre na sua conta.');
    const user = await this.sessions.user(token);
    const min = this.reflector.getAllAndOverride<DbRole>(MIN_ROLE, [ctx.getHandler(), ctx.getClass()]) ?? 'CUSTOMER';
    if (ROLE_RANK[user.role] < ROLE_RANK[min]) fail(403, 'forbidden', 'Você não tem permissão para isso.');
    req.user = user;
    return true;
  }
}

/** `@Auth()` exige login; `@Auth('MANAGER')` exige esse papel ou maior. Conferido no servidor. */
export const Auth = (min: DbRole = 'CUSTOMER') => applyDecorators(SetMetadata(MIN_ROLE, min), UseGuards(AuthGuard));

/** Usuário logado (do banco) no handler. */
export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext) => ctx.switchToHttp().getRequest<AuthedRequest>().user);

@Global()
@Module({ providers: [SessionService, AuthGuard], exports: [SessionService, AuthGuard] })
export class CommonModule {}
