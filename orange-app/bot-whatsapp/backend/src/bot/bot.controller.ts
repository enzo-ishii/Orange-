import { Body, Controller, ForbiddenException, Get, Header, Headers, HttpCode, Ip, Post, Query, Req, UseGuards, type RawBodyRequest } from '@nestjs/common';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { IsBoolean, IsInt, IsOptional, IsString, IsUUID, Length, Matches, Max, Min } from 'class-validator';
import type { Request } from 'express';
import type { User } from '../generated/prisma/client.js';
import { Auth, CurrentUser } from '../common/auth.js';
import { fail } from '../common/errors.js';
import { assinaturaValida } from './bot.logic.js';
import { BotService } from './bot.service.js';
import { PendenciasService } from './pendencias.service.js';
import { WaLoginService } from './wa-login.service.js';

class ConferirLoginDto {
  @IsUUID() loginId!: string;
  @IsString() @Length(20, 64) pollKey!: string;
}

class ConsentimentoDto {
  @IsBoolean() aceitaNovidades!: boolean;
}

class NovidadeDto {
  @Matches(/^[a-z0-9_]{1,512}$/, { message: 'Nome de template aprovado na Meta.' }) template!: string;
  @IsString() @Length(1, 900) texto!: string;
  @IsOptional() @IsInt() @Min(1) @Max(1000) limite?: number;
}

@Controller()
@UseGuards(ThrottlerGuard)
export class BotController {
  private readonly verifyToken = process.env.WHATSAPP_WEBHOOK_VERIFY_TOKEN ?? '';
  private readonly appSecret = process.env.WHATSAPP_APP_SECRET ?? '';

  constructor(private readonly bot: BotService, private readonly login: WaLoginService, private readonly pendencias: PendenciasService) {}

  /** A Meta chama uma vez ao cadastrar o webhook. */
  @Get('bot/webhook')
  @Header('Content-Type', 'text/plain')
  verificar(@Query('hub.mode') modo: string, @Query('hub.verify_token') token: string, @Query('hub.challenge') desafio: string) {
    if (modo !== 'subscribe' || !this.verifyToken || token !== this.verifyToken) throw new ForbiddenException();
    return desafio;
  }

  /** Mensagens que chegam no número da Orange. Responde 200 na hora e processa depois. */
  @Post('bot/webhook')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 600 } })
  receber(@Req() req: RawBodyRequest<Request>, @Headers('x-hub-signature-256') assinatura?: string) {
    // Sem assinatura só com BOT_WEBHOOK_SEM_ASSINATURA=true e fora de produção (teste local, nunca por esquecimento).
    const local = process.env.BOT_WEBHOOK_SEM_ASSINATURA === 'true' && process.env.NODE_ENV !== 'production';
    if (!local && !assinaturaValida(req.rawBody ?? Buffer.alloc(0), assinatura, this.appSecret)) fail(401, 'unauthenticated', 'Assinatura inválida.');
    void this.bot.processar(req.body);
    return 'ok';
  }

  /** Login sem custo: devolve o link wa.me com o código já escrito. */
  @Post('auth/whatsapp/start')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 5 } })
  iniciar(@Ip() ip: string) {
    return this.login.iniciar(ip);
  }

  /** O app pergunta até a pessoa mandar a mensagem. */
  @Post('auth/whatsapp/check')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 60 } })
  conferir(@Body() body: ConferirLoginDto) {
    return this.login.conferir(body.loginId, body.pollKey);
  }

  /** Caixinha "quero receber novidades no WhatsApp" do cadastro. Também dispara as boas-vindas. */
  @Post('account/whatsapp')
  @HttpCode(200)
  @Auth()
  consentimento(@CurrentUser() user: User, @Body() body: ConsentimentoDto) {
    if (!user.phone) fail(422, 'no_phone', 'Cadastre um celular primeiro.');
    return this.bot.aoCadastrar(user.phone, user.name, body.aceitaNovidades);
  }

  @Get('admin/bot/pendencias')
  @Auth('STAFF')
  async pendenciasAbertas() {
    return { items: await this.pendencias.abertas() };
  }

  @Post('admin/bot/novidade')
  @HttpCode(200)
  @Auth('OWNER')
  novidade(@Body() body: NovidadeDto) {
    return this.bot.mandarNovidade(body.template, body.texto, body.limite);
  }
}
