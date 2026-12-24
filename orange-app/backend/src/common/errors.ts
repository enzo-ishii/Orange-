import { ArgumentsHost, Catch, ExceptionFilter, HttpException, HttpStatus, Logger, ValidationError } from '@nestjs/common';
import type { Response } from 'express';
import { Prisma } from '../generated/prisma/client.js';

const CODE_BY_STATUS: Record<number, string> = {
  400: 'bad_request', 401: 'unauthenticated', 403: 'forbidden', 404: 'not_found', 409: 'conflict',
  410: 'gone', 422: 'validation', 429: 'rate_limited', 501: 'not_configured', 503: 'unavailable',
};
const DEFAULT_MESSAGE: Record<number, string> = {
  401: 'Entre de novo na sua conta.', 403: 'Você não tem permissão para isso.', 404: 'Não encontrado.',
  429: 'Muitas tentativas. Espere um pouco.', 500: 'Algo deu errado. Tente de novo.',
};

/** Lança um erro no formato do contrato: { error: { code, message } }. */
export function fail(status: number, code: string, message: string): never {
  throw new HttpException({ code, message }, status);
}

/** ValidationPipe → 422 com `fields`. */
export function validationError(errors: ValidationError[]) {
  const fields: Record<string, string> = {};
  for (const e of errors) fields[e.property] = Object.values(e.constraints ?? {})[0] ?? 'inválido';
  return new HttpException({ code: 'validation', message: 'Confira os campos.', fields }, HttpStatus.UNPROCESSABLE_ENTITY);
}

@Catch()
export class ErrorFilter implements ExceptionFilter {
  private readonly logger = new Logger('Erro');

  catch(exception: unknown, host: ArgumentsHost) {
    const res = host.switchToHttp().getResponse<Response>();
    let status = 500;
    let body: { code?: string; message?: string; fields?: Record<string, string> } = {};

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const r = exception.getResponse();
      body = typeof r === 'string' ? { message: r } : (r as typeof body);
      if (Array.isArray(body.message)) body.message = body.message[0];
    } else if (exception instanceof Prisma.PrismaClientKnownRequestError && ['P2025', 'P2002'].includes(exception.code)) {
      status = exception.code === 'P2025' ? 404 : 409;
    } else {
      this.logger.error(exception instanceof Error ? exception.stack : String(exception));
    }

    const code = body.code ?? CODE_BY_STATUS[status] ?? 'internal';
    // Mensagens técnicas do Nest (em inglês) não vão pra tela.
    const message = body.code && body.message ? body.message : DEFAULT_MESSAGE[status] ?? body.message ?? DEFAULT_MESSAGE[500];
    res.status(status).json({ error: { code, message, ...(body.fields ? { fields: body.fields } : {}) } });
  }
}
