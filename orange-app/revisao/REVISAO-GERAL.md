# Revisão geral do código da Orange — 2026-12-23

Revisado: back end (login, papéis, saldo, pagamentos, união app+site, bot), infra local/VPS, app iOS (cliente + adm). Cada achado foi mandado para a conversa dona do código, que corrigiu, e a correção foi conferida no código. Detalhes em: REVISAO-BACKEND.md, REVISAO-PAGAMENTOS-INFRA-ADM.md, REVISAO-BOT.md, REVISAO-CONTAS-UNIFICADAS.md, REVISAO-IOS.md.

## Corrigido (graves)
- Saldo gasto duas vezes com dois toques simultâneos na máquina; reenvio da máquina duplicava crédito/débito.
- Pagamento aprovado de graça se o servidor subisse sem a configuração de produção; assinatura recusada travava o cliente; duas assinaturas em corrida; valor do pagamento não conferido.
- Códigos de login (WhatsApp e e-mail) iriam para o log por uma variável esquecida; webhook do bot aceitaria mensagens forjadas.
- Conta do dono abria só com código do e-mail ou pelo link app→site, sem a verificação em duas etapas.
- Deploy da VPS voltaria atrás sempre (faltava /api/health); o freio do Nginx bloquearia clientes no 4G.
- Repositório público conferido: nenhuma senha ou chave exposta.

## Ainda aberto (precisa de decisão ou fica para depois)
1. **Equipe ainda entra pelo código do WhatsApp sem a 2ª etapa** (sessão de 12 h). Recomendo TOTP para equipe antes de abrir para clientes.
2. **Excluir conta apaga o histórico financeiro** em cascata: decisão jurídica (guardar anonimizado ou apagar).
3. App iOS: falta só o número real do WhatsApp de suporte (o resto foi corrigido).
4. Leves: tap não confere se a máquina está ligada; consentimento grava sem o "aceito os termos"; migração do PHP precisa respeitar e-mail/telefone verificados.

## Eficiência e gasto de tokens
- Código enxuto e sem excesso de abstração (~2.500 linhas no back end, ~4.000 no iOS). Desempenho ok para a escala até ~300 clientes.
- Desperdício a limpar: `codigo/pagamentos/`, `codigo/login-whatsapp/` e `codigo/bot-whatsapp/backend/` são cópias antigas do que já está em `codigo/backend/`. Quem abrir pode editar a cópia errada e gastar tokens relendo. Apagar depois do OK do Enzo. O contrato da API também existe em duas cópias (`backend/API-CONTRATO.md` e `codigo/backend/docs/`).
- A pasta do projeto tem 1,3 GB, com 59 vídeos (versões v1 a v20 do filme e da abertura). Não pesa nos tokens, mas atrapalha achar as coisas: guardar só a versão final.
- Processo: revisar cada módulo uma vez, quando ficou pronto, e mandar os achados direto para quem escreveu evitou retrabalho. As correções levaram de 3 a 10 minutos cada.
