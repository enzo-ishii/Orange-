/**
 * Textos do bot. Tom de conversa, curto. Regras: não citar plano nem preço como final,
 * nada de "100% natural", "sem açúcar" ou "proteico". Toda novidade lembra como sair.
 */
const primeiroNome = (nome?: string | null) => (nome ? ` ${nome.split(' ')[0]}` : '');

export const textos = {
  pedidoDeLogin: (codigo: string) => `Entrar na Orange: ORANGE-${codigo}`,

  confirmeLogin: 'Alguém pediu para entrar no app da Orange com o seu número. Foi você? Responde *SIM*. Se não foi, é só ignorar.',
  loginOk: 'Pronto, você entrou 🍊 Pode voltar pro app.',
  loginEquipe: 'Contas da equipe entram pelo código enviado no app.',
  loginInvalido: 'Esse código não vale mais. Pede um novo no app que eu confirmo na hora.',

  boasVindas: (nome?: string | null) =>
    `Oi${primeiroNome(nome)}! Aqui é a Orange, de Brasília.\n\n` +
    'Por este número chegam seus códigos de acesso e, de vez em quando, uma novidade nossa. Nada de spam.\n\n' +
    'Quer receber as novidades? Responde *QUERO*. Se preferir só os códigos, não precisa fazer nada.',

  aceitou: 'Fechado! Te aviso das novidades, mas só de vez em quando. Pra parar, é só mandar *SAIR*.',
  saiu: 'Feito, não mando mais novidades. Os códigos de acesso continuam chegando quando você pedir. Mudou de ideia? Manda *VOLTAR*.',

  ajuda:
    'Sou o assistente da Orange 🍊\n' +
    '• Seus códigos de acesso chegam por aqui.\n' +
    '• *QUERO* para receber novidades, *SAIR* para parar.\n' +
    'Se precisar de outra coisa, escreve aqui que alguém da equipe responde.',

  recebido: 'Recebi! Alguém da equipe te responde por aqui.',

  rodapeNovidade: '\n\nPra não receber mais, manda *SAIR*.',

  // Equipe
  anotado: (n: number, t: string) => `Anotei #${n}: ${t}`,
  anotadosIa: (itens: { n: number; t: string }[]) => `Anotei:\n${itens.map((i) => `#${i.n} ${i.t}`).join('\n')}`,
  nadaParaAnotar: 'Não achei pendência nessa mensagem. Pra anotar direto: *anota* e o texto.',
  lista: (itens: { id: number; text: string }[]) =>
    itens.length ? `Pendências abertas:\n${itens.map((i) => `#${i.id} ${i.text}`).join('\n')}` : 'Nenhuma pendência aberta 🎉',
  fechado: (n: number) => `Fechei a #${n}.`,
  naoAchei: (n: number) => `Não achei a #${n} aberta.`,
};
