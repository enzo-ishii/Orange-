import { HttpException, Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { PrismaService } from '../database/prisma.service.js';
import { fail } from '../common/errors.js';
import { claimFounders } from '../wallet/founders.js';
import { MercadoPagoClient, MercadoPagoError, MpPayment, MpPreapproval, verifyMercadoPagoSignature } from './mercadopago.client.js';
import type { PaymentMethodInput } from './payments.dto.js';

type DbStatus = 'PENDING' | 'ACTIVE' | 'PAUSED' | 'CANCELLED';
type Me = { id: string; email?: string | null };

const OPEN: DbStatus[] = ['PENDING', 'ACTIVE', 'PAUSED'];
const PREAPPROVAL_TO_DB: Record<MpPreapproval['status'], DbStatus> = {
  pending: 'PENDING', authorized: 'ACTIVE', paused: 'PAUSED', cancelled: 'CANCELLED',
};
const PAYMENT_TO_DB: Record<string, 'PENDING' | 'APPROVED' | 'REJECTED' | 'REFUNDED' | 'CANCELLED'> = {
  pending: 'PENDING', in_process: 'PENDING', in_mediation: 'PENDING', authorized: 'PENDING',
  approved: 'APPROVED', rejected: 'REJECTED', cancelled: 'CANCELLED', refunded: 'REFUNDED', charged_back: 'REFUNDED',
};
const addMonths = (d: Date, n: number) => { const x = new Date(d); x.setUTCMonth(x.getUTCMonth() + n); return x; };

@Injectable()
export class PaymentsService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(PaymentsService.name);
  private readonly mp: MercadoPagoClient | null;
  private timer?: NodeJS.Timeout;

  constructor(private readonly prisma: PrismaService) {
    const token = process.env.MP_ACCESS_TOKEN?.trim();
    const prod = process.env.NODE_ENV === 'production';
    this.local = !token && process.env.PAYMENTS_LOCAL === 'true';
    if (prod && (!token || this.local)) throw new Error('Produção exige MP_ACCESS_TOKEN e PAYMENTS_LOCAL desligado.');
    this.mp = token ? new MercadoPagoClient(token) : null;
  }

  // Modo local (simula aprovação) só com PAYMENTS_LOCAL=true explícito; sem token e sem ele, pagamento fica desligado.
  private readonly local: boolean;

  private ensureConfigured() {
    if (!this.mp && !this.local) fail(501, 'not_configured', 'Pagamentos ainda não estão configurados.');
  }

  onModuleInit() {
    if (process.env.PAYMENTS_JOBS === 'off') return;
    this.timer = setInterval(() => this.resumeDuePauses().catch((e) => this.logger.error(e)), 60 * 60 * 1000);
    this.timer.unref();
  }

  onModuleDestroy() {
    clearInterval(this.timer);
  }

  private get provider() {
    return this.mp ? 'mercadopago' : 'local';
  }

  private backUrl() {
    return `${process.env.FRONTEND_URL ?? 'http://localhost:3000'}/conta/assinatura`;
  }

  private notificationUrl() {
    const base = process.env.PUBLIC_API_URL; // ex.: https://api-app.bebaorange.com/api
    return base ? `${base}/payments/webhooks/mercadopago` : undefined;
  }

  private async gateway<T>(fn: (mp: MercadoPagoClient) => Promise<T>): Promise<T | null> {
    if (!this.mp) return null;
    try {
      return await fn(this.mp);
    } catch (e) {
      if (e instanceof MercadoPagoError) {
        this.logger.warn(`MP ${e.status}: ${JSON.stringify(e.body)}`);
        if (e.status >= 400 && e.status < 500) fail(422, 'payment_refused', 'O pagamento não foi aceito. Confira os dados do cartão.');
      }
      if (e instanceof HttpException) throw e;
      this.logger.warn(`MP sem resposta: ${e}`); // rede, timeout
      fail(502, 'gateway_unavailable', 'O pagamento está fora do ar. Tente de novo em instantes.');
    }
  }

  private async sellablePlan(planId: string, interval: 'MONTHLY' | 'ONCE') {
    const plan = await this.prisma.plan.findUnique({ where: { id: planId } });
    if (!plan || !plan.active) fail(404, 'not_found', 'Plano não encontrado.');
    if (plan.interval !== interval || plan.priceInCents == null) fail(409, 'plan_unavailable', 'Este plano ainda não está à venda.');
    return plan as typeof plan & { priceInCents: number };
  }

  private async openSubscription(userId: string) {
    return this.prisma.subscription.findFirst({ where: { userId, status: { in: OPEN } }, include: { plan: true }, orderBy: { createdAt: 'desc' } });
  }

  // ---------- Assinatura ----------
  async get(user: Me) {
    const sub = await this.openSubscription(user.id);
    return { subscription: sub ? serialize(sub) : null };
  }

  async create(user: Me, planId: string, method: PaymentMethodInput, cardToken?: string) {
    if (method === 'pix_auto') fail(501, 'not_configured', 'Pix Automático ainda não está disponível. Use cartão.');
    if (method === 'apple_pay') fail(501, 'not_configured', 'Apple Pay ainda não está disponível. Use cartão.');
    this.ensureConfigured();
    if (this.mp && !user.email) fail(422, 'email_required', 'Cadastre um e-mail na conta para assinar com cartão.');
    const plan = await this.sellablePlan(planId, 'MONTHLY');

    // Trava a linha do usuário: dois POST juntos não criam duas assinaturas.
    const sub = await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM users WHERE id = ${user.id} FOR UPDATE`;
      const open = await tx.subscription.findFirst({ where: { userId: user.id, status: { in: OPEN } } });
      if (open) fail(409, 'conflict', 'Você já tem uma assinatura. Troque de plano em vez de assinar de novo.');
      return tx.subscription.create({
        data: { userId: user.id, planId: plan.id, paymentMethod: 'CARD', provider: this.provider, amountCents: plan.priceInCents, status: 'PENDING' },
      });
    });

    let checkoutUrl: string | null = null;
    if (this.mp) {
      let pre: MpPreapproval | null;
      try {
        pre = await this.gateway((mp) => mp.createPreapproval({
          reason: `Orange ${plan.name}`, externalReference: sub.id, payerEmail: user.email!, amountCents: plan.priceInCents,
          backUrl: this.backUrl(), cardTokenId: cardToken,
        }));
      } catch (e) {
        await this.prisma.subscription.delete({ where: { id: sub.id } }).catch(() => undefined); // recusado: não deixa assinatura aberta
        throw e;
      }
      checkoutUrl = pre!.status === 'pending' ? pre!.init_point ?? null : null;
      await this.prisma.subscription.update({
        where: { id: sub.id },
        data: { providerRef: pre!.id, status: PREAPPROVAL_TO_DB[pre!.status], nextChargeAt: pre!.next_payment_date ? new Date(pre!.next_payment_date) : null },
      });
    } else {
      await this.prisma.subscription.update({ where: { id: sub.id }, data: { status: 'ACTIVE', nextChargeAt: addMonths(new Date(), 1) } });
    }
    const fresh = await this.prisma.subscription.findUniqueOrThrow({ where: { id: sub.id }, include: { plan: true } });
    return { subscription: serialize(fresh), checkoutUrl };
  }

  async pause(user: Me, months: number) {
    const sub = await this.mustOpen(user.id, ['ACTIVE'], 'Só dá para pausar uma assinatura ativa.');
    if (sub.providerRef) await this.gateway((mp) => mp.updatePreapproval(sub.providerRef!, { status: 'paused' }));
    return this.save(sub.id, { status: 'PAUSED', pausedUntil: addMonths(new Date(), months) });
  }

  // Pular a próxima: pausa até depois da próxima cobrança e volta sozinha.
  async skip(user: Me) {
    const sub = await this.mustOpen(user.id, ['ACTIVE'], 'Só dá para pular com a assinatura ativa.');
    if (sub.providerRef) await this.gateway((mp) => mp.updatePreapproval(sub.providerRef!, { status: 'paused' }));
    const base = sub.nextChargeAt && sub.nextChargeAt > new Date() ? sub.nextChargeAt : new Date();
    return this.save(sub.id, { status: 'PAUSED', pausedUntil: new Date(base.getTime() + 24 * 3600_000) });
  }

  // Painel (manager+): pausa sem data de volta, ou retoma.
  async adminSetPaused(userId: string, paused: boolean) {
    const sub = await this.openSubscription(userId);
    if (!sub || sub.status === 'PENDING') fail(404, 'not_found', 'Cliente sem assinatura ativa.');
    if (paused === (sub!.status === 'PAUSED')) return { subscription: serialize(sub!) };
    if (!paused) return this.doResume(sub!.id, sub!.providerRef);
    if (sub!.providerRef) await this.gateway((mp) => mp.updatePreapproval(sub!.providerRef!, { status: 'paused' }));
    return this.save(sub!.id, { status: 'PAUSED', pausedUntil: null });
  }

  // Para o detalhe do cliente no painel.
  async adminView(userId: string) {
    const sub = await this.openSubscription(userId);
    return { plan: sub ? { id: sub.plan.id, name: sub.plan.name } : null, subscriptionPaused: sub?.status === 'PAUSED', subscription: sub ? serialize(sub) : null };
  }

  async resume(user: Me) {
    const sub = await this.mustOpen(user.id, ['PAUSED'], 'A assinatura não está pausada.');
    return this.doResume(sub.id, sub.providerRef);
  }

  async cancel(user: Me) {
    const sub = await this.mustOpen(user.id, OPEN, 'Você não tem assinatura ativa.');
    if (sub.providerRef) await this.gateway((mp) => mp.updatePreapproval(sub.providerRef!, { status: 'cancelled' }));
    return this.save(sub.id, { status: 'CANCELLED', cancelledAt: new Date(), pausedUntil: null, nextChargeAt: null });
  }

  // O novo valor vale a partir da próxima cobrança.
  async change(user: Me, planId: string) {
    const sub = await this.mustOpen(user.id, ['ACTIVE', 'PAUSED'], 'Você não tem assinatura ativa.');
    if (sub.planId === planId) fail(409, 'conflict', 'Você já está neste plano.');
    const plan = await this.sellablePlan(planId, 'MONTHLY');
    if (sub.providerRef) {
      await this.gateway((mp) => mp.updatePreapproval(sub.providerRef!, { amountCents: plan.priceInCents, reason: `Orange ${plan.name}` }));
    }
    return this.save(sub.id, { planId: plan.id, amountCents: plan.priceInCents });
  }

  async resumeDuePauses() {
    const due = await this.prisma.subscription.findMany({ where: { status: 'PAUSED', pausedUntil: { lte: new Date() } }, take: 100 });
    for (const s of due) await this.doResume(s.id, s.providerRef).catch((e) => this.logger.error(`retomar ${s.id}: ${e}`));
    return due.length;
  }

  private async doResume(id: string, providerRef: string | null) {
    const pre = providerRef ? await this.gateway((mp) => mp.updatePreapproval(providerRef, { status: 'authorized' })) : null;
    const next = pre?.next_payment_date ? new Date(pre.next_payment_date) : addMonths(new Date(), 1);
    return this.save(id, { status: 'ACTIVE', pausedUntil: null, nextChargeAt: next });
  }

  private async mustOpen(userId: string, allowed: DbStatus[], message: string) {
    const sub = await this.openSubscription(userId);
    if (!sub || !allowed.includes(sub.status as DbStatus)) fail(409, 'conflict', message);
    return sub!;
  }

  private async save(id: string, data: Record<string, unknown>) {
    const sub = await this.prisma.subscription.update({ where: { id }, data, include: { plan: true } });
    return { subscription: serialize(sub) };
  }

  // ---------- Pagamento avulso (Kit Founders, pedidos) ----------
  async checkout(user: Me, planId: string) {
    this.ensureConfigured();
    const plan = await this.sellablePlan(planId, 'ONCE');
    const payment = await this.prisma.payment.create({
      data: { userId: user.id, planId: plan.id, provider: this.provider, method: 'CHECKOUT', amountCents: plan.priceInCents },
    });
    if (!this.mp) {
      await this.applyPayment(payment.id, 'APPROVED', new Date(), null);
      return { paymentId: payment.id, status: 'approved', checkoutUrl: null };
    }
    const pref = await this.gateway((mp) => mp.createPreference({
      title: `Orange ${plan.name}`, amountCents: plan.priceInCents, externalReference: payment.id,
      payerEmail: user.email, backUrl: this.backUrl(), notificationUrl: this.notificationUrl(),
    }));
    return { paymentId: payment.id, status: 'pending', checkoutUrl: this.mp.isTest ? pref!.sandbox_init_point : pref!.init_point };
  }

  async paymentStatus(user: Me, id: string) {
    const p = await this.prisma.payment.findUnique({ where: { id } });
    if (!p || p.userId !== user.id) fail(404, 'not_found', 'Pagamento não encontrado.');
    return { payment: { id: p!.id, status: p!.status.toLowerCase(), amountCents: p!.amountCents, paidAt: p!.paidAt, createdAt: p!.createdAt } };
  }

  // ---------- Webhook ----------
  // Nunca confia no corpo: confere a assinatura e busca o estado real na API do MP.
  async handleWebhook(input: { type?: string; dataId?: string; signature?: string; requestId?: string }) {
    if (!this.mp) return;
    const secret = process.env.MP_WEBHOOK_SECRET ?? '';
    if (!verifyMercadoPagoSignature({ secret, signatureHeader: input.signature, requestId: input.requestId, dataId: input.dataId })) {
      fail(401, 'unauthenticated', 'Assinatura do webhook inválida.');
    }
    const { type, dataId } = input;
    if (!type || !dataId) return;
    const key = input.requestId ?? `${type}:${dataId}`;
    try {
      await this.prisma.paymentEvent.create({ data: { provider: 'mercadopago', eventKey: key, topic: type } });
    } catch {
      return; // já processado
    }
    try {
      if (type === 'subscription_preapproval') await this.syncPreapproval(dataId);
      else if (type === 'subscription_authorized_payment') await this.syncAuthorizedPayment(dataId);
      else if (type === 'payment') await this.syncPayment(await this.mp.getPayment(dataId));
    } catch (e) {
      await this.prisma.paymentEvent.deleteMany({ where: { provider: 'mercadopago', eventKey: key } }); // deixa o MP reenviar
      throw e;
    }
  }

  private async syncPreapproval(id: string) {
    const pre = await this.mp!.getPreapproval(id);
    const sub = await this.prisma.subscription.findFirst({ where: { OR: [{ providerRef: pre.id }, { id: pre.external_reference ?? '' }] } });
    if (!sub) return this.logger.warn(`preapproval ${pre.id} sem assinatura local`);
    let status = PREAPPROVAL_TO_DB[pre.status] ?? (sub.status as DbStatus);
    if (sub.status === 'CANCELLED') status = 'CANCELLED'; // cancelado aqui não volta
    await this.prisma.subscription.update({
      where: { id: sub.id },
      data: {
        providerRef: pre.id, status,
        nextChargeAt: pre.next_payment_date ? new Date(pre.next_payment_date) : sub.nextChargeAt,
        ...(status === 'CANCELLED' && !sub.cancelledAt ? { cancelledAt: new Date() } : {}),
      },
    });
  }

  private async syncAuthorizedPayment(id: string) {
    const ap = await this.mp!.getAuthorizedPayment(id);
    if (!ap.payment?.id) return; // cobrança agendada, ainda sem pagamento
    const sub = await this.prisma.subscription.findUnique({ where: { providerRef: ap.preapproval_id } });
    if (!sub) return this.logger.warn(`authorized_payment ${id} sem assinatura local`);
    await this.syncPayment(await this.mp!.getPayment(String(ap.payment.id)), sub);
  }

  private async syncPayment(mpPay: MpPayment, sub?: { id: string; userId: string; planId: string; amountCents: number }) {
    const status = PAYMENT_TO_DB[mpPay.status] ?? 'PENDING';
    const paidAt = mpPay.date_approved ? new Date(mpPay.date_approved) : null;
    const ref = String(mpPay.id);
    const existing = await this.prisma.payment.findFirst({
      where: { OR: [{ providerRef: ref }, ...(mpPay.external_reference ? [{ id: mpPay.external_reference }] : [])] },
    });
    const amountCents = Math.round(mpPay.transaction_amount * 100);
    const expected = existing?.amountCents ?? sub?.amountCents;
    if (status === 'APPROVED' && (mpPay.currency_id !== 'BRL' || (expected !== undefined && amountCents !== expected))) {
      this.logger.error(`payment ${ref}: valor ${amountCents} ${mpPay.currency_id} difere do esperado ${expected} BRL; não aprovado`);
      return;
    }
    if (existing) return this.applyPayment(existing.id, status, paidAt, ref);
    if (!sub) return this.logger.warn(`payment ${ref} sem referência local`);
    const created = await this.prisma.payment.create({
      data: {
        userId: sub.userId, planId: sub.planId, subscriptionId: sub.id, provider: 'mercadopago', providerRef: ref,
        method: 'CARD', amountCents, status: 'PENDING',
      },
    });
    return this.applyPayment(created.id, status, paidAt, ref);
  }

  // Primeiro pagamento aprovado do cliente garante o número Founders (limite e transação no helper).
  private async applyPayment(id: string, status: 'PENDING' | 'APPROVED' | 'REJECTED' | 'REFUNDED' | 'CANCELLED', paidAt: Date | null, ref: string | null) {
    await this.prisma.$transaction(async (tx) => {
      const p = await tx.payment.update({ where: { id }, data: { status, paidAt, ...(ref ? { providerRef: ref } : {}) } });
      if (status === 'APPROVED') await claimFounders(tx, p.userId);
      // Estorno: sem outro pagamento aprovado, perde o número Founders (o número não é reaproveitado).
      if (status === 'REFUNDED') {
        const others = await tx.payment.count({ where: { userId: p.userId, status: 'APPROVED' } });
        if (others === 0) await tx.user.update({ where: { id: p.userId }, data: { foundersNumber: null } });
      }
    });
  }
}


const METHOD_OUT: Record<string, string> = { CARD: 'card', PIX_AUTO: 'pix_auto', APPLE_PAY: 'apple_pay', CHECKOUT: 'checkout' };

function serialize(s: {
  id: string; status: string; paymentMethod: string; amountCents: number; nextChargeAt: Date | null; pausedUntil: Date | null;
  plan: { id: string; name: string; priceInCents: number | null; bottles?: number | null };
}) {
  return {
    id: s.id,
    plan: { id: s.plan.id, name: s.plan.name, priceCents: s.plan.priceInCents, bottles: s.plan.bottles ?? null },
    status: s.status.toLowerCase(),
    amountCents: s.amountCents,
    pickupsUsed: 0, // TODO: ligar às retiradas quando existirem
    pickupsTotal: s.plan.bottles ?? null,
    nextChargeAt: s.nextChargeAt,
    pausedUntil: s.pausedUntil,
    paymentMethod: METHOD_OUT[s.paymentMethod] ?? s.paymentMethod,
  };
}
