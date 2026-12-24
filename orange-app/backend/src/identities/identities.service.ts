import { Injectable, Logger } from '@nestjs/common';
import { randomBytes } from 'node:crypto';
import type { User } from '../generated/prisma/client.js';
import { PrismaService } from '../database/prisma.service.js';
import { fail } from '../common/errors.js';

export type IdentityKind = 'phone' | 'email';

// Tabelas com `userId` que passam para a conta mantida. Tabela nova com dono? Entra aqui ou em DROP_TABLES.
const MOVE_TABLES = ['oauth_accounts', 'support_tickets', 'wallet_ledger', 'consents', 'wa_contacts'] as const;
const DROP_TABLES = ['auth_challenges', 'password_reset_tokens', 'handoff_codes'] as const;

const COLUMN = { phone: 'phone', email: 'email' } as const;
const VERIFIED = { phone: 'phoneVerifiedAt', email: 'emailVerifiedAt' } as const;

/** Mascara para mostrar sem expor: e***@gmail.com, +55 61 *****4321. */
export function mask(kind: IdentityKind, value: string) {
  if (kind === 'email') {
    const [name, domain] = value.split('@');
    return `${name.slice(0, 1)}***@${domain}`;
  }
  return `${value.slice(0, 3)} ${value.slice(3, 5)} *****${value.slice(-4)}`;
}

/**
 * Regras de conta única (codigo/integracao-site/INTEGRACAO-APP-SITE.md, seção 2):
 * - só identidade verificada entra ou junta contas sozinha;
 * - quem prova um telefone/e-mail não verificado de outra conta fica com ele (a outra conta perde);
 * - logado em A e provando uma identidade verificada de B = provou as duas → junta na mais antiga.
 */
@Injectable()
export class IdentitiesService {
  private readonly logger = new Logger('Identities');

  constructor(private readonly prisma: PrismaService) {}

  /** Entrar sem sessão depois de provar o telefone ou o e-mail. */
  async signIn(kind: IdentityKind, value: string): Promise<{ user: User; isNew: boolean; suggestedEmail: string | null }> {
    const holder = await this.findHolder(kind, value);
    if (kind === 'email' && holder && holder.role !== 'CUSTOMER') {
      fail(403, 'forbidden', 'Contas da equipe entram com senha e verificação em duas etapas.');
    }
    if (holder && holder[VERIFIED[kind]]) return { user: holder, isNew: !holder.name, suggestedEmail: null };

    if (holder) {
      // Conta que só digitou esse dado. Se for e-mail, quem provou fica com a conta,
      // mas a senha antiga é apagada e as sessões caem (evita conta pré-criada por outra pessoa).
      if (kind === 'email') {
        const user = await this.prisma.$transaction(async (tx) => {
          await tx.authSession.deleteMany({ where: { userId: holder.id } });
          return tx.user.update({ where: { id: holder.id }, data: { emailVerifiedAt: new Date(), passwordHash: null } });
        });
        return { user, isNew: !user.name, suggestedEmail: null };
      }
      // Telefone digitado no site: não entra na conta do site. Solta o número de lá e sugere vincular pelo e-mail.
      await this.prisma.user.update({ where: { id: holder.id }, data: { phone: null } });
      this.logger.log(`telefone não verificado retirado da conta ${holder.id}`);
    }
    const user = await this.prisma.user.create({
      data: {
        [COLUMN[kind]]: value, [VERIFIED[kind]]: new Date(), role: 'CUSTOMER',
        cardNfcId: randomBytes(16).toString('hex'), passSerial: randomBytes(16).toString('hex'),
      },
    });
    return { user, isNew: true, suggestedEmail: holder?.email ? mask('email', holder.email) : null };
  }

  /** Logado e provou mais um telefone/e-mail: vincula (ou junta contas). */
  async link(current: User, kind: IdentityKind, value: string): Promise<User> {
    const holder = await this.findHolder(kind, value);
    if (!holder || holder.id === current.id) {
      return this.prisma.user.update({ where: { id: current.id }, data: { [COLUMN[kind]]: value, [VERIFIED[kind]]: new Date() } });
    }
    if (current.role !== 'CUSTOMER' || holder.role !== 'CUSTOMER') {
      fail(409, 'merge_blocked', 'Contas da equipe não são juntadas automaticamente. Fale com o suporte.');
    }
    if (!holder[VERIFIED[kind]] && kind === 'phone') {
      // Telefone só digitado no site não prova nada sobre aquela conta: sai de lá e vem para cá.
      return this.prisma.$transaction(async (tx) => {
        await tx.user.update({ where: { id: holder.id }, data: { phone: null } });
        return tx.user.update({ where: { id: current.id }, data: { phone: value, phoneVerifiedAt: new Date() } });
      });
    }
    // E-mail não verificado: provou o e-mail da conta do site, é a mesma pessoa. Junta, mas a senha
    // antiga dela cai (evita conta pré-criada por outra pessoa com este e-mail).
    const unverifiedEmail = !holder[VERIFIED[kind]];
    const h = unverifiedEmail ? { ...holder, passwordHash: null, emailVerifiedAt: new Date() } : holder;
    return this.finishLink(await this.merge(current, h), kind, value);
  }

  private finishLink(merged: User, kind: IdentityKind, value: string) {
    if (merged[COLUMN[kind]] === value) return merged;
    // a conta mantida já tinha outro dado desse tipo: fica o que acabou de ser provado
    return this.prisma.user.update({ where: { id: merged.id }, data: { [COLUMN[kind]]: value, [VERIFIED[kind]]: new Date() } });
  }

  /**
   * Junta duas contas da mesma pessoa na mais antiga. `a` é a conta logada agora: as sessões dela
   * continuam valendo; os logins abertos da outra conta (`b`) caem.
   */
  async merge(a: User, b: User): Promise<User> {
    if (a.role !== 'CUSTOMER' || b.role !== 'CUSTOMER') fail(409, 'merge_blocked', 'Contas da equipe não são juntadas automaticamente. Fale com o suporte.');
    const [kept, gone] = a.createdAt <= b.createdAt ? [a, b] : [b, a];
    if (await this.activeSubscriptions(kept.id) && await this.activeSubscriptions(gone.id)) {
      fail(409, 'merge_blocked', 'As duas contas têm assinatura ativa. Fale com o suporte para juntar.');
    }
    const subsTables = await this.prisma.$queryRaw<{ t: string }[]>`
      SELECT TABLE_NAME AS t FROM information_schema.TABLES
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME IN ('subscriptions', 'payments')`;
    const tables = [...MOVE_TABLES, ...subsTables.map((r) => r.t)];

    return this.prisma.$transaction(async (tx) => {
      const moved: Record<string, number> = {};
      // Logins abertos da outra conta caem; desafios de MFA, links de senha e handoff das duas também.
      await tx.authSession.deleteMany({ where: { userId: b.id } });
      for (const t of DROP_TABLES) await tx.$executeRawUnsafe(`DELETE FROM \`${t}\` WHERE \`userId\` IN (?, ?)`, a.id, b.id);
      // Se a conta logada é a que some, a sessão dela passa para a mantida.
      await tx.authSession.updateMany({ where: { userId: gone.id }, data: { userId: kept.id } });
      for (const t of tables) {
        moved[t] = await tx.$executeRawUnsafe(`UPDATE \`${t}\` SET \`userId\` = ? WHERE \`userId\` = ?`, kept.id, gone.id);
      }
      // TicketMessage usa authorId.
      moved.ticket_messages_author = await tx.ticketMessage.updateMany({ where: { authorId: gone.id }, data: { authorId: kept.id } }).then((r) => r.count);

      const pick = <K extends keyof User>(k: K) => kept[k] ?? gone[k];
      const founders = [kept.foundersNumber, gone.foundersNumber].filter((n): n is number => n != null);
      const data = {
        name: pick('name'), avatar: pick('avatar'),
        phone: pick('phone'), phoneVerifiedAt: kept.phone ? kept.phoneVerifiedAt : gone.phoneVerifiedAt,
        email: pick('email'), emailVerifiedAt: kept.email ? kept.emailVerifiedAt : gone.emailVerifiedAt,
        passwordHash: pick('passwordHash'), legacyId: pick('legacyId'),
        foundersNumber: founders.length ? Math.min(...founders) : null,
      };
      await tx.accountMerge.create({ data: { keptUserId: kept.id, goneUserId: gone.id, snapshot: { gone: { ...gone, mfaSecret: undefined, mfaPendingSecret: undefined, mfaBackupCodes: undefined, passwordHash: undefined }, moved } as object } });
      await tx.user.delete({ where: { id: gone.id } }); // libera e-mail/telefone/Founders únicos
      return tx.user.update({ where: { id: kept.id }, data });
    });
  }

  /** Remover uma forma de entrar (nunca a última). */
  async remove(user: User, id: string) {
    const oauth = await this.prisma.oAuthAccount.findMany({ where: { userId: user.id } });
    const ways = [user.phone ? 'phone' : null, user.email && (user.passwordHash || user.emailVerifiedAt) ? 'email' : null, ...oauth.map((o) => o.id)].filter(Boolean);
    if (!ways.includes(id)) fail(404, 'not_found', 'Essa forma de entrar não está na sua conta.');
    if (ways.length <= 1) fail(409, 'last_identity', 'Essa é a única forma de entrar na sua conta.');
    if (id === 'phone') await this.prisma.user.update({ where: { id: user.id }, data: { phone: null, phoneVerifiedAt: null } });
    else if (id === 'email') await this.prisma.user.update({ where: { id: user.id }, data: { email: null, emailVerifiedAt: null, passwordHash: null } });
    else await this.prisma.oAuthAccount.delete({ where: { id } });
  }

  async list(user: User) {
    const oauth = await this.prisma.oAuthAccount.findMany({ where: { userId: user.id }, orderBy: { createdAt: 'asc' } });
    return {
      identities: [
        ...(user.phone ? [{ id: 'phone', type: 'phone', value: mask('phone', user.phone), verified: !!user.phoneVerifiedAt, createdAt: user.phoneVerifiedAt ?? user.createdAt }] : []),
        ...(user.email ? [{ id: 'email', type: 'email', value: mask('email', user.email), verified: !!user.emailVerifiedAt, createdAt: user.emailVerifiedAt ?? user.createdAt }] : []),
        ...oauth.map((o) => ({ id: o.id, type: o.provider.toLowerCase(), value: o.providerEmail ? mask('email', o.providerEmail) : null, verified: true, createdAt: o.createdAt })),
      ],
    };
  }

  private findHolder(kind: IdentityKind, value: string) {
    return this.prisma.user.findUnique({ where: kind === 'phone' ? { phone: value } : { email: value } });
  }

  /** Funciona antes e depois de o módulo de pagamentos criar a tabela `subscriptions`. */
  private async activeSubscriptions(userId: string) {
    try {
      const rows = await this.prisma.$queryRaw<{ n: bigint }[]>`SELECT COUNT(*) AS n FROM subscriptions WHERE userId = ${userId} AND status IN ('ACTIVE', 'PAUSED', 'PENDING')`;
      return Number(rows[0]?.n ?? 0) > 0;
    } catch {
      return false;
    }
  }
}
