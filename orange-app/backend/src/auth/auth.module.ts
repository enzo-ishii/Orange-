import { Module } from '@nestjs/common';
import { IdentitiesModule } from '../identities/identities.module.js';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { MailerService } from './mailer.service.js';
import { OAuthService } from './oauth.service.js';
import { ConsoleSender } from './phone/console.sender.js';
import { PhoneAuthController } from './phone/phone-auth.controller.js';
import { OTP_SENDER, PhoneAuthService } from './phone/phone-auth.service.js';
import { WhatsAppSender } from './phone/whatsapp.sender.js';

/** Código no terminal só com OTP_DEV_CONSOLE=true e fora de produção (nunca por esquecer o NODE_ENV). */
function otpSender() {
  const whatsapp = new WhatsAppSender();
  const dev = process.env.OTP_DEV_CONSOLE === 'true' && process.env.NODE_ENV !== 'production';
  return dev && !whatsapp.configured ? new ConsoleSender() : whatsapp;
}

@Module({
  imports: [IdentitiesModule],
  controllers: [AuthController, PhoneAuthController],
  providers: [AuthService, MailerService, OAuthService, PhoneAuthService, { provide: OTP_SENDER, useFactory: otpSender }],
  exports: [AuthService, MailerService],
})
export class AuthModule {}
