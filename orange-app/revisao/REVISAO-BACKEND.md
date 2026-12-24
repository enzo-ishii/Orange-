# Revisão do back end (codigo/backend/) — 2026-12-23

Base boa e enxuta (≈2.100 linhas). Corrigir por ordem.

## ALTA
1. **Gasto duplo no toque da máquina** (`wallet/wallet.module.ts`, tap `spend`): SUM e INSERT na mesma transação sem trava. Dois toques simultâneos gastam o saldo duas vezes (MariaDB REPEATABLE READ não bloqueia). Travar a linha do usuário (`SELECT id FROM users WHERE id=? FOR UPDATE` via `$queryRaw`) antes do aggregate, ou `isolationLevel: Serializable` com nova tentativa.
2. **Equipe entra só com o código do WhatsApp por 180 dias** (`auth/phone/phone-auth.service.ts`). Login por e-mail exige MFA e OAuth barra equipe; o phone não. Para papel >= STAFF: pedir TOTP depois do código (reusar `finishLogin`), ou no mínimo sessão de 12 h (`WEB_SESSION_TTL_MS`).
3. **Toque sem idempotência**: se a máquina reenviar o pedido, credita/debita de novo. Exigir `requestId` da máquina, gravado com `@unique` no ledger.

## MÉDIA
4. **Limite de tentativas burlável** (`verify`): lê `attempts` e só incrementa depois; pedidos em paralelo passam do limite. Fazer `updateMany({ where: { id, attempts: { lt: 5 } }, data: { attempts: { increment: 1 } } })` antes de comparar e recusar se `count === 0`.
5. **Códigos no log se NODE_ENV for esquecido** (`auth/auth.module.ts`): sem `production` e sem token, cai no ConsoleSender; num servidor real isso vaza todo login, e `trust proxy` fica desligado (limite por IP vira global). Usar ConsoleSender só com `NODE_ENV=development` explícito.
6. **Excluir conta apaga o histórico financeiro** (`DELETE /me` + `onDelete: Cascade` em WalletLedgerEntry, e depois pagamentos). Registro fiscal precisa ficar: anonimizar o usuário (nome/telefone/e-mail nulos, cartão revogado) em vez de deletar, ou `Restrict` no ledger.
7. **Pré-sequestro via OAuth** (`auth.service.ts loginWithOAuth`): alguém cadastra o e-mail da vítima com senha, sem confirmar; quando a vítima entra pelo Google a conta é vinculada e a senha do atacante continua valendo. Ao vincular a conta com e-mail não confirmado, trocar o `passwordHash` e revogar as sessões.
8. **Respostas somem** (`TicketMessage.author onDelete: Cascade`): remover um funcionário apaga as mensagens dele nos chamados dos clientes. Usar `SetNull` (authorId opcional) ou `Restrict`.

## BAIXA
9. Tap não confere `machine.status` nem `acceptsReturns`.
10. `ConsentsDto.terms` é recebido mas não é gravado.
11. `claimFounders` (max+1) gera P2002 em corrida; quem chama precisa repetir a transação.
12. Migrations `login_unico` e `payments_subscriptions` com o mesmo timestamp `20261223030000`; dar outro à de pagamentos no encaixe.

## Eficiência e tokens
- Desempenho ok para a escala atual (SUM do ledger por chamada é barato até milhares de linhas; throttler em memória serve para 1 instância).
- Duplicação: `codigo/login-whatsapp/` repete `whatsapp.sender.ts` idêntico ao do backend e o `.spec` difere. Manter só o do backend e apagar a pasta depois do encaixe.
- `API-CONTRATO.md` existe em `backend/` e `codigo/backend/docs/`; manter um só (o do código) para ninguém editar a cópia errada.

## Conferência das correções (2026-12-23, 03:06)
- Corrigidos e conferidos no código: 1 (FOR UPDATE), 3 (requestId único, migration 20261223035000), 4 (updateMany atômico + código consumido uma vez), 5 (ConsoleSender só com OTP_DEV_CONSOLE=true fora de produção). 2 parcial: equipe agora com sessão de 12 h; TOTP para equipe fica pendente.
- Reenvio simultâneo do mesmo requestId: o segundo cai em P2002 → 409 pelo filtro global. Não duplica; ok.
- Em aberto: 6 (depende de decisão jurídica: guardar vs. anonimizar), 7 (com a conversa de integração app+site), 8 (sem rota que apague equipe hoje; risco baixo), baixas 9–12.

## birthDate (03:29)
Conferido e ok. Sugestão leve: aceitar a data só uma vez, porque quem leva 422 underage pode trocar o ano e tentar de novo.
