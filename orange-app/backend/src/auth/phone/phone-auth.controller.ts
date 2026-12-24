import { Body, Controller, HttpCode, Ip, Post, Req, Res, UseGuards } from '@nestjs/common';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import type { Request, Response } from 'express';
import { SessionService } from '../../common/auth.js';
import { linkedView } from '../../identities/identities.controller.js';
import { IdentitiesService } from '../../identities/identities.service.js';
import { issueSession, optionalUser } from '../../identities/session-issue.js';
import { PhoneStartDto, PhoneVerifyDto } from './phone.dto.js';
import { PhoneAuthService } from './phone-auth.service.js';

@Controller('auth/phone')
@UseGuards(ThrottlerGuard)
export class PhoneAuthController {
  constructor(
    private readonly phoneAuth: PhoneAuthService,
    private readonly identities: IdentitiesService,
    private readonly sessions: SessionService,
  ) {}

  @Post('start')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 5 } })
  start(@Body() body: PhoneStartDto, @Ip() ip: string) {
    return this.phoneAuth.start(body.phone, ip);
  }

  /** Sem sessão: entra. Com sessão (app ou site): vincula o telefone à conta, ou junta contas. */
  @Post('verify')
  @HttpCode(200)
  @Throttle({ default: { ttl: 60_000, limit: 10 } })
  async verify(@Body() body: PhoneVerifyDto, @Req() req: Request, @Res({ passthrough: true }) res: Response) {
    await this.phoneAuth.consume(body.phone, body.code);
    const current = await optionalUser(this.sessions, req);
    if (current) return linkedView(current, await this.identities.link(current, 'phone', body.phone));
    const { user, isNew, suggestedEmail } = await this.identities.signIn('phone', body.phone);
    return issueSession(this.sessions, req, res, user, { isNew, suggestedEmail });
  }
}
