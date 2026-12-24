import { Injectable, Logger } from '@nestjs/common';

/** Mídia já enviada à Meta (id, dura 30 dias) ou link https público. */
export type Midia = { id: string } | { link: string };

/**
 * Cliente mínimo da WhatsApp Cloud API para o bot. Usa o MESMO número e token do login
 * (WHATSAPP_TOKEN, WHATSAPP_PHONE_NUMBER_ID); o envio do código continua no WhatsAppSender.
 * Sem token, só escreve no terminal (modo local).
 */
@Injectable()
export class WhatsAppClient {
  private readonly logger = new Logger('BotWhatsApp');

  constructor(
    private readonly cfg = {
      token: process.env.WHATSAPP_TOKEN ?? '',
      phoneNumberId: process.env.WHATSAPP_PHONE_NUMBER_ID ?? '',
      graphVersion: process.env.WHATSAPP_GRAPH_VERSION ?? 'v24.0',
    },
    private readonly http: typeof fetch = fetch,
  ) {}

  get configurado() {
    return Boolean(this.cfg.token && this.cfg.phoneNumberId);
  }

  texto(para: string, corpo: string) {
    return this.enviar(para, { type: 'text', text: { body: corpo, preview_url: false } });
  }

  /** Figurinha animada (.webp 512x512, até 500 KB): é o "GIF" que toca sozinho no WhatsApp. */
  figurinha(para: string, midia: Midia) {
    return this.enviar(para, { type: 'sticker', sticker: midia });
  }

  /** Vídeo curto (.mp4 H.264) com legenda: GIF + texto numa mensagem só. */
  video(para: string, midia: Midia, legenda?: string) {
    return this.enviar(para, { type: 'video', video: { ...midia, ...(legenda ? { caption: legenda } : {}) } });
  }

  /** Template aprovado (obrigatório fora da janela de 24 h). */
  template(para: string, nome: string, idioma = 'pt_BR', variaveis: string[] = []) {
    const components = variaveis.length
      ? [{ type: 'body', parameters: variaveis.map((text) => ({ type: 'text', text })) }]
      : [];
    return this.enviar(para, { type: 'template', template: { name: nome, language: { code: idioma }, components } });
  }

  private async enviar(para: string, corpo: Record<string, unknown>): Promise<boolean> {
    if (!this.configurado) {
      this.logger.log(`[local] para ${para}: ${JSON.stringify(corpo)}`);
      return true;
    }
    const url = `https://graph.facebook.com/${this.cfg.graphVersion}/${this.cfg.phoneNumberId}/messages`;
    try {
      const res = await this.http(url, {
        method: 'POST',
        headers: { Authorization: `Bearer ${this.cfg.token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify({ messaging_product: 'whatsapp', recipient_type: 'individual', to: para.replace(/^\+/, ''), ...corpo }),
        signal: AbortSignal.timeout(10_000),
      });
      if (res.ok) return true;
      const erro = (await res.json().catch(() => ({}))) as { error?: { code?: number; message?: string } };
      this.logger.warn(`Meta recusou (${res.status}, code ${erro.error?.code}): ${erro.error?.message ?? ''}`);
    } catch (e) {
      this.logger.warn(`Falha de rede: ${String(e)}`);
    }
    return false;
  }
}
