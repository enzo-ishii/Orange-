import { Injectable } from '@nestjs/common';
import type { TicketStatus, User } from '../generated/prisma/client.js';
import { fail } from '../common/errors.js';
import { PrismaService } from '../database/prisma.service.js';

const withMessages = { messages: { orderBy: { createdAt: 'asc' as const }, include: { author: { select: { role: true } } } }, user: { select: { name: true, phone: true } } };
type TicketFull = Awaited<ReturnType<SupportService['find']>>;

export function ticketView(t: TicketFull, withCustomer = false) {
  const last = t.messages.at(-1);
  return {
    id: t.id, subject: t.subject, category: t.category, status: t.status.toLowerCase(),
    lastMessageAt: last?.createdAt ?? t.createdAt, createdAt: t.createdAt,
    ...(withCustomer ? { customerName: t.user.name ?? t.user.phone } : {}),
  };
}

export function messagesView(t: TicketFull) {
  return t.messages.map((m) => ({ id: m.id, author: m.author.role === 'CUSTOMER' ? 'customer' : 'team', content: m.content, createdAt: m.createdAt }));
}

/** Chamados de suporte: cliente abre e responde os seus; a equipe (staff+) vê e responde todos. */
@Injectable()
export class SupportService {
  constructor(private readonly prisma: PrismaService) {}

  async find(id: string, ownerId?: string) {
    const t = await this.prisma.supportTicket.findFirst({ where: { id, ...(ownerId ? { userId: ownerId } : {}) }, include: withMessages });
    if (!t) fail(404, 'not_found', 'Chamado não encontrado.');
    return t;
  }

  list(where: { userId?: string; status?: TicketStatus }) {
    return this.prisma.supportTicket.findMany({ where, orderBy: { updatedAt: 'desc' }, take: 100, include: withMessages });
  }

  create(user: User, subject: string, category: string, content: string) {
    return this.prisma.supportTicket.create({
      data: { userId: user.id, subject: subject.trim(), category, messages: { create: { authorId: user.id, content: content.trim() } } },
      include: withMessages,
    });
  }

  /** Nova mensagem. Resposta da equipe põe "em andamento"; cliente reabre um resolvido. */
  async addMessage(ticketId: string, author: User, content: string, status?: TicketStatus) {
    const isTeam = author.role !== 'CUSTOMER';
    const t = await this.find(ticketId, isTeam ? undefined : author.id);
    if (t.status === 'CLOSED' && !isTeam) fail(409, 'ticket_closed', 'Este chamado foi encerrado. Abra um novo.');
    const next = status ?? (isTeam && t.status === 'OPEN' ? 'IN_PROGRESS' : !isTeam && t.status === 'RESOLVED' ? 'OPEN' : t.status);
    const [message] = await this.prisma.$transaction([
      this.prisma.ticketMessage.create({ data: { ticketId, authorId: author.id, content: content.trim() } }),
      this.prisma.supportTicket.update({ where: { id: ticketId }, data: { status: next, updatedAt: new Date() } }),
    ]);
    return { id: message.id, author: isTeam ? 'team' : 'customer', content: message.content, createdAt: message.createdAt };
  }
}
