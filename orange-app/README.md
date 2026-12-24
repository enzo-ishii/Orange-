# Orange — o que foi feito no código (22–23/12/2026) e o que fica com o João

Para: João (CTO). De: Enzo. Tudo está nesta pasta (`codigo/`). **Nada mexeu no que está no ar** (site, API PHP e banco da Hostinger seguem iguais). No GitHub só ficou uma cópia do app iOS numa branch de `enzo-ishii/Orange-`, liberada pelo Enzo para compilar num Mac da nuvem.

## 1. A mudança principal: back end único em NestJS
O Enzo decidiu ter **um back end só** para app iOS, app Android, site e painel adm: **NestJS 12 + Prisma 7 + MariaDB**, em `backend/`.
- A API PHP da loja/checkout continua no ar por enquanto, mas **vai ser portada para o NestJS**. Isso muda o seu trabalho na loja: código novo de loja deve nascer em `backend/`, não no PHP.
- Um login para tudo; o papel (`OWNER` > `MANAGER` > `STAFF` > `CUSTOMER`) é conferido no servidor. O painel web que você fez e o modo adm do app usam as mesmas rotas `/admin/*`.
- O NestJS **ainda não está em servidor**: roda local (a Hostinger compartilhada não roda Node). A virada depende de uma VPS.

## 2. O que ficou pronto
| Parte | Pasta | O que tem | Testado |
|---|---|---|---|
| Back end | `backend/` | login web (e-mail/senha, Google, Apple, MFA), login por código no WhatsApp, conta e LGPD, saldo/Wallet/Founders/máquinas, planos, conteúdo, suporte, painel adm, uma conta para app + site, pagamentos, bot | Compila; migrations aplicadas num MariaDB novo; fluxos testados com `curl` e testes de unidade (bot, webhook do MP) |
| Pagamentos | `backend/src/payments/` | Mercado Pago: assinatura no cartão (preapproval), avulso via Checkout Pro (Kit Founders), webhook com `x-signature`, pausar/pular/cancelar/trocar | Só em modo simulado. **Não testado com credencial real do MP** |
| Login WhatsApp | `backend/src/auth/phone/` | código de 6 dígitos que chega no WhatsApp (Cloud API da Meta); sem token, o código sai no terminal | **Não testado com a Meta** (falta número e template aprovado) |
| Bot WhatsApp | `backend/src/bot/` | boas-vindas, novidades com aceite, atendimento vira chamado, pendências da equipe, login "ao contrário" (desligado) | 8 de 8 testes + fluxo pelo webhook local. **Não testado com a Meta** |
| Contas app + site | `backend/src/identities/` + `integracao-site/` | uma pessoa, várias formas de entrar; juntar contas só com os dois lados verificados; plano de migração do banco PHP | Testado local. **Migração real não feita** (faltam os itens da seção 4) |
| App iOS | `ios/` | SwiftUI, cliente + modo adm com o mesmo login, modo demonstração | Compilou e passou nos testes (unidade + percurso de interface) num Mac do GitHub Actions. **Instalação pelo xtool no Windows não testada** |
| Infra | `infra/local/`, `infra/vps/` | Docker local (MariaDB + API + Mailpit); VPS Ubuntu com Nginx, systemd, deploy com rollback, backup diário | Local testado. **VPS não testada** (não existe ainda) |
| Revisão | `revisao/` | revisão de segurança e qualidade; os achados graves foram corrigidos e conferidos | — |

**App Android: não existe ainda.** O back end e o contrato já servem para ele.

## 3. Por onde começar a ler
1. `docs/README.md` — mapa de tudo e regras para qualquer mudança.
2. `backend/docs/API-CONTRATO.md` — rotas e formatos (manda sobre o código).
3. `docs/BACKEND.md` — como o back end funciona e passo a passo de rota/tabela nova.
4. `backend/README.md` (rodar local), `ios/LEIA-ME.md`, `pagamentos/LEIA-ME.md`, `bot-whatsapp/README.md`, `integracao-site/INTEGRACAO-APP-SITE.md`, `infra/*/README.md`.

## 4. O que o João precisa fazer e resolver
**Mandar para fechar a migração das contas (pedido em aberto):**
1. Estrutura do banco `<prefixo>_orangeofc`: hPanel › phpMyAdmin › Exportar › só **Estrutura** (sem dados de clientes).
2. Zip da API PHP com `public_html/src` e `public_html/migrations`. **Não mandar `orange-config.php`** (tem senhas).
3. Suas mudanças locais de 22/12 ainda não publicadas (checkout, conta, métricas, cupom com reserva de 30 min).

**Resolver / decidir:**
4. **Credenciais do back end legado:** trocar senhas e chaves (banco, SMTP) antes da virada; detalhes com o Enzo.
5. **Portar a loja/checkout para o NestJS** (pedidos, retirada nos pontos, estoque, cupons = fase 2; hoje essas rotas respondem 404). Seguir a ordem do contrato: rota no contrato → back end → apps.
6. **Servidor para o NestJS** (VPS): escolher e contratar com o Enzo; o kit `infra/vps/` já está pronto.
7. **Segurança da equipe:** hoje a equipe ainda entra pelo código do WhatsApp sem 2ª etapa. Recomendado exigir TOTP para OWNER/MANAGER/STAFF antes de abrir para clientes.
8. **Excluir conta apaga o histórico financeiro** em cascata: decidir com o jurídico se guarda anonimizado.
9. Ajustes leves da revisão: o toque na máquina não confere se ela está ligada; consentimento grava sem o "aceito os termos"; a migração do PHP deve respeitar e-mail/telefone verificados.
10. Fazer o aceite técnico: rodar `infra/local/` e o app no modo demonstração e conferir os fluxos.

**Depende de contas que o Enzo precisa abrir (você pode ajudar a configurar):**
- Meta / WhatsApp Business: número, token e template `orange_login` aprovado (`backend/docs/LOGIN-WHATSAPP.md`).
- Mercado Pago: credenciais de teste e produção, webhook secret. Pix Automático exige CNPJ e outro gateway (Asaas, Efí ou Iugu).
- Apple Developer Program: publicar o app e o cartão na Wallet.
- Número real do WhatsApp de suporte no app (`AppConfig.supportWhatsApp`).

## 5. Cuidados
- **Pastas duplicadas:** `pagamentos/`, `login-whatsapp/` e `bot-whatsapp/backend/` são cópias antigas do que já está em `backend/`. **Edite só `backend/`.** Vão ser apagadas com o OK do Enzo.
- Sobram branches antigas no GitHub (`enzo-ishii/orange-projeto` e `enzo-ishii/Orange-`) de testes e da compilação do iOS; só o Enzo pode apagar. Não contêm segredos.
- Textos para o cliente: nada de "sem açúcar", "100% natural", "100% laranja" ou "proteico" sem revisão (ANVISA). Preços e planos nunca fixos no código: vêm de `/api/plans`.
- Segredos só em `.env`; os modelos são os `.env.example`.
