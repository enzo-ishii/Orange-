# Orange — documentação do código (comece aqui)

Atualizado em 23/12/2026. Todo o código fica em `/mnt/project-files/codigo/`. **Nada vai para o GitHub** (regra do Enzo).
Este índice aponta para os guias que já existem em cada pasta; não repete o que eles dizem.

## Mapa
| Pasta | O que é | Estado | Guia |
|---|---|---|---|
| `backend/` | API única (NestJS + Prisma + MariaDB) para iOS, Android, site e painel adm | Base pronta, testada local | [BACKEND.md](BACKEND.md), `backend/README.md`, `backend/docs/API-CONTRATO.md` |
| `ios/` | App iOS em SwiftUI (cliente + modo adm com o mesmo login) | Estável; compilou e passou nos testes num Mac do GitHub Actions | `ios/LEIA-ME.md` (estrutura, regras, xtool no Windows, modo demonstração), `ios/OrangeApp/Features/Admin/LEIA-ME.md` |
| `pagamentos/` | Origem do módulo Mercado Pago + assinatura, já encaixado em `backend/src/payments/` | Encaixado | `pagamentos/LEIA-ME.md` |
| `bot-whatsapp/` | Guia do bot (o código está em `backend/src/bot/`) | Pronto; falta conta Meta | `bot-whatsapp/README.md` |
| `revisao/` | Revisão de segurança e qualidade | Concluída | `revisao/REVISAO-GERAL.md` |
| `login-whatsapp/` | Envio do código pelo WhatsApp (Cloud API da Meta) | Código pronto; falta conta Meta | `backend/docs/LOGIN-WHATSAPP.md` |
| `infra/` | `local/` (Docker: banco + API + Mailpit) e `vps/` (Ubuntu, Nginx, systemd, deploy, backup) | Local testado; VPS não existe ainda | `infra/local/README.md`, `infra/vps/README.md` |
| `integracao-site/` | Proposta de uma conta só para app + site e migração do banco PHP | Proposta v1 | `integracao-site/INTEGRACAO-APP-SITE.md` |

**Atenção:** `pagamentos/`, `login-whatsapp/` e `bot-whatsapp/backend/` são cópias antigas. O código vivo está só em `backend/`.
Resumo para o João (feito e a fazer): [`../README.md`](../README.md).

## Como as peças conversam
```
App iOS / Android ──Bearer──┐
Site Next.js ──────cookie───┼──> API NestJS (/api) ──> MariaDB
Painel adm (app ou web) ────┘        │
                                     ├──> WhatsApp Cloud API (código de login)
                                     ├──> Mercado Pago (pagamento, assinatura, webhook)
                                     └──> Apple Wallet (cartão Orange)
```
Um login só. O papel (`OWNER` > `MANAGER` > `STAFF` > `CUSTOMER`) vem do banco e é conferido no servidor em toda rota `/admin`.
O app só troca de interface; quem decide o que a pessoa pode fazer é a API.

## Regras para qualquer mudança
1. **Contrato primeiro.** Rota ou campo novo entra em `backend/docs/API-CONTRATO.md`, depois no back end, depois nos apps.
2. **Nada de preço ou texto de venda fixo no app.** Preços e planos saem de `/api/plans`; textos da Início de `/api/content/home`.
3. **Dinheiro em centavos, telefone E.164 (+5561...), datas ISO em UTC.**
4. **Textos para o cliente:** sem "sem açúcar", "100% natural", "100% laranja" ou "proteico/proteína" sem revisão (ANVISA, IN 75/2020).
5. **Segredos só em `.env`** (nunca no código, nunca em print). Modelos em `*.env.example`.
6. Mudou o banco: migration nova em `backend/prisma/migrations/` (ver BACKEND.md).

## O que ainda depende de fora do código
- Conta Meta (WhatsApp Business) e template `orange_login` aprovado.
- Credenciais do Mercado Pago; CNPJ para Pix Automático.
- Apple Developer Program (app na loja e cartão Wallet).
- VPS (o back end ainda roda só local).
