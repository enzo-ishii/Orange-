import { Logger } from '@nestjs/common';
import type { OtpSender } from './whatsapp.sender.js';

/** Só para rodar local: escreve o código no terminal em vez de mandar no WhatsApp. */
export class ConsoleSender implements OtpSender {
  readonly channel = 'console' as const;
  private readonly logger = new Logger('OTP');

  async send(phone: string, code: string) {
    this.logger.warn(`Código de ${phone}: ${code} (modo local, nada foi enviado)`);
  }
}
