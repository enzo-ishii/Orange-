import { Injectable, Logger } from '@nestjs/common';
import type { WaContact } from '../generated/prisma/client.js';
import { PrismaService } from '../database/prisma.service.js';
import { entender, janelaAberta, lerWebhook, podeMandarNovidade, type MensagemRecebida } from './bot.logic.js';
import { PendenciasService } from './pendencias.service.js';
import { textos } from './textos.js';
import { WaLoginService } from './wa-login.service.js';
import { WhatsAppClient, type Midia } from './whatsapp.client.js';

const midia = (id?: string, link?: string): Midia | null => (id ? { id } : link ? { link } : null);

/**
 * O bot: responde o webhook, confirma login, dá boas-vindas com o Gominho,
 * guarda o consentimento (QUERO/SAIR) e manda novidades só de vez em quando.
 *
 * Economia: quase tudo acontece dentro da janela de 24 h aberta pela própria pessoa
 * (mensagem recebida é grátis). Fora dela só vai template, e só para quem aceitou.
 */
@Injectable()
export class BotService {
  private readonly logger = new Logger('Bot');
  private readonly equipe = new Set((process.env.BOT_EQUIPE ?? '').split(',').map((s) => s.trim()).filter(Boolean));
  private readonly figurinha = midia(process.env.BOT_FIGURINHA_ID, process.env.BOT_FIGURINHA_URL);
  private readonly video = midia(process.env.BOT_VIDEO_ID, process.env.BOT_VIDEO_URL);
  private readonly gifComoVideo = process.env.BOT_GIF_MODO === 'video';
  private readonly intervaloDias = Number(process.env.BOT_NOVIDADE_INTERVALO_DIAS ?? 14);

  constructor(
    private readonly prisma: PrismaService,
    private readonly wa: WhatsAppClient,
    private readonly login: WaLoginService,
    private readonly pendencias: PendenciasService,
  ) {}

  /** Webhook da Meta. A Meta reenvia em caso de erro, então cada mensagem é tratada uma vez só. */
  async processar(payload: unknown) {
    for (const m of lerWebhook(payload)) {
      try {
        await this.prisma.waSeenMessage.create({ data: { id: m.id } });
      } catch {
        continue; // já vista
      }
      try {
        const agora = new Date();
        const contato = await this.prisma.waContact.upsert({
          where: { phone: m.de },
          create: { phone: m.de, name: m.nome, lastInboundAt: agora },
          update: { lastInboundAt: agora, ...(m.nome ? { name: m.nome } : {}) },
        });
        await this.responder(m, contato);
      } catch (e) {
        this.logger.error(`Erro ao responder ${m.id}: ${String(e)}`);
      }
    }
  }

  private async responder(m: MensagemRecebida, c: WaContact) {
    const i = entender(m.texto, this.equipe.has(m.de));
    switch (i.tipo) {
      case 'login': {
        const r = await this.login.reservar(i.codigo, m.de);
        if (r === 'equipe') return this.wa.texto(m.de, textos.loginEquipe);
        return this.wa.texto(m.de, r === 'ok' ? textos.confirmeLogin : textos.loginInvalido);
      }
      case 'sim': {
        if (!(await this.login.confirmar(m.de))) return this.respostaUmaVezPorDia(c, textos.ajuda);
        await this.wa.texto(m.de, textos.loginOk);
        if (!c.welcomedAt) await this.boasVindas(m.de, c.name);
        return;
      }
      case 'sair':
        await this.prisma.waContact.update({ where: { phone: m.de }, data: { optInMarketing: false, optOutAt: new Date() } });
        return this.wa.texto(m.de, textos.saiu);
      case 'quero':
      case 'voltar':
        // QUERO só vale depois de o bot ter oferecido; VOLTAR só depois de um SAIR.
        if (i.tipo === 'quero' ? !c.welcomedAt : !c.optOutAt) return this.respostaUmaVezPorDia(c, textos.ajuda);
        await this.prisma.waContact.update({ where: { phone: m.de }, data: { optInMarketing: true, optInAt: new Date(), optOutAt: null } });
        await this.wa.texto(m.de, textos.aceitou);
        if (this.figurinha) await this.wa.figurinha(m.de, this.figurinha); // conversa aberta: Gominho sai barato
        return;
      case 'anotar':
        return this.wa.texto(m.de, await this.pendencias.anotar(i.texto, m.de));
      case 'listar':
        return this.wa.texto(m.de, await this.pendencias.listar());
      case 'feito':
        return this.wa.texto(m.de, await this.pendencias.fechar(i.numero, m.de));
      case 'ajuda':
        return this.respostaUmaVezPorDia(c, textos.ajuda);
      case 'livre':
        if (this.equipe.has(m.de)) return this.wa.texto(m.de, await this.pendencias.anotarComIa(i.texto, m.de));
        await this.abrirChamado(m.de, i.texto);
        return this.respostaUmaVezPorDia(c, textos.recebido);
    }
  }

  /** Mensagem de cliente vira chamado no suporte (o mesmo do app e do painel). Sem conta, fica só no log. */
  private async abrirChamado(telefone: string, texto: string) {
    const user = await this.prisma.user.findUnique({ where: { phone: telefone } });
    if (!user) return this.logger.log(`Mensagem de ${telefone} sem conta; responder pelo WhatsApp`);
    const content = texto.slice(0, 2000);
    const aberto = await this.prisma.supportTicket.findFirst({
      where: { userId: user.id, subject: 'WhatsApp', status: { in: ['OPEN', 'IN_PROGRESS'] } },
      orderBy: { updatedAt: 'desc' },
    });
    if (aberto) {
      await this.prisma.$transaction([
        this.prisma.ticketMessage.create({ data: { ticketId: aberto.id, authorId: user.id, content } }),
        this.prisma.supportTicket.update({ where: { id: aberto.id }, data: { updatedAt: new Date() } }),
      ]);
    } else {
      await this.prisma.supportTicket.create({
        data: { userId: user.id, subject: 'WhatsApp', category: 'outro', messages: { create: { authorId: user.id, content } } },
      });
    }
  }

  /** Resposta automática no máximo 1 vez a cada 24 h por pessoa (cada mensagem enviada pode custar). */
  private async respostaUmaVezPorDia(c: WaContact, texto: string) {
    if (c.lastHelpAt && Date.now() - c.lastHelpAt.getTime() < 24 * 3600_000) return;
    await this.prisma.waContact.update({ where: { phone: c.phone }, data: { lastHelpAt: new Date() } });
    return this.wa.texto(c.phone, texto);
  }

  /** Boas-vindas com o Gominho. Só dentro da janela de 24 h. */
  async boasVindas(telefone: string, nome?: string | null) {
    const texto = textos.boasVindas(nome);
    if (this.gifComoVideo && this.video) {
      await this.wa.video(telefone, this.video, texto); // 1 mensagem: GIF + texto
    } else {
      await this.wa.texto(telefone, texto);
      if (this.figurinha) await this.wa.figurinha(telefone, this.figurinha);
    }
    await this.prisma.waContact.update({ where: { phone: telefone }, data: { welcomedAt: new Date() } });
  }

  /**
   * Chamado pelo cadastro do app/site com a caixinha de consentimento.
   * Janela aberta → boas-vindas de graça. Fechada → template BOT_TEMPLATE_BOAS_VINDAS, se existir.
   */
  async aoCadastrar(telefone: string, nome: string | null, aceitaNovidades: boolean) {
    const agora = new Date();
    // Caixinha marcada = aceita; desmarcada = desfaz um aceite anterior.
    const consentimento = aceitaNovidades
      ? { optInMarketing: true, optInAt: agora, optOutAt: null }
      : { optInMarketing: false, optOutAt: agora };
    const c = await this.prisma.waContact.upsert({
      where: { phone: telefone },
      create: { phone: telefone, name: nome, ...(aceitaNovidades ? consentimento : {}) },
      update: consentimento,
    });
    if (c.welcomedAt) return { enviado: false };
    if (janelaAberta(c.lastInboundAt)) {
      await this.boasVindas(telefone, nome);
      return { enviado: true };
    }
    const tpl = process.env.BOT_TEMPLATE_BOAS_VINDAS;
    if (!tpl) return { enviado: false };
    const ok = await this.wa.template(telefone, tpl, process.env.BOT_TEMPLATE_IDIOMA ?? 'pt_BR', [nome?.split(' ')[0] ?? 'você']);
    if (ok) await this.prisma.waContact.update({ where: { phone: telefone }, data: { welcomedAt: agora } });
    return { enviado: ok };
  }

  /**
   * Novidade "de vez em quando" (só o dono dispara). Vai para quem aceitou, em horário comercial,
   * respeitando o intervalo mínimo. Quem está com a janela aberta recebe texto (mais barato);
   * os demais, o template de marketing aprovado.
   */
  async mandarNovidade(template: string, texto: string, limite = 200) {
    const contatos = await this.prisma.waContact.findMany({ where: { optInMarketing: true }, take: limite, orderBy: { lastMarketingAt: 'asc' } });
    const r = { enviados: 0, pulados: 0, falhas: 0 };
    for (const c of contatos) {
      const pode = podeMandarNovidade({ aceitaNovidades: c.optInMarketing, ultimaNovidadeEm: c.lastMarketingAt }, this.intervaloDias);
      if (!pode.ok) { r.pulados++; continue; }
      const ok = janelaAberta(c.lastInboundAt)
        ? await this.wa.texto(c.phone, texto + textos.rodapeNovidade)
        : await this.wa.template(c.phone, template, process.env.BOT_TEMPLATE_IDIOMA ?? 'pt_BR');
      if (!ok) { r.falhas++; continue; }
      await this.prisma.waContact.update({ where: { phone: c.phone }, data: { lastMarketingAt: new Date() } });
      r.enviados++;
    }
    return r;
  }
}
