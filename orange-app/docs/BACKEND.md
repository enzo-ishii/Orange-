# Back end Orange — guia para manutenção

Para quem vai mexer na API. O **o quê** (rotas e formatos) está no contrato `backend/docs/API-CONTRATO.md`, que manda sobre o código.
Este guia explica o **como**: onde cada coisa mora, como uma requisição anda e o passo a passo das mudanças mais comuns.
Para rodar local, veja `backend/README.md` (ou `infra/local/README.md` com Docker).

## 1. Visão rápida
- **Stack:** Node 22, NestJS 12, Prisma 7 (adapter MariaDB), MariaDB/MySQL, TypeScript 6 (ESM).
- **Um back end para tudo:** app iOS, app Android, site e painel adm usam a mesma API em `/api`.
- **Ao subir** (`npm start` → `src/start.ts`): aplica as migrations pendentes, cria os donos de `SEED_ADMIN_USERS` e abre a porta `PORT` (4000).
- `src/application.ts` monta o app: prefixo `/api`, CORS só para `FRONTEND_URL` (com cookie), `ValidationPipe` que **recusa campo desconhecido** (`whitelist` + `forbidNonWhitelisted`) e `trust proxy` para pegar o IP real atrás do Nginx.

## 2. Pastas
Um módulo por área do contrato (tabela completa em `backend/README.md`). Cada módulo junta controller (rotas), service (regras) e DTOs (formato de entrada).

| Módulo | Rotas | Quem pode |
|---|---|---|
| `auth/` | `/auth/register`, `login`, `logout`, `me`, `password/*`, `mfa/*`, `oauth/*` | público / logado |
| `auth/phone/` | `/auth/phone/start`, `/auth/phone/verify` | público |
| `account/` | `/me` (ver, editar, consentimentos, exportar, excluir) | logado |
| `wallet/` | `/wallet`, `/wallet/pass`, `/founders`, `/machines`, `/machines/:id/tap` | logado / máquina (`x-machine-key`) |
| `plans/` | `/plans` e `/admin/plans` | público / MANAGER+ |
| `content/` | `/content/home` | público |
| `support/` | `/support/tickets` e `/admin/support/tickets` | logado / STAFF+ |
| `admin/` | `/admin/summary`, `customers`, `team` | STAFF+ (equipe: OWNER) |
| `identities/` | `/auth/email/start`, `email/verify`, `handoff`, `handoff/redeem`, `/me/identities` | público / logado (uma conta, várias formas de entrar: ver `integracao-site/`) |
| `payments/` | `/subscription` (+ `pause`, `resume`, `cancel`, `change`), `/payments/checkout`, `/payments/:id`, `/payments/webhooks/mercadopago` | logado / Mercado Pago (ver `pagamentos/LEIA-ME.md`) |
| `bot/` | `/bot/webhook`, `/auth/whatsapp/start`, `check`, `/account/whatsapp`, `/admin/bot/pendencias`, `novidade` | Meta / público / logado / adm |
| `health/` | `/health` | público (usado pelo deploy) |

## 3. Como uma requisição anda
1. `tokenFrom()` (`common/auth.ts`) lê o token: `Authorization: Bearer ...` (app) ou cookie `orange_session` (web).
2. `AuthGuard` busca a sessão em `auth_sessions` pelo **sha256 do token** (o token em si nunca fica no banco), confere validade e papel.
3. `@CurrentUser()` entrega o usuário do banco ao handler.
4. O DTO é validado; campo extra → 400.
5. Erro de regra: `fail(status, 'codigo', 'Mensagem em português.')` (`common/errors.ts`) → sempre `{ "error": { "code", "message" } }`.
6. Resposta com o objeto `user` sempre igual, montado em `common/user-view.ts`.

## 4. Login e sessões
- **Sessão do app:** ~6 meses. **Sessão web (site/painel):** 12 h. Mesma tabela, ver `APP_SESSION_TTL_MS` / `WEB_SESSION_TTL_MS`.
- **Logout** apaga a sessão; trocar senha ou excluir conta apaga todas (`revokeAll`).
- **Código no WhatsApp** (`auth/phone/phone-auth.service.ts`): vale 5 min, reenviar após 60 s, 5 tentativas por código, 5 envios por número/hora, 20 por IP/hora. O código fica só como sha256 em `phone_otp_codes`.
- **Quem envia** é escolhido pelo token `OTP_SENDER`: `WhatsAppSender` com `WHATSAPP_TOKEN`, senão `ConsoleSender` (código no terminal). Trocar por SMS = nova classe com o mesmo formato, sem mexer no resto. Detalhes da Meta: `backend/docs/LOGIN-WHATSAPP.md`.
- **Web:** e-mail/senha (`password.ts`), Google/Apple (`oauth.service.ts`), MFA por app autenticador (`totp.ts`, segredo cifrado com `MFA_ENCRYPTION_KEY`).
- **Papéis:** `@Auth()` = logado; `@Auth('STAFF'|'MANAGER'|'OWNER')` = esse papel ou maior (`ROLE_RANK` em `user-view.ts`). Só o OWNER muda papéis (`PATCH /admin/team/:userId`).

## 5. Banco (`prisma/schema.prisma`)
| Tabela | Para quê |
|---|---|
| `users` | todas as pessoas (cliente e equipe), papel, telefone, e-mail |
| `auth_sessions` | sessões de app e web (hash do token) |
| `auth_challenges` | passo de MFA no login |
| `password_reset_tokens` | links de redefinir senha |
| `oauth_accounts` | vínculo Google/Apple |
| `phone_otp_codes` | códigos do WhatsApp (hash, tentativas, IP) |
| `consents` | consentimentos LGPD (marketing, termos) |
| `wallet_ledger` | saldo como extrato: cada crédito/débito é uma linha (`LedgerKind`); saldo = soma |
| `machines` | máquinas/pontos e status (`MachineStatus`) |
| `plans` | planos e preços (`PlanInterval`), editados no painel |
| `support_tickets`, `ticket_messages` | suporte |
| `email_otp_codes`, `handoff_codes`, `account_merges` | código por e-mail, passar a sessão do site para o app e registro de contas juntadas |
| `subscriptions`, `payments`, `payment_events` | assinatura, pagamentos e eventos do webhook do Mercado Pago |
| `wa_contacts`, `wa_logins`, `wa_seen_messages`, `team_tasks` | bot do WhatsApp: contatos, login pelo bot, mensagens já tratadas e pendências da equipe |

A migration `20261223030000_login_unico` juntou os clientes do app (`mobile_customers`) em `users` e trocou `ADMIN` por `OWNER`.

## 6. Como fazer as mudanças comuns
**Rota nova**
1. Escreva no contrato (rota, entrada, saída, erros, papel).
2. Crie ou use o módulo da área; DTO com `class-validator`.
3. Ponha `@Auth(...)` (toda rota `/admin` precisa de papel).
4. Registre o módulo em `src/app.module.ts` se for novo.
5. `npm run build` e teste com `curl` (o README tem exemplos de login).

**Campo ou tabela nova**
1. Edite `prisma/schema.prisma`.
2. Crie `prisma/migrations/AAAAMMDDHHMMSS_nome/migration.sql` (SQL revisado à mão, nada destrutivo sem backup).
3. Confira: `npx prisma migrate diff --from-config-datasource --to-schema prisma/schema.prisma --script` deve sair vazio.
4. `npm run build` (regera o Prisma Client). A migration roda sozinha no próximo `npm start`.

**Texto da Início / preço** → não mexa no app: `src/content/home.content.ts` ou o painel de planos.

**Variável nova** → adicione em `.env.example` com comentário. Nunca valor real.

## 7. Variáveis de ambiente (`backend/.env.example`)
| Grupo | Variáveis | Sem elas |
|---|---|---|
| Base | `PORT`, `NODE_ENV`, `FRONTEND_URL`, `DATABASE_URL` | não sobe |
| Donos iniciais | `SEED_ADMIN_USERS` (senha ≥ 16) | ninguém entra no painel |
| MFA | `MFA_ENCRYPTION_KEY` | deriva de `DATABASE_URL` (defina em produção) |
| E-mail | `SMTP_*` | redefinir senha não envia |
| Google/Apple | `GOOGLE_*`, `APPLE_*` | botão some (`/auth/oauth/providers`) |
| WhatsApp | `WHATSAPP_*` | código vai para o terminal |
| Wallet | `WALLET_*` | `/wallet/pass` indisponível |
| Pagamentos | `MP_*` (ver `pagamentos/LEIA-ME.md`) | modo simulado |
| Bot | ver `.env.example` (seção do bot) | bot desligado |

## 8. Segurança (o que já existe)
Tokens e códigos só como hash; papel conferido no servidor; CORS restrito; campos extras recusados; limite de tentativas no login (20/min nas rotas de login web e OAuth) e no código do WhatsApp; MFA para a equipe; exportar/excluir conta (LGPD); `x-machine-key` para as máquinas. Nginx da VPS adiciona limite por IP em `/api/auth`.

## 9. App iOS × back end (23/12)
Os corpos que o app manda batem com os DTOs. `birthDate` em `PATCH /me` agora existe ("AAAA-MM-DD"; menor de 16 anos → 422 `underage`; migration `20261223070000_birth_date`).
Ainda abertos: `POST /subscription/skip` (pular um mês) e as rotas de fase 2 (pedidos, estoque, cupons), que hoje respondem 404.

## 10. Ainda não existe (fase 2)
Pedidos, retirada nos pontos parceiros, estoque e cupons. Testes automáticos só no envio do WhatsApp e na assinatura do webhook do Mercado Pago. Portar a loja/checkout PHP do João (ver `integracao-site/`).
