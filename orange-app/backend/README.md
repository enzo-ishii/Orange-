# Orange API (back end único)

Uma API para o app iOS, o app Android, o site e o painel dos adms. O contrato (rotas e formatos) está em
[`docs/API-CONTRATO.md`](docs/API-CONTRATO.md) e manda sobre o código.

Stack: NestJS 12 + Prisma 7 + MariaDB/MySQL. Prefixo `/api`. Roda local por enquanto; na VPS é o mesmo comando.

## Rodar local
```bash
npm ci
cp .env.example .env         # ajuste DATABASE_URL e SEED_ADMIN_USERS
npm run build                # gera o Prisma Client e compila para dist/
npm start                    # aplica as migrations, cria o dono (seed) e sobe em http://localhost:4000/api
```
Com `OTP_DEV_CONSOLE=true` no `.env` (e sem `WHATSAPP_TOKEN`), o código de login aparece no terminal (`Código de +55...: 123456`).

## Pastas (uma por área do contrato)
| Pasta | O que tem |
|---|---|
| `src/common/` | `auth.ts` (sessão, `@Auth('PAPEL')`, `@CurrentUser()`), `errors.ts` (formato de erro, `fail()`), `user-view.ts` (objeto `user`, papéis), `paging.ts` |
| `src/auth/` | login web (e-mail/senha, Google/Apple, MFA) e `phone/` (código no WhatsApp: serviço, rotas, `WhatsAppSender`, `ConsoleSender`) |
| `src/account/` | `/me`: perfil, consentimentos, exportar e excluir conta (LGPD) |
| `src/wallet/` | saldo, cartão Wallet, Founders (`founders.ts`), máquinas e toque NFC |
| `src/plans/` | `/plans` público e `/admin/plans` |
| `src/content/` | textos da Início (`home.content.ts`) |
| `src/support/` | chamados do cliente e da equipe |
| `src/admin/` | resumo, clientes e equipe (papéis) |
| `src/health/` | `GET /health` para o deploy |
| `src/identities/` | vínculo de telefone/e-mail/Google, junção de contas, handoff site↔app |
| `src/bot/` | bot de WhatsApp (webhook da Meta, avisos, pendências da equipe) |
| `src/payments/` | Mercado Pago, `/subscription` e `/payments` |
| `prisma/` | `schema.prisma` e migrations (SQL revisado à mão) |

## Regras para mexer
- Rota nova: primeiro no contrato, depois no código. Toda rota `/admin` leva `@Auth('STAFF'|'MANAGER'|'OWNER')`.
- Erro sempre com `fail(status, 'codigo', 'Mensagem em português.')`.
- Dinheiro em centavos, telefone E.164, datas ISO UTC.
- Mudou o banco: edite `schema.prisma`, crie a pasta em `prisma/migrations/` e confira com
  `npx prisma migrate diff --from-config-datasource --to-schema prisma/schema.prisma --script` (deve sair vazio).
- Textos para o cliente: nada de "sem açúcar", "100% natural" ou "proteína" sem revisão (ANVISA).
