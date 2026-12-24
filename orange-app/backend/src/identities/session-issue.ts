import type { Request, Response } from 'express';
import type { User } from '../generated/prisma/client.js';
import { APP_SESSION_TTL_MS, SESSION_COOKIE_NAME, SessionService, WEB_SESSION_TTL_MS, tokenFrom } from '../common/auth.js';
import { userView } from '../common/user-view.js';

export const isWeb = (req: Request) => req.headers['x-client'] === 'web';

/** Usuário da sessão, se houver uma válida (rotas que funcionam logado ou não). */
export async function optionalUser(sessions: SessionService, req: Request): Promise<User | null> {
  const token = tokenFrom(req);
  if (!token) return null;
  try { return await sessions.user(token); } catch { return null; }
}

/**
 * Abre a sessão: no app devolve o token (Bearer, 180 dias); no site (`X-Client: web`)
 * grava o cookie HttpOnly de 12 h e não expõe o token ao JavaScript.
 */
export async function issueSession(sessions: SessionService, req: Request, res: Response, user: User, extra: Record<string, unknown> = {}) {
  if (isWeb(req)) {
    const { token, expiresAt } = await sessions.create(user.id, WEB_SESSION_TTL_MS);
    res.cookie(SESSION_COOKIE_NAME, token, {
      httpOnly: true, secure: process.env.NODE_ENV === 'production', sameSite: 'lax', path: '/',
      expires: expiresAt, ...(process.env.SESSION_COOKIE_DOMAIN ? { domain: process.env.SESSION_COOKIE_DOMAIN } : {}),
    });
    return { user: userView(user), ...extra };
  }
  // Equipe fica com 12 h também no app; cliente, ~6 meses.
  const { token } = await sessions.create(user.id, user.role === 'CUSTOMER' ? APP_SESSION_TTL_MS : WEB_SESSION_TTL_MS);
  return { token, user: userView(user), ...extra };
}
