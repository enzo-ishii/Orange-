import { createHmac, timingSafeEqual } from 'node:crypto';

// Cliente mínimo da API do Mercado Pago (sem SDK: só fetch).
// Em teste use o Access Token de uma conta de teste (credenciais de teste do painel).
const API = 'https://api.mercadopago.com';

export class MercadoPagoError extends Error {
  readonly status: number;
  readonly body: unknown;
  constructor(status: number, body: unknown) {
    super(`Mercado Pago ${status}`);
    this.status = status;
    this.body = body;
  }
}

export type MpPreapproval = {
  id: string;
  status: 'pending' | 'authorized' | 'paused' | 'cancelled';
  init_point?: string;
  next_payment_date?: string;
  external_reference?: string;
  auto_recurring?: { transaction_amount: number };
};

export type MpPayment = {
  id: number;
  status: 'pending' | 'approved' | 'authorized' | 'in_process' | 'in_mediation' | 'rejected' | 'cancelled' | 'refunded' | 'charged_back';
  transaction_amount: number;
  currency_id?: string;
  external_reference?: string | null;
  date_approved?: string | null;
  metadata?: Record<string, unknown>;
};

export type MpAuthorizedPayment = {
  id: number;
  preapproval_id: string;
  status: string; // scheduled | processed | recycling | cancelled
  transaction_amount: number;
  payment?: { id: number; status: string };
};

export class MercadoPagoClient {
  private readonly accessToken: string;
  constructor(accessToken: string) {
    this.accessToken = accessToken;
  }

  get isTest() {
    return this.accessToken.startsWith('TEST-');
  }

  private async call<T>(method: string, path: string, body?: unknown, idempotencyKey?: string): Promise<T> {
    const res = await fetch(API + path, {
      method,
      headers: {
        Authorization: `Bearer ${this.accessToken}`,
        'Content-Type': 'application/json',
        ...(idempotencyKey ? { 'X-Idempotency-Key': idempotencyKey } : {}),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
      signal: AbortSignal.timeout(15_000),
    });
    const data = await res.json().catch(() => null);
    if (!res.ok) throw new MercadoPagoError(res.status, data);
    return data as T;
  }

  // Assinatura sem plano associado. Com cardTokenId já nasce "authorized";
  // sem ele nasce "pending" e o cliente conclui no init_point (página do MP).
  createPreapproval(input: {
    reason: string; externalReference: string; payerEmail: string; amountCents: number;
    backUrl: string; cardTokenId?: string;
  }) {
    return this.call<MpPreapproval>('POST', '/preapproval', {
      reason: input.reason,
      external_reference: input.externalReference,
      payer_email: input.payerEmail,
      back_url: input.backUrl,
      auto_recurring: { frequency: 1, frequency_type: 'months', transaction_amount: input.amountCents / 100, currency_id: 'BRL' },
      ...(input.cardTokenId ? { card_token_id: input.cardTokenId, status: 'authorized' } : { status: 'pending' }),
    });
  }

  updatePreapproval(id: string, patch: { status?: 'authorized' | 'paused' | 'cancelled'; amountCents?: number; reason?: string }) {
    return this.call<MpPreapproval>('PUT', `/preapproval/${encodeURIComponent(id)}`, {
      ...(patch.status ? { status: patch.status } : {}),
      ...(patch.reason ? { reason: patch.reason } : {}),
      ...(patch.amountCents !== undefined ? { auto_recurring: { transaction_amount: patch.amountCents / 100, currency_id: 'BRL' } } : {}),
    });
  }

  getPreapproval(id: string) {
    return this.call<MpPreapproval>('GET', `/preapproval/${encodeURIComponent(id)}`);
  }

  getAuthorizedPayment(id: string) {
    return this.call<MpAuthorizedPayment>('GET', `/authorized_payments/${encodeURIComponent(id)}`);
  }

  getPayment(id: string) {
    return this.call<MpPayment>('GET', `/v1/payments/${encodeURIComponent(id)}`);
  }

  // Checkout Pro (pagamento avulso: Pix, cartão, saldo MP). Preço sempre do servidor.
  createPreference(input: { title: string; amountCents: number; externalReference: string; payerEmail?: string | null; backUrl: string; notificationUrl?: string }) {
    return this.call<{ id: string; init_point: string; sandbox_init_point: string }>('POST', '/checkout/preferences', {
      items: [{ title: input.title, quantity: 1, unit_price: input.amountCents / 100, currency_id: 'BRL' }],
      external_reference: input.externalReference,
      ...(input.payerEmail ? { payer: { email: input.payerEmail } } : {}),
      back_urls: { success: input.backUrl, pending: input.backUrl, failure: input.backUrl },
      auto_return: 'approved',
      ...(input.notificationUrl ? { notification_url: input.notificationUrl } : {}),
    }, input.externalReference);
  }
}

// Confere o header x-signature do webhook (doc "Notificações > Webhooks > validar origem").
// Manifesto: id:<data.id>;request-id:<x-request-id>;ts:<ts>;  HMAC-SHA256 com a assinatura secreta.
export function verifyMercadoPagoSignature(opts: {
  secret: string; signatureHeader?: string; requestId?: string; dataId?: string; toleranceSec?: number; now?: number;
}): boolean {
  const { secret, signatureHeader, requestId, dataId } = opts;
  if (!secret || !signatureHeader) return false;
  const parts = Object.fromEntries(signatureHeader.split(',').map((p) => p.trim().split('=', 2) as [string, string]));
  const ts = parts.ts;
  const v1 = parts.v1;
  if (!ts || !v1) return false;
  const tolerance = opts.toleranceSec ?? 600;
  const nowSec = Math.floor((opts.now ?? Date.now()) / 1000);
  const tsSec = ts.length > 11 ? Math.floor(Number(ts) / 1000) : Number(ts);
  if (!Number.isFinite(tsSec) || Math.abs(nowSec - tsSec) > tolerance) return false;
  let manifest = '';
  if (dataId) manifest += `id:${/^[a-z0-9]+$/i.test(dataId) ? dataId.toLowerCase() : dataId};`;
  if (requestId) manifest += `request-id:${requestId};`;
  manifest += `ts:${ts};`;
  const expected = createHmac('sha256', secret).update(manifest).digest('hex');
  const a = Buffer.from(expected);
  const b = Buffer.from(v1);
  return a.length === b.length && timingSafeEqual(a, b);
}
