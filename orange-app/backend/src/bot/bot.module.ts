import { Module } from '@nestjs/common';
import { BotController } from './bot.controller.js';
import { BotService } from './bot.service.js';
import { PendenciasService } from './pendencias.service.js';
import { WaLoginService } from './wa-login.service.js';
import { WhatsAppClient } from './whatsapp.client.js';

@Module({
  controllers: [BotController],
  providers: [BotService, PendenciasService, WaLoginService, { provide: WhatsAppClient, useFactory: () => new WhatsAppClient() }],
  exports: [BotService],
})
export class BotModule {}
