import Anthropic from '@anthropic-ai/sdk';
import { Logger } from '@nestjs/common';

/**
 * IA opcional para a equipe: tira pendências de uma mensagem solta
 * ("amanhã alguém liga pra Emater e o João vê o domínio" → 2 itens).
 * Só liga com ANTHROPIC_API_KEY. Sem ela, a equipe usa "anota ...", que não custa nada.
 */
const SCHEMA = {
  type: 'object',
  properties: { pendencias: { type: 'array', items: { type: 'string' } } },
  required: ['pendencias'],
  additionalProperties: false,
} as const;

const SISTEMA =
  'Você anota pendências da equipe da Orange (marca de suco em Brasília). ' +
  'Da mensagem, extraia só tarefas concretas que alguém precisa fazer, cada uma curta (até 120 caracteres), ' +
  'com responsável e prazo se a mensagem disser. Conversa, opinião ou aviso sem tarefa: lista vazia.';

export class IaPendencias {
  private readonly logger = new Logger('BotIA');
  private readonly modelo = process.env.BOT_IA_MODELO ?? 'claude-opus-5-6';
  private readonly cliente = process.env.ANTHROPIC_API_KEY ? new Anthropic() : null;

  get ligada() {
    return this.cliente !== null;
  }

  async extrair(mensagem: string): Promise<string[]> {
    if (!this.cliente) return [];
    try {
      // Se o modelo recusar, a API tenta outro sozinha (fallbacks). Haiku não tem esse recurso.
      const reserva = this.modelo.includes('haiku') ? {} : { betas: ['server-side-fallback-2026-07-01'], fallbacks: 'default' as const };
      const res = await this.cliente.beta.messages.create({
        ...reserva,
        model: this.modelo,
        max_tokens: 1024,
        system: SISTEMA,
        messages: [{ role: 'user', content: mensagem.slice(0, 4000) }],
        output_config: { effort: 'low', format: { type: 'json_schema', schema: SCHEMA } },
      });
      if (res.stop_reason !== 'end_turn') return [];
      const bloco = res.content.find((b) => b.type === 'text');
      const dados = bloco && bloco.type === 'text' ? (JSON.parse(bloco.text) as { pendencias?: unknown }) : {};
      return Array.isArray(dados.pendencias)
        ? dados.pendencias.filter((p): p is string => typeof p === 'string' && p.trim() !== '').map((p) => p.trim().slice(0, 500)).slice(0, 10)
        : [];
    } catch (e) {
      if (e instanceof Anthropic.APIError) this.logger.warn(`IA falhou (${e.status}): ${e.message}`);
      else this.logger.warn(`IA falhou: ${String(e)}`);
      return [];
    }
  }
}
