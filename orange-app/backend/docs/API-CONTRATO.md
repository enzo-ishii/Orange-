# Contrato da API Orange (v1) — iOS, Android, web e painel

Uma API só para todos os clientes. Este arquivo manda: se o código divergir, o código está errado.
Rascunho de 2026-12-23. Mudança que quebra cliente = nova linha em "Histórico" no fim.

## Básico
- Base: `https://api-app.bebaorange.com/api` (o app lê de config; a VPS pode trocar o host, nunca o caminho).
- JSON UTF-8. Datas ISO 8601 UTC (`2026-12-23T02:50:00Z`). Dinheiro sempre em centavos inteiros (`priceCents`). Telefone sempre E.164 (`+5561987654321`).
- Campos em camelCase. Ids são strings (uuid). Campo sem valor vem `null`, nunca some.
- Headers do app: `Authorization: Bearer <token>`, `X-Client: ios|android|web`, `X-App-Version: 1.0.0`.
- Web pode continuar com o cookie `orange_session`; o servidor aceita cookie OU Bearer na mesma sessão. Escrita com cookie só vale vinda de uma origem de `FRONTEND_URLS` (senão `403 forbidden`); Bearer não tem essa checagem.

- `GET /health` (sem login) → `{ status: "ok" }` ou `503 unavailable` se o banco cair. Usado pelo deploy.

## Erro (sempre igual)
```json
{ "error": { "code": "invalid_code", "message": "Código incorreto.", "fields": { "phone": "inválido" } } }
```
`message` é em português e pode ir direto pra tela. `fields` só em 422. O app decide pelo `code`, nunca pelo texto.

| HTTP | code | Quando |
|---|---|---|
| 400 | `bad_request` | JSON quebrado |
| 401 | `unauthenticated` | sem token, vencido ou revogado → app volta pro login |
| 403 | `forbidden` | logado, mas o papel não pode |
| 404 | `not_found` | |
| 409 | `conflict` | ex.: estoque acabou, cupom já usado |
| 410 | `code_expired` | código do WhatsApp venceu |
| 422 | `validation` / `invalid_code` | campos inválidos / código errado |
| 429 | `rate_limited` | header `Retry-After` em segundos |
| 500 | `internal` | |

## Sessão e token
- Token opaco de 32 bytes (base64url), guardado no servidor só como sha256 (`auth_sessions`). Validade 180 dias para cliente no app; 12 h na web e para a equipe (staff+), mesmo no app. No iPhone fica no Keychain; no Android no EncryptedSharedPreferences.
- `POST /auth/logout` revoga o token atual. Excluir a conta revoga todos.

## Usuário (objeto `user`, igual em toda resposta)
```json
{ "id": "uuid", "name": "Enzo", "phone": "+5561987654321", "email": null,
  "role": "customer", "avatar": "gomo", "birthDate": "2000-05-01", "foundersNumber": 12, "createdAt": "2026-12-23T02:50:00Z" }
```
`role`: `customer` | `staff` | `manager` | `owner`. `avatar`: `gomo` | `laranja` | URL da foto | `null`.
Um login só (mesmo telefone/e-mail). O app abre a interface adm quando `role != customer`, mas quem barra é o servidor.

## Papéis (o servidor confere em TODA rota /admin)
| Área | staff | manager | owner |
|---|---|---|---|
| resumo, pedidos, retirada, suporte | sim | sim | sim |
| clientes | só leitura | sim | sim |
| estoque, cupons, planos | não | sim | sim |
| equipe (trocar papel) | não | não | sim |

## Login por código no WhatsApp (iOS, Android e web)
| Método | Rota | Corpo → Resposta |
|---|---|---|
| POST | `/auth/phone/start` | `{ phone, channel: "whatsapp" }` → `{ channel, expiresIn: 300, resendIn: 60 }` |
| POST | `/auth/phone/verify` | `{ phone, code }` → `{ token, user, isNew }` |
| POST | `/auth/logout` | → `204` (Bearer ou cookie) |
| GET | `/auth/me` | → `{ user }` |

Regras: código de 6 dígitos, vale 5 min, 5 tentativas, reenvio após 60 s, 5 envios/hora por número e 20/hora por IP. Só o hash do código fica salvo (`phone_otp_codes`). Erros próprios: `422 not_on_whatsapp`, `503 send_failed`. `channel: "sms"` fica reservado (ainda sem provedor de SMS). Rodando local com `OTP_DEV_CONSOLE=true` e sem `WHATSAPP_TOKEN`, o código aparece no terminal da API. `isNew: true` → app vai pra tela de nome e avatar.
Login por e-mail/senha e Google continua para a web (`/auth/login`, `/auth/oauth/*`) e devolve o mesmo `user`.

## Conta
| Método | Rota | Uso |
|---|---|---|
| PATCH | `/me` | `{ name?, avatar?, birthDate?: "AAAA-MM-DD" }` → `{ user }` · menor de 16 anos → `422 underage` |
| PUT | `/me/consents` | `{ version, terms: true, marketing: bool }` → `204` (guarda histórico) |
| POST | `/me/export` | → JSON com todos os dados (LGPD art. 18) |
| DELETE | `/me` | apaga a conta e revoga sessões → `204` |

## Saldo, cartão, Founders, máquinas
| Método | Rota | Resposta |
|---|---|---|
| GET | `/wallet` | `{ balanceCents, entries: [{ id, kind: "credit"|"spend"|"bottle_return"|"adjust", amountCents, description, createdAt }] }` |
| GET | `/wallet/pass` | arquivo `.pkpass` (iOS) · `501 not_configured` até ter certificado |
| GET | `/founders` | `{ total: 1000, taken, available }` |
| GET | `/machines` | `{ machines: [{ id, name, address, lat, lng, status: "online"|"offline"|"maintenance", hours, hasJuice, acceptsReturns, bottlesAvailable }] }` |
| POST | `/machines/{id}/tap` | só a máquina (`X-Machine-Key`): `{ nfcId, requestId, action: "spend"|"return", amountCents?, bottles? }` (`requestId` único por toque: reenvio não repete) → `{ name, balanceCents }` · `409 insufficient_balance` |

## Planos, assinatura e conteúdo (preços saem daqui, nada fixo no app)
| Método | Rota | Resposta |
|---|---|---|
| GET | `/plans` | `{ plans: [{ id, name, subtitle, bottles, frequency: "monthly"|"once", priceCents|null, cashbackPercent, highlight, available }] }` (`priceCents: null` = "Em breve") |
| GET | `/subscription` | `{ subscription: Subscription | null }` |
| POST | `/subscription` | `{ planId, paymentMethod: "pix_auto"|"card"|"apple_pay" }` → `{ subscription, checkoutUrl|null }` |
| POST | `/subscription/{action}` | `pause {months: 1-3}` · `resume` · `cancel` · `change {planId}` · `skip` (pula a próxima cobrança; volta sozinho) → `{ subscription }` |
| GET | `/content/home` | `{ news: [{ id, tag, title, body }], faq: [{ q, a }] }` |

`Subscription`: `{ id, plan: Plan, status: "pending"|"active"|"paused"|"cancelled", amountCents, pickupsUsed, pickupsTotal, nextChargeAt, pausedUntil, paymentMethod }`. `POST /subscription` aceita `cardToken` opcional. Erros: `422 payment_refused`, `422 email_required`, `502 gateway_unavailable`, `501 not_configured`. `/subscription*` e `/payments/*` (Mercado Pago) são do módulo `payments/` (conversa de pagamentos).

## Suporte (cliente)
| Método | Rota | Uso |
|---|---|---|
| GET | `/support/tickets` | `{ tickets: [Ticket] }` |
| POST | `/support/tickets` | `{ subject, category, message }` → `{ ticket }` |
| GET | `/support/tickets/{id}` | `{ ticket, messages: [{ id, author: "customer"|"team", content, createdAt }] }` |
| POST | `/support/tickets/{id}/messages` | `{ content }` → `{ message }` |

`Ticket`: `{ id, subject, category: "pedido"|"pagamento"|"conta"|"produto"|"outro", status: "open"|"in_progress"|"resolved"|"closed", lastMessageAt, createdAt }`.

## Painel adm (mesmo login, Bearer ou cookie, papel conferido no servidor)
| Método | Rota | Resposta | Papel |
|---|---|---|---|
| GET | `/admin/summary` | `{ salesTodayCents (null p/ staff), ordersPending, pickupsToday, pickups: [Order], openTickets }` | staff |
| GET | `/admin/customers?q=&page=` | `{ customers: [{ id, name, subtitle, state: "active"|"paused"|"none"|"support" }], page, pageSize, total }` | staff |
| GET | `/admin/customers/{id}` | `{ customer: { id, name, phone, email, foundersNumber, plan, subscriptionPaused, walletBalanceCents, orders, tickets } }` | staff |
| GET | `/admin/support/tickets?status=` | `{ tickets: [Ticket + customerName] }` | staff |
| GET | `/admin/support/tickets/{id}` | `{ ticket, messages }` | staff |
| POST | `/admin/support/tickets/{id}/reply` | `{ content, status? }` → `{ message }` | staff |
| PATCH | `/admin/customers/{id}` | `{ subscriptionPaused }` → true pausa sem data, false retoma · 404 sem assinatura | manager |
| GET/POST | `/admin/plans` · PATCH/DELETE `/admin/plans/{id}` | `{ plans }` / `{ plan }` | manager |
| GET | `/admin/team` | `{ members: [{ id, name, phone, email, role }] }` | owner |
| PATCH | `/admin/team/{userId}` | `{ role }` → `{ member }` · ninguém troca o próprio papel · virar customer derruba as sessões | owner |

**Fase 2 (loja, ainda não existe no NestJS):** `GET /admin/orders?q=&status=` → `{ orders }` (`q` busca nome, celular com ou sem +55/DDD, ou número do pedido), `PATCH /admin/orders/{id}` `{ status }` (retirada = `picked_up`), `GET /admin/inventory` → `{ items: [{ sku, name, quantity, minimum }] }`, `PATCH /admin/inventory/{sku}` (manager), `GET/POST/PATCH /admin/coupons` → `{ coupons: [{ id, code, percentOff, uses, maxUses, active }] }` (manager).
`Order`: `{ id, number, customerName, summary, totalCents, paymentMethod: "pix"|"card", pickupPoint, pickupUntil, status }`. Status: `pending_payment` → `paid` → `picking` → `ready_for_pickup` → `picked_up`; ou `cancelled`. Sem entrega em casa: retirada em ponto parceiro.
Retirada sem QR (cartão Orange é só NFC): a equipe acha o pedido pela busca e confirma no detalhe.

## Contas app + site (v2, implementado em 23/12)
Detalhe e regras em `/mnt/project-files/codigo/integracao-site/INTEGRACAO-APP-SITE.md`. Uma conta por pessoa; telefone, e-mail e Google são formas de entrar nela.
- `users` ganhou `phoneVerifiedAt`, `emailVerifiedAt` e `legacyId` (id da API PHP, para a migração). Migration `20261223040000_identities` marca como verificados os telefones que já existem (vieram do login por código) e o e-mail igual ao do Google/Apple.
- Só dado **verificado** entra ou junta contas sozinho. Telefone só digitado no site sai daquela conta quando alguém prova o número no WhatsApp. E-mail não verificado: quem prova fica com a conta, mas a senha antiga e as sessões dela caem.

| Método | Rota | Corpo → Resposta |
|---|---|---|
| POST | `/auth/phone/verify` | sem sessão: `{ token, user, isNew, suggestedEmail }` (`suggestedEmail` = e-mail mascarado da conta do site que tinha esse número, para sugerir "Conecte sua conta"). Com sessão: `{ user, linked: true, cardReplaced }` (vincula ou junta; `cardReplaced: true` = o cartão Orange mudou, o app avisa e atualiza a Wallet) |
| POST | `/auth/email/start` | `{ email }` → `{ expiresIn: 600, resendIn: 60 }` (código de 6 dígitos por e-mail; local sem SMTP: aparece no log) |
| POST | `/auth/email/verify` | `{ email, code }` → igual ao de telefone (sem sessão entra, com sessão vincula). Conta da equipe: `403` (equipe entra com senha + MFA) |
| POST | `/auth/handoff` | logado → `{ code, expiresIn: 60 }`, uso único. App abre `https://bebaorange.com/entrar?h=<code>`. Equipe: `403` |
| POST | `/auth/handoff/redeem` | `{ code }` → grava o cookie `orange_session` (12 h) e devolve `{ user }` · `410 code_expired` |
| GET | `/me/identities` | `{ identities: [{ id: "phone"|"email"|<id oauth>, type: "phone"|"email"|"google"|"apple", value (mascarado), verified, createdAt }] }` |
| DELETE | `/me/identities/{id}` | `204` · `409 last_identity` |

- Web: com `X-Client: web` as rotas de entrar gravam o cookie HttpOnly e **não** devolvem `token`. App: devolvem `token` (equipe: 12 h; cliente: 180 dias).
- Junção: fica a conta **mais antiga**; tudo que tem `userId` passa para ela (lista fixa `MOVE_TABLES` em identities.service.ts: tabela nova com dono entra lá), os logins abertos da outra conta caem (a sessão de quem está juntando continua), menor número Founders, registro em `account_merges`. `409 merge_blocked` se as duas tiverem assinatura ativa ou se alguma for da equipe. Se as duas tinham e-mails diferentes, fica o da conta mantida (o outro deixa de entrar).
- Ainda falta (fase 2, depende do código do João): `/products`, `/orders` e `/orders/{id}` do cliente, `/checkout`, `/pickup-points`, `Order.channel`.
- CORS: lista em `FRONTEND_URLS` (vírgula); escrita com cookie de outra Origin leva 403. Cookie em `.bebaorange.com`: `SESSION_COOKIE_DOMAIN=.bebaorange.com` (só nas rotas novas por enquanto).

## Histórico
- 2026-12-23: v1 (+ planos, assinatura e conteúdo pedidos pelo app Swift; formatos do painel pedidos pela interface adm). Implementado em backend/ e testado local, menos fase 2 e pagamentos. Rotas `/mobile/*` viram as de cima (sem prefixo `mobile`: é uma API só).
- 2026-12-23: v2 contas app + site (telefone/e-mail verificados, vínculo, junção, código por e-mail, handoff, /me/identities). Testado local com MariaDB 11.4.
