import { Inject, Injectable, Logger } from '@nestjs/common';
import { randomInt, timingSafeEqual } from 'node:crypto';
import { PrismaService } from '../../database/prisma.service.js';
import { sha256 } from '../../common/auth.js';
import { fail } from '../../common/errors.js';
import { OtpSendError, type OtpSender } from './whatsapp.sender.js';

export const OTP_SENDER = Symbol('OTP_SENDER');

const CODE_TTL_S = 300;      // código vale 5 min
const RESEND_S = 60;         // reenviar após 60 s
const MAX_ATTEMPTS = 5;      // tentativas por código
const PER_PHONE_HOUR = 5;    // envios por número por hora
const PER_IP_HOUR = 20;      // envios por IP por hora
const HOUR_MS = 3600_000;

/** Login por código de 6 dígitos (WhatsApp). Mesmo fluxo para iOS, Android e web. */
@Injectable()
export class PhoneAuthService {
  private readonly logger = new Logger('PhoneAuth');

  constructor(
    private readonly prisma: PrismaService,
    @Inject(OTP_SENDER) private readonly sender: OtpSender,
  ) {}

  async start(phone: string, ip: string) {
    const since = new Date(Date.now() - HOUR_MS);
    const [last, perPhone, perIp] = await Promise.all([
      this.prisma.phoneOtpCode.findFirst({ where: { phone }, orderBy: { createdAt: 'desc' } }),
      this.prisma.phoneOtpCode.count({ where: { phone, createdAt: { gt: since } } }),
      this.prisma.phoneOtpCode.count({ where: { ip, createdAt: { gt: since } } }),
    ]);
    const wait = last ? RESEND_S - Math.floor((Date.now() - last.createdAt.getTime()) / 1000) : 0;
    if (wait > 0) fail(429, 'rate_limited', `Espere ${wait} s para pedir outro código.`);
    if (perPhone >= PER_PHONE_HOUR || perIp >= PER_IP_HOUR) fail(429, 'rate_limited', 'Muitos códigos pedidos. Tente de novo em 1 hora.');

    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    try {
      await this.sender.send(phone, code);
    } catch (e) {
      this.logger.warn(e instanceof Error ? e.message : String(e));
      if (e instanceof OtpSendError && e.reason === 'not_on_whatsapp') fail(422, 'not_on_whatsapp', 'Esse número não tem WhatsApp.');
      fail(503, 'send_failed', 'Não conseguimos enviar o código agora. Tente de novo em instantes.');
    }
    await this.prisma.phoneOtpCode.create({
      data: { phone, ip, channel: this.sender.channel, codeHash: sha256(code), expiresAt: new Date(Date.now() + CODE_TTL_S * 1000) },
    });
    return { channel: this.sender.channel === 'console' ? 'whatsapp' : this.sender.channel, expiresIn: CODE_TTL_S, resendIn: RESEND_S };
  }

  /** Confere e consome o código. Quem entra, vincula ou junta é o IdentitiesService (integração app + site). */
  async consume(phone: string, code: string) {
    const otp = await this.prisma.phoneOtpCode.findFirst({ where: { phone }, orderBy: { createdAt: 'desc' } });
    if (!otp) fail(422, 'invalid_code', 'Peça um código primeiro.');
    if (otp.expiresAt <= new Date()) fail(410, 'code_expired', 'Esse código venceu. Peça um novo.');
    // Conta a tentativa antes de comparar, de forma atômica: pedidos em paralelo não passam do limite.
    const counted = await this.prisma.phoneOtpCode.updateMany({ where: { id: otp.id, attempts: { lt: MAX_ATTEMPTS } }, data: { attempts: { increment: 1 } } });
    if (counted.count !== 1) fail(429, 'rate_limited', 'Muitas tentativas. Peça um novo código.');
    if (!timingSafeEqual(Buffer.from(sha256(code)), Buffer.from(otp.codeHash))) fail(422, 'invalid_code', 'Código incorreto.');
    // Só um pedido consome o código.
    const used = await this.prisma.phoneOtpCode.deleteMany({ where: { id: otp.id } });
    if (used.count !== 1) fail(422, 'invalid_code', 'Peça um novo código.');
    await this.prisma.phoneOtpCode.deleteMany({ where: { phone } });
  }
}
