import { Injectable } from '@nestjs/common';
import { randomBytes, timingSafeEqual } from 'node:crypto';
import { PrismaService } from '../database/prisma.service.js';
import { SessionService, sha256 } from '../common/auth.js';
import { fail } from '../common/errors.js';
import { userView } from '../common/user-view.js';
import { linkWhatsApp, novoCodigo } from './bot.logic.js';
import { textos } from './textos.js';

const VALIDADE_S = 600;     // 10 min para mandar o código
const POR_IP_HORA = 20;

/**
 * OPCIONAL (BOT_LOGIN_REVERSO=1). Login "ao contrário" (custo zero): o app mostra um botão que abre o WhatsApp com
 * "Entrar na Orange: ORANGE-K7Q2X9" já escrito. A pessoa manda, o webhook confirma o número
 * (quem garante o remetente é o próprio WhatsApp) e o app pega a sessão em /auth/whatsapp/check.
 * Mensagem recebida não é cobrada pela Meta e ainda abre a janela de 24 h para as boas-vindas.
 * O código enviado pela Orange (template de autenticação, pago) segue como reserva em /auth/phone/*.
 */
@Injectable()
export class WaLoginService {
  private readonly numeroOrange = process.env.BOT_NUMERO_ORANGE ?? '';
  /** Desligado por padrão: o login principal é o código ENVIADO pela Orange (/auth/phone/*). */
  readonly ligado = process.env.BOT_LOGIN_REVERSO === '1';

  constructor(private readonly prisma: PrismaService, private readonly sessions: SessionService) {}

  async iniciar(ip: string) {
    if (!this.ligado) fail(404, 'not_found', 'Use o código enviado no WhatsApp.');
    if (!this.numeroOrange) fail(501, 'not_configured', 'Login pelo WhatsApp ainda não está ligado.');
    const desde = new Date(Date.now() - 3600_000);
    if (await this.prisma.waLogin.count({ where: { ip, createdAt: { gt: desde } } }) >= POR_IP_HORA) {
      fail(429, 'rate_limited', 'Muitas tentativas. Tente de novo em 1 hora.');
    }
    await this.prisma.waLogin.deleteMany({ where: { expiresAt: { lt: new Date(Date.now() - 3600_000) } } });

    const codigo = novoCodigo();
    const chave = randomBytes(24).toString('base64url');
    const row = await this.prisma.waLogin.create({
      data: { codeHash: sha256(codigo), pollKeyHash: sha256(chave), ip, expiresAt: new Date(Date.now() + VALIDADE_S * 1000) },
    });
    return { loginId: row.id, pollKey: chave, code: codigo, link: linkWhatsApp(this.numeroOrange, textos.pedidoDeLogin(codigo)), expiresIn: VALIDADE_S };
  }

  /**
   * Passo 1 (webhook recebeu o código): grava o número, ainda sem liberar.
   * Quem iniciou pode ter mandado o link para outra pessoa, então o dono do número confirma com SIM.
   */
  async reservar(codigo: string, telefone: string): Promise<'ok' | 'invalido' | 'equipe'> {
    if (!this.ligado) return 'invalido';
    const u = await this.prisma.user.findUnique({ where: { phone: telefone }, select: { role: true } });
    if (u && u.role !== 'CUSTOMER') return 'equipe'; // equipe nunca entra por aqui
    const r = await this.prisma.waLogin.updateMany({
      where: { codeHash: sha256(codigo), phone: null, confirmedAt: null, expiresAt: { gt: new Date() } },
      data: { phone: telefone },
    });
    return r.count === 1 ? 'ok' : 'invalido';
  }

  /** Passo 2: a pessoa respondeu SIM. true = algum login dela foi liberado. */
  async confirmar(telefone: string) {
    if (!this.ligado) return false;
    const r = await this.prisma.waLogin.updateMany({
      where: { phone: telefone, confirmedAt: null, expiresAt: { gt: new Date() } },
      data: { confirmedAt: new Date() },
    });
    return r.count > 0;
  }

  /** O app pergunta a cada 2 s. Entrega a sessão uma vez só. */
  async conferir(loginId: string, chave: string) {
    const row = await this.prisma.waLogin.findUnique({ where: { id: loginId } });
    if (!row || !timingSafeEqual(Buffer.from(sha256(chave)), Buffer.from(row.pollKeyHash))) fail(404, 'not_found', 'Login não encontrado.');
    if (!row.confirmedAt || !row.phone) {
      if (row.expiresAt <= new Date()) fail(410, 'code_expired', 'O tempo acabou. Tente de novo.');
      return { status: 'pending' as const };
    }
    const apagado = await this.prisma.waLogin.deleteMany({ where: { id: row.id } });
    if (apagado.count !== 1) fail(404, 'not_found', 'Login não encontrado.');

    const phone = row.phone;
    const existente = await this.prisma.user.findUnique({ where: { phone } });
    if (existente && existente.role !== 'CUSTOMER') fail(403, 'forbidden', 'Contas da equipe entram pelo código enviado.');
    const user = existente ?? await this.prisma.user.create({
      data: { phone, role: 'CUSTOMER', cardNfcId: randomBytes(16).toString('hex'), passSerial: randomBytes(16).toString('hex') },
    });
    await this.prisma.waContact.updateMany({ where: { phone }, data: { userId: user.id } });
    const { token } = await this.sessions.create(user.id);
    return { status: 'ok' as const, token, user: userView(user), isNew: !existente || !existente.name };
  }
}
