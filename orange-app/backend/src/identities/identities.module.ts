import { Module } from '@nestjs/common';
import { EmailOtpService } from './email-otp.service.js';
import { IdentitiesController, IdentityAuthController } from './identities.controller.js';
import { IdentitiesService } from './identities.service.js';

/** Integração app + site: uma conta, várias formas de entrar (codigo/integracao-site/). */
@Module({
  controllers: [IdentityAuthController, IdentitiesController],
  providers: [IdentitiesService, EmailOtpService],
  exports: [IdentitiesService],
})
export class IdentitiesModule {}
