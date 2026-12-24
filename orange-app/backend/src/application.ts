import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import type { NextFunction, Request, Response } from 'express';
import { AppModule } from './app.module.js';
import { ErrorFilter, validationError } from './common/errors.js';

/** Origens do site/painel web, separadas por vírgula (ex.: "https://bebaorange.com,https://app.bebaorange.com"). */
const origins = (process.env.FRONTEND_URLS ?? process.env.FRONTEND_URL ?? 'http://localhost:3000')
  .split(',').map((o) => o.trim().replace(/\/$/, '')).filter(Boolean);

/** Rotas que recebem POST de outro domínio de propósito. */
const CROSS_SITE_OK = ['/api/auth/oauth/apple/callback'];

/**
 * Proteção contra CSRF: escrita com cookie (web) só vale vinda de uma origem nossa.
 * App (Bearer) e máquinas (X-Machine-Key) não usam cookie e passam direto.
 */
function sameOriginForCookies(req: Request, res: Response, next: NextFunction) {
  const unsafe = !['GET', 'HEAD', 'OPTIONS'].includes(req.method);
  const usesCookie = Boolean(req.headers.cookie) && !req.headers.authorization;
  const origin = req.headers.origin?.replace(/\/$/, '');
  if (unsafe && usesCookie && origin && !origins.includes(origin) && !CROSS_SITE_OK.includes(req.path)) {
    res.status(403).json({ error: { code: 'forbidden', message: 'Origem não permitida.' } });
    return;
  }
  next();
}

async function bootstrap() {
  const app = await NestFactory.create(AppModule, { rawBody: true }); // rawBody: assinatura do webhook da Meta (bot)

  app.enableCors({ origin: origins, credentials: true });
  app.use(sameOriginForCookies);

  if (process.env.NODE_ENV === 'production') {
    const hops = Number(process.env.TRUST_PROXY_HOPS ?? 1);
    app.getHttpAdapter().getInstance().set('trust proxy', Number.isInteger(hops) && hops >= 0 ? hops : 1);
  }

  app.useGlobalPipes(new ValidationPipe({
    whitelist: true,
    forbidNonWhitelisted: true,
    transform: true,
    exceptionFactory: validationError,
  }));
  app.useGlobalFilters(new ErrorFilter());
  app.enableShutdownHooks();

  app.setGlobalPrefix('api');
  const port = Number(process.env.PORT ?? 4000);
  await app.listen(port);
}

bootstrap();
