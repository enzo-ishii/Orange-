import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';

/** Regras puras do bot (sem Nest nem banco), para testar fácil. */

export const JANELA_MS = 24 * 3600_000;          // janela de atendimento da Meta
const MARGEM_MS = 10 * 60_000;                   // não arrisca mandar no fim da janela
const ALFABETO = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // sem 0/O, 1/I/L

export type Intencao =
  | { tipo: 'login'; codigo: string }
  | { tipo: 'sair' }
  | { tipo: 'quero' }
  | { tipo: 'voltar' }
  | { tipo: 'sim' }
  | { tipo: 'ajuda' }
  | { tipo: 'anotar'; texto: string }
  | { tipo: 'listar' }
  | { tipo: 'feito'; numero: number }
  | { tipo: 'livre'; texto: string };

const semAcento = (s: string) => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();

/** Entende a mensagem. Comandos de equipe só valem para números da equipe. */
export function entender(texto: string, daEquipe: boolean): Intencao {
  const login = /\bORANGE[-\s]?([A-Z0-9]{6})\b/i.exec(texto);
  if (login) return { tipo: 'login', codigo: login[1].toUpperCase() };

  const t = semAcento(texto);
  // "Parar promoções" é o botão de sair que a Meta põe nos templates de marketing.
  if (/^(sair|parar|pare|stop|cancelar|descadastrar|parar promocoes)[.!]*$/.test(t)) return { tipo: 'sair' };
  if (/^quero[.!]*$/.test(t)) return { tipo: 'quero' };
  if (/^voltar[.!]*$/.test(t)) return { tipo: 'voltar' };
  if (/^sim[.!]*$/.test(t)) return { tipo: 'sim' };

  if (daEquipe) {
    const anotar = /^(anota|anotar|pend[eê]ncia|todo)\s*[:,-]?\s+(.+)$/is.exec(texto.trim());
    if (anotar) return { tipo: 'anotar', texto: anotar[2].trim() };
    if (/^(pendencias|lista|listar)[?!.]*$/.test(t)) return { tipo: 'listar' };
    const feito = /^(feito|fechar|concluido|ok)\s*#?(\d+)$/.exec(t);
    if (feito) return { tipo: 'feito', numero: Number(feito[2]) };
  }
  if (/^(ajuda|menu|oi|ola|bom dia|boa tarde|boa noite)[!.?]*$/.test(t)) return { tipo: 'ajuda' };
  return { tipo: 'livre', texto: texto.trim() };
}

/** Janela de 24 h aberta (a pessoa escreveu por último há menos de 24 h)? */
export function janelaAberta(ultimaMensagemDaPessoa: Date | null | undefined, agora = new Date()) {
  return !!ultimaMensagemDaPessoa && agora.getTime() - ultimaMensagemDaPessoa.getTime() < JANELA_MS - MARGEM_MS;
}

export function horaEmBrasilia(agora = new Date()) {
  return Number(new Intl.DateTimeFormat('en-US', { timeZone: 'America/Sao_Paulo', hour: 'numeric', hourCycle: 'h23' }).format(agora));
}

export type ContatoParaDivulgacao = { aceitaNovidades: boolean; ultimaNovidadeEm: Date | null };

/** "Só de vez em quando": consentimento, horário comercial e intervalo mínimo entre novidades. */
export function podeMandarNovidade(c: ContatoParaDivulgacao, intervaloDias: number, agora = new Date()) {
  if (!c.aceitaNovidades) return { ok: false, motivo: 'sem_consentimento' } as const;
  const h = horaEmBrasilia(agora);
  if (h < 9 || h >= 20) return { ok: false, motivo: 'fora_do_horario' } as const;
  if (c.ultimaNovidadeEm && agora.getTime() - c.ultimaNovidadeEm.getTime() < intervaloDias * 24 * 3600_000) {
    return { ok: false, motivo: 'cedo_demais' } as const;
  }
  return { ok: true } as const;
}

/** Código descartável que a pessoa MANDA para a Orange (6 caracteres, ~887 milhões de combinações). */
export function novoCodigo() {
  let c = '';
  for (let i = 0; i < 6; i++) c += ALFABETO[randomInt(ALFABETO.length)];
  return c;
}

export const linkWhatsApp = (numeroOrange: string, texto: string) =>
  `https://wa.me/${numeroOrange.replace(/\D/g, '')}?text=${encodeURIComponent(texto)}`;

/** Confere o X-Hub-Signature-256 que a Meta manda no webhook. */
export function assinaturaValida(corpoBruto: Buffer, cabecalho: string | undefined, appSecret: string) {
  if (!appSecret || !cabecalho?.startsWith('sha256=')) return false;
  const esperado = Buffer.from(createHmac('sha256', appSecret).update(corpoBruto).digest('hex'));
  const recebido = Buffer.from(cabecalho.slice(7));
  return esperado.length === recebido.length && timingSafeEqual(esperado, recebido);
}

export type MensagemRecebida = { id: string; de: string; nome?: string; texto: string };

type Webhook = {
  entry?: { changes?: { value?: {
    contacts?: { wa_id?: string; profile?: { name?: string } }[];
    messages?: { id: string; from: string; type: string; text?: { body?: string }; button?: { text?: string };
      interactive?: { button_reply?: { title?: string }; list_reply?: { title?: string } } }[];
  } }[] }[];
};

/** Tira do webhook só o que interessa. Status de entrega e mídia sem texto são ignorados. */
export function lerWebhook(payload: unknown): MensagemRecebida[] {
  const out: MensagemRecebida[] = [];
  for (const e of (payload as Webhook)?.entry ?? []) for (const ch of e.changes ?? []) {
    const v = ch.value ?? {};
    for (const m of v.messages ?? []) {
      const texto = m.text?.body ?? m.button?.text ?? m.interactive?.button_reply?.title ?? m.interactive?.list_reply?.title ?? '';
      if (!texto) continue;
      const nome = v.contacts?.find((c) => c.wa_id === m.from)?.profile?.name;
      out.push({ id: m.id, de: `+${m.from}`, nome, texto });
    }
  }
  return out;
}
