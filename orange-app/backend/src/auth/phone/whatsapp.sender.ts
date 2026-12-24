import { Injectable, Logger } from '@nestjs/common';

/** Contrato do módulo auth/phone: quem entrega o código de 6 dígitos. */
export interface OtpSender {
  readonly channel: 'whatsapp' | 'sms' | 'console';
  send(phoneE164: string, code: string): Promise<void>;
}

/** Erro de envio. `retryable` = vale tentar o canal reserva (SMS). */
export class OtpSendError extends Error {
  constructor(
    readonly reason: 'not_configured' | 'not_on_whatsapp' | 'meta_rate_limited' | 'meta_rejected' | 'network',
    readonly retryable: boolean,
    detail?: string,
  ) {
    super(`whatsapp_send_failed:${reason}${detail ? ` ${detail}` : ''}`);
  }
}

/**
 * Envia o código pela WhatsApp Cloud API (Meta) com um template da categoria
 * AUTHENTICATION e botão "Copiar código". A Meta exige o texto padrão dela
 * ("{{1}} é o seu código de verificação."), então o template não leva marca nem link.
 *
 * Variáveis (.env):
 *   WHATSAPP_TOKEN            token permanente de System User (whatsapp_business_messaging)
 *   WHATSAPP_PHONE_NUMBER_ID  ID do número no WhatsApp Manager (não é o telefone)
 *   WHATSAPP_OTP_TEMPLATE     nome do template aprovado (padrão: orange_login)
 *   WHATSAPP_OTP_LANG         idioma do template (padrão: pt_BR)
 *   WHATSAPP_GRAPH_VERSION    versão da Graph API (padrão: v24.0)
 */
@Injectable()
export class WhatsAppSender implements OtpSender {
  readonly channel = 'whatsapp' as const;
  private readonly logger = new Logger('WhatsApp');

  constructor(
    private readonly cfg = {
      token: process.env.WHATSAPP_TOKEN ?? '',
      phoneNumberId: process.env.WHATSAPP_PHONE_NUMBER_ID ?? '',
      template: process.env.WHATSAPP_OTP_TEMPLATE ?? 'orange_login',
      lang: process.env.WHATSAPP_OTP_LANG ?? 'pt_BR',
      graphVersion: process.env.WHATSAPP_GRAPH_VERSION ?? 'v24.0',
      timeoutMs: 10_000,
    },
    private readonly http: typeof fetch = fetch,
  ) {}

  get configured() {
    return Boolean(this.cfg.token && this.cfg.phoneNumberId);
  }

  /** Corpo da chamada, separado para teste. */
  buildPayload(phoneE164: string, code: string) {
    return {
      messaging_product: 'whatsapp',
      recipient_type: 'individual',
      to: phoneE164.replace(/^\+/, ''),
      type: 'template',
      template: {
        name: this.cfg.template,
        language: { code: this.cfg.lang },
        components: [
          { type: 'body', parameters: [{ type: 'text', text: code }] },
          // botão "Copiar código" (é do tipo url na API e também recebe o código)
          { type: 'button', sub_type: 'url', index: '0', parameters: [{ type: 'text', text: code }] },
        ],
      },
    };
  }

  async send(phoneE164: string, code: string): Promise<void> {
    if (!this.configured) throw new OtpSendError('not_configured', true);
    const url = `https://graph.facebook.com/${this.cfg.graphVersion}/${this.cfg.phoneNumberId}/messages`;
    let res: Response;
    try {
      res = await this.http(url, {
        method: 'POST',
        headers: { Authorization: `Bearer ${this.cfg.token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(this.buildPayload(phoneE164, code)),
        signal: AbortSignal.timeout(this.cfg.timeoutMs),
      });
    } catch (e) {
      throw new OtpSendError('network', true, String(e));
    }
    if (res.ok) return;

    // Nunca loga o código nem o token; só o erro da Meta.
    const body = (await res.json().catch(() => ({}))) as { error?: { code?: number; message?: string } };
    const metaCode = body.error?.code;
    this.logger.error(`Meta recusou (${res.status}, code ${metaCode}): ${body.error?.message ?? ''}`);
    // 131026 = número sem WhatsApp / não entregável; 130429, 131048, 131056, 80007 = limites da Meta.
    if (metaCode === 131026) throw new OtpSendError('not_on_whatsapp', true);
    if ([130429, 131048, 131056, 80007].includes(metaCode ?? -1) || res.status === 429) {
      throw new OtpSendError('meta_rate_limited', true);
    }
    throw new OtpSendError('meta_rejected', res.status >= 500, `status=${res.status} code=${metaCode}`);
  }
}
