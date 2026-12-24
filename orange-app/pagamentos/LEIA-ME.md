# Pagamentos e assinatura recorrente (módulo do back end NestJS)

Já encaixado em /mnt/project-files/codigo/backend/ (2026-12-23): src/payments/, schema, migration 20261223050000_payments_subscriptions e PaymentsModule no app.module.ts. Compila, migrations aplicam e o diff do Prisma sai vazio.

## Variáveis (.env)
```
MP_ACCESS_TOKEN=TEST-...        # credencial de teste do MP
PAYMENTS_LOCAL=true             # sem token: simula aprovação (só desenvolvimento). Sem os dois: 501
MP_WEBHOOK_SECRET=...           # "Assinatura secreta" em Suas integrações > Webhooks
PUBLIC_API_URL=https://.../api  # para o MP chamar o webhook (local: túnel tipo ngrok)
PAYMENTS_JOBS=on                # off desliga o job de hora em hora que retoma pausas vencidas
```
Em produção sem `MP_ACCESS_TOKEN` (ou com `PAYMENTS_LOCAL=true`) o servidor não sobe.
Proteções: trava contra assinatura dupla, apaga a assinatura se o cartão for recusado, só aprova se valor e moeda batem, estorno sem outro pagamento aprovado tira o número Founders.

## Rotas (contrato v1)
| Rota | O que faz |
|---|---|
| GET `/subscription` | assinatura aberta ou null |
| POST `/subscription` `{planId, paymentMethod, cardToken?}` | cartão: cria preapproval no MP. Com `cardToken` (gerado no app pelo SDK/Card Form do MP) já fica ativa; sem ele volta `checkoutUrl` para o cliente concluir no MP |
| POST `/subscription/pause` `{months:1-3}` · `/resume` · `/cancel` · `/change {planId}` | pausa/retoma/cancela no MP; troca vale da próxima cobrança |
| POST `/subscription/skip` | pula a próxima cobrança/retirada (pausa até um dia depois da próxima cobrança e volta sozinha) |
| PATCH `/admin/customers/{id}` `{subscriptionPaused}` (manager+) | painel pausa sem data ou retoma |
| POST `/payments/checkout` `{planId}` | pagamento avulso (plano `ONCE`, ex. Kit Founders) via Checkout Pro: Pix, cartão |
| GET `/payments/{id}` | status para o app conferir depois do checkout |
| POST `/payments/webhooks/mercadopago` | confere `x-signature`, busca o estado real no MP, não processa o mesmo aviso duas vezes |

Preço sempre vem do plano no banco (nada fixo). Plano com preço null ou inativo = 409 `plan_unavailable`.
1º pagamento aprovado do cliente chama `claimFounders`.
`pix_auto` e `apple_pay` respondem 501 `not_configured` até a decisão abaixo.

## Mudanças para o contrato
- `Subscription.status` ganha `pending` (aguardando o cliente concluir no checkout).
- `Subscription` ganha `amountCents` e `pausedUntil`. `POST /subscription` aceita `cardToken`.
- Erros novos: 422 `payment_refused`, 422 `email_required` (MP exige e-mail do pagador), 502 `gateway_unavailable`, 501 `not_configured`.

## Pendências fora do código
- Pix Automático: o recorrente do MP (preapproval) é só cartão. Pix Automático precisa de CNPJ e de gateway que o ofereça por API (Asaas, Efí, Iugu). Entra como outro adaptador quando houver CNPJ.
- Apple Pay: confirmar se o MP aceita Apple Pay no Brasil para cobrança recorrente; senão, o app mostra só cartão e Pix.
- App Store: suco é produto físico, então a Apple não exige compra dentro do app (regra 3.1.3(e)); pode cobrar pelo MP.
- Conta MP de produção: dá para abrir com CPF para testar; para vender na meta prevista, CNPJ (ver parecer jurídico).
- Regras de cancelamento/arrependimento (CDC art. 49): ver conversa jurídica antes de publicar os textos.

Teste rápido da assinatura do webhook: `node --test src/payments/mercadopago.signature.test.ts` (Node 24, com strip de tipos).
