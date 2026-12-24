import { Injectable, Logger } from '@nestjs/common';
import { randomInt, timingSafeEqual } from 'node:crypto';
import nodemailer from 'nodemailer';
import { PrismaService } from '../database/prisma.service.js';
import { sha256 } from '../common/auth.js';
import { fail } from '../common/errors.js';

const CODE_TTL_S = 600;     // 10 min
const RESEND_S = 60;
const MAX_ATTEMPTS = 5;
const PER_EMAIL_HOUR = 5;
const PER_IP_HOUR = 20;
const HOUR_MS = 3600_000;

/** Código de 6 dígitos por e-mail: entrar ou vincular a conta do site no app. Mesmas regras do WhatsApp. */
@Injectable()
export class EmailOtpService {
  private readonly logger = new Logger('EmailOtp');

  constructor(private readonly prisma: PrismaService) {}

  async start(email: string, ip: string) {
    const since = new Date(Date.now() - HOUR_MS);
    const [last, perEmail, perIp] = await Promise.all([
      this.prisma.emailOtpCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } }),
      this.prisma.emailOtpCode.count({ where: { email, createdAt: { gt: since } } }),
      this.prisma.emailOtpCode.count({ where: { ip, createdAt: { gt: since } } }),
    ]);
    const wait = last ? RESEND_S - Math.floor((Date.now() - last.createdAt.getTime()) / 1000) : 0;
    if (wait > 0) fail(429, 'rate_limited', `Espere ${wait} s para pedir outro código.`);
    if (perEmail >= PER_EMAIL_HOUR || perIp >= PER_IP_HOUR) fail(429, 'rate_limited', 'Muitos códigos pedidos. Tente de novo em 1 hora.');

    const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
    await this.send(email, code);
    await this.prisma.emailOtpCode.create({ data: { email, ip, codeHash: sha256(code), expiresAt: new Date(Date.now() + CODE_TTL_S * 1000) } });
    return { expiresIn: CODE_TTL_S, resendIn: RESEND_S };
  }

  /** Confere e consome o código. Lança erro do contrato se não bater. */
  async consume(email: string, code: string) {
    const otp = await this.prisma.emailOtpCode.findFirst({ where: { email }, orderBy: { createdAt: 'desc' } });
    if (!otp) fail(422, 'invalid_code', 'Peça um código primeiro.');
    if (otp.expiresAt <= new Date()) fail(410, 'code_expired', 'Esse código venceu. Peça um novo.');
    const counted = await this.prisma.emailOtpCode.updateMany({ where: { id: otp.id, attempts: { lt: MAX_ATTEMPTS } }, data: { attempts: { increment: 1 } } });
    if (counted.count !== 1) fail(429, 'rate_limited', 'Muitas tentativas. Peça um novo código.');
    if (!timingSafeEqual(Buffer.from(sha256(code)), Buffer.from(otp.codeHash))) fail(422, 'invalid_code', 'Código incorreto.');
    const used = await this.prisma.emailOtpCode.deleteMany({ where: { id: otp.id } });
    if (used.count !== 1) fail(422, 'invalid_code', 'Peça um novo código.');
    await this.prisma.emailOtpCode.deleteMany({ where: { email } });
  }

  private async send(email: string, code: string) {
    const host = process.env.SMTP_HOST?.trim();
    const user = process.env.SMTP_USER?.trim();
    const pass = process.env.SMTP_PASSWORD;
    const from = process.env.SMTP_FROM?.trim() || user;
    if (!host || !user || !pass?.trim() || !from) {
      // Só com OTP_DEV_CONSOLE=true (igual ao WhatsApp) o código vai para o log. Senão, erro.
      if (process.env.OTP_DEV_CONSOLE !== 'true' || process.env.NODE_ENV === 'production') fail(503, 'send_failed', 'Não conseguimos enviar o e-mail agora.');
      this.logger.warn(`[modo local] código para ${email}: ${code}`);
      return;
    }
    const port = Number(process.env.SMTP_PORT ?? 465);
    const transport = nodemailer.createTransport({ host, port, secure: port === 465, auth: { user, pass } });
    try {
      await transport.sendMail({
        from, to: email,
        subject: `${code} é o seu código da Orange`,
        text: `Seu código da Orange: ${code}\nVale por 10 minutos. Se não foi você, ignore este e-mail.`,
        html: `<p>Seu código da Orange:</p><p style="font-size:28px;font-weight:700;letter-spacing:4px">${code}</p><p>Vale por 10 minutos. Se não foi você, ignore este e-mail.</p>`,
      });
    } catch (e) {
      this.logger.warn(e instanceof Error ? e.message : String(e));
      fail(503, 'send_failed', 'Não conseguimos enviar o e-mail agora. Tente de novo em instantes.');
    } finally {
      transport.close();
    }
  }
}
