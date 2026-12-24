# Integração do app com o site e as contas (proposta v1, 23/12/2026)

Objetivo: a mesma pessoa tem **uma conta só** e vê as mesmas coisas no app (iOS/Android), no site (bebaorange.com) e no painel adm.
Como: o site deixa de falar com a API PHP e passa a usar o **back end único NestJS** (`codigo/backend/`, contrato em `backend/API-CONTRATO.md`). Um banco, uma API, nada de sincronizar dados entre dois sistemas.

Nada aqui mexe no site, na API PHP ou no banco que estão no ar. A troca só acontece quando houver servidor para o NestJS (a Hostinger compartilhada não roda Node).

---

## 1. Desenho

```
 App iOS / Android ──Bearer──┐
 Site bebaorange.com ─cookie─┼──► API NestJS (api-app.bebaorange.com/api) ──► MariaDB único
 Painel adm (web e app) ─────┘        └─ Mercado Pago · WhatsApp Cloud API · SMTP
```

- **Site**: continua Next.js estático (`out/`), hospedado onde está. Só troca a URL da API e as telas de conta passam a chamar as rotas do contrato.
- **Sessão no site**: cookie `orange_session` HttpOnly, Secure, `SameSite=Lax`, `Domain=.bebaorange.com`, 12 h. No app, Bearer de 180 dias (já no contrato).
- **CORS**: só `https://bebaorange.com`, `https://www.bebaorange.com`, `https://app.bebaorange.com`, com `credentials: true`. App não precisa de CORS.
- **CSRF** (só web, por causa do cookie): toda rota que altera algo exige o header `X-Client: web` + checagem de `Origin`. Bearer não precisa.

## 2. Contas: uma pessoa, várias formas de entrar

Hoje: site entra por **e-mail/senha e Google**; app entra por **código no WhatsApp**. Proposta: a conta (`users`) fica separada das formas de entrar (`user_identities`).

| Tipo | Onde entra | Verificado quando |
|---|---|---|
| `phone` | app e site | código do WhatsApp confirmado |
| `email` (com senha opcional) | site (e app, para vincular) | clicou no link ou digitou o código do e-mail |
| `google` | site | sempre (Google confirma o e-mail) |
| `apple` | reservado | — |

### Regras de vínculo (o mais importante)
1. **Junta sozinho só quando os dois lados estão verificados.** Ex.: conta do site com e-mail verificado `x@gmail.com` e a pessoa entra no site pelo Google com `x@gmail.com` → mesma conta (já é assim hoje).
2. **Telefone digitado no cadastro do site não conta como verificado.** Quem entrar no app com esse número **não** cai direto na conta do site (senão qualquer pessoa que digitou o número errado pegaria a conta de outra).
3. **App, primeira vez** (`isNew: true`): depois do nome/avatar, o app mostra "Já comprou pelo site? Conecte sua conta" → digita o e-mail → recebe código de 6 dígitos no e-mail → contas viram uma só. Se o servidor achar uma conta do site com aquele telefone ainda não verificado, ele sugere o e-mail mascarado (`e***@gmail.com`) para facilitar.
4. **Site, logado**: em "Minha conta" aparece "Conectar WhatsApp" → mesmo código do app → telefone passa a ser verificado nessa conta. A partir daí, entrar no app com esse número já abre a conta certa.
5. **Site também ganha "Entrar com WhatsApp"** (mesmas rotas `/auth/phone/*`). Assim, com o tempo, o telefone vira o login principal nos dois.
6. **Conflito** (as duas formas já pertencem a contas diferentes, cada uma com dados): o servidor junta na conta **mais antiga**, move pedidos, saldo, assinatura e tickets, soma o saldo, mantém o menor número Founders e grava em `account_merges` (para desfazer à mão se precisar). Só roda depois de a pessoa provar as duas (já logada em uma + código da outra). Se as duas tiverem **assinatura ativa**, não junta: vai para o suporte.
7. Não dá para remover a última forma de entrar. Excluir conta (LGPD) apaga tudo, inclusive as identidades.

Atenção App Store (regra 4.8): se um dia o **app** oferecer "Entrar com Google", tem que oferecer "Entrar com Apple" também. Com só WhatsApp + e-mail, não precisa.

## 3. Rotas novas para o contrato (proposta, combinar com a conversa do back end)

| Método | Rota | Uso |
|---|---|---|
| POST | `/auth/email/start` `{ email }` | manda código de 6 dígitos por e-mail (login ou vínculo) → `{ expiresIn: 600 }` |
| POST | `/auth/email/verify` `{ email, code }` | sem sessão: entra (`{ token, user, isNew }`); com sessão: **vincula** o e-mail → `{ user }` |
| POST | `/auth/phone/verify` | mesmo comportamento: com sessão, vincula o telefone em vez de logar |
| POST | `/auth/login` · `/auth/oauth/google/*` | já citados no contrato (web) |
| POST | `/auth/password/forgot` · `/auth/password/reset` | o que o PHP já faz hoje |
| GET | `/me/identities` | `{ identities: [{ id, type, value (mascarado), verified, createdAt }] }` |
| DELETE | `/me/identities/{id}` | `409 last_identity` se for a última |
| POST | `/auth/handoff` | logado no app → `{ code, expiresIn: 60 }` (uso único) |
| POST | `/auth/handoff/redeem` `{ code }` | site troca o código por cookie. Serve para o app abrir o site já logado (ex.: checkout web, Termos) |
| GET | `/products` | produtos/kits da loja (preço do banco, nada fixo) |
| GET | `/orders` · `/orders/{id}` | pedidos do cliente, **de qualquer canal** (falta no contrato hoje: o app não tinha como ver pedidos do site) |
| POST | `/checkout` `{ items, couponCode?, pickupPointId }` | porta do checkout do João (reserva do cupom por 30 min) → `{ order, checkoutUrl }` |
| GET | `/pickup-points` | pontos de retirada |

Erros novos: `409 identity_taken` (já é de outra conta → abre o fluxo de junção), `409 merge_blocked` (duas assinaturas ativas), `409 last_identity`.
Campo novo em `Order`: `channel: "web"|"ios"|"android"|"admin"` (para métricas).

## 4. O que fica igual nos dois lados

- **Pedidos, saldo, Founders, assinatura e suporte**: uma tabela cada. Comprou no site, aparece no app e vice-versa, na hora.
- **Founders**: o número sai no 1º pagamento aprovado, venha de onde vier (`claimFounders`, já no módulo de pagamentos).
- **Pagamento**: Mercado Pago pelo mesmo módulo `payments/`; o webhook é um só.
- **Consentimento**: Termos/Privacidade com versão, guardados por conta (`/me/consents`), aceitos uma vez valem nos dois. Cookies do site (Pixel/GA4) são outra coisa: ficam no navegador e não vão para a conta.
- **E-mails**: o NestJS passa a mandar os e-mails que o PHP manda (confirmação, boas-vindas, senha, comunicados) com os mesmos HTMLs claros de 26/11. `email_unsubscribes` **tem que** vir na migração.
- **Painel adm**: o painel web do João (OWNER/MANAGER/STAFF) e o modo adm do app usam as mesmas rotas `/admin/*` e o mesmo login. Papéis: OWNER→`owner`, MANAGER→`manager`, STAFF→`staff`.

## 5. Abrir o app a partir do site (e o contrário)

- **Links universais / App Links**: `bebaorange.com/.well-known/apple-app-site-association` e `assetlinks.json` (Android). Caminhos que abrem o app se ele estiver instalado: `/conta`, `/pedidos/*`, `/founders`, `/suporte/*`. Sem app, abre a página no site normalmente.
- **Banner no site** (Smart App Banner no iPhone) quando o app estiver na loja.
- **Do app para o site**: Termos, Privacidade, ajuda e checkout web usam `/auth/handoff` para não pedir login de novo.

## 6. Migração das contas que já existem (PHP + banco `<prefixo>_orangeofc`)

Princípio: copiar, nunca mover. O banco do PHP fica intacto até o fim e é a volta se algo der errado.

1. **Ensaio local** (pode ser feito já, no Docker de `codigo/infra/local/`): importar uma cópia do banco, rodar o script de importação, conferir contagens.
2. **Mapa** (nomes de colunas a confirmar com o schema real):
   - `users` do PHP → `users` novo (uuid novo + coluna `legacy_id` com o id antigo), papel: OWNER/MANAGER/STAFF → owner/manager/staff, resto `customer`.
   - e-mail → identidade `email` (verificado se `email_verified` estava marcado); hash da senha copiado como está.
   - login Google (id do Google) → identidade `google`.
   - telefone do cadastro, se houver → identidade `phone` **não verificada** (regra 2).
   - pedidos, itens, cupons e usos → tabelas novas, ligados pelo `legacy_id`. Valores em centavos.
   - `email_unsubscribes`, `broadcasts` → copiar. Tokens de verificação/senha pendentes e sessões → **não** copiar (todo mundo entra de novo uma vez).
3. **Senhas**: o PHP usa `password_hash` (bcrypt, prefixo `$2y$`). O Node confere o mesmo hash trocando o prefixo para `$2b$` (mesmo algoritmo). Ninguém precisa trocar a senha. No 1º login o servidor pode regravar o hash no formato novo.
4. **Virada** (precisa do servidor Node): avisar no site, congelar cadastro/compra por ~30 min, exportar, importar, conferir (nº de contas, pedidos, soma dos valores, cupons usados), trocar a URL da API no site, testar login antigo + Google + compra Pix de teste. Volta: apontar o site para a API PHP de novo (nada foi apagado).
5. **Depois de 30 dias estável**: desligar a API PHP e guardar um backup do banco antigo.

Esboço do script (SQL, MariaDB, mesmo servidor):
```sql
INSERT INTO users (id, legacy_id, name, email, role, created_at)
SELECT UUID(), u.id, u.name, LOWER(u.email),
       CASE u.role WHEN 'OWNER' THEN 'owner' WHEN 'MANAGER' THEN 'manager' WHEN 'STAFF' THEN 'staff' ELSE 'customer' END,
       u.created_at
FROM orangeofc.users u;

INSERT INTO user_identities (id, user_id, type, value, secret_hash, verified_at, created_at)
SELECT UUID(), n.id, 'email', LOWER(u.email), REPLACE(u.password_hash, '$2y$', '$2b$'),
       IF(u.email_verified, u.created_at, NULL), u.created_at
FROM orangeofc.users u JOIN users n ON n.legacy_id = u.id
WHERE u.email IS NOT NULL;
-- google, telefone, pedidos e cupons seguem o mesmo padrão quando o schema real chegar
```

## 7. Como ficou no back end (feito em 23/12)

Mais simples que a tabela `user_identities` proposta acima, com o mesmo efeito: `users.phone` e `users.email` continuam únicos e ganharam `phoneVerifiedAt` e `emailVerifiedAt` (+ `legacyId`). O Google segue em `oauth_accounts`. Tabelas novas: `email_otp_codes`, `handoff_codes`, `account_merges`.
Código: `codigo/backend/src/identities/` (regras em `identities.service.ts`), `auth/phone/phone-auth.controller.ts` (verify entra ou vincula) e `auth/auth.service.ts` (Google em conta com e-mail não verificado apaga a senha antiga). Rotas e respostas: seção "Contas app + site (v2)" do `docs/API-CONTRATO.md`.
Testado local (MariaDB 11.4, todas as migrations, `prisma migrate diff` vazio, `tsc` ok): conta do site + login no app + código no e-mail = uma conta só; telefone só digitado no site não abre a conta do site e sugere o e-mail mascarado; site logado conectando um WhatsApp de outra conta junta na mais antiga; handoff vale uma vez só; não deixa remover a última forma de entrar.
Limite conhecido: a conta guarda um e-mail só. Se duas contas com e-mails diferentes forem juntadas, o e-mail da conta mais nova deixa de entrar (o Google dela continua).

## 8. Ordem sugerida

1. ~~Back end: contas verificadas + rotas de vínculo~~ (feito em 23/12). Falta `/orders`.
2. App: tela "Conecte sua conta do site" e lista de pedidos.
3. Site: telas de conta chamando o NestJS em ambiente de teste (local), "Entrar com WhatsApp" e "Conectar WhatsApp".
4. Portar a loja/checkout do João para o NestJS (depende do código dele).
5. Ensaio de migração local com a cópia do banco.
6. Servidor Node (VPS) → virada.

## 9. O que preciso do Enzo (ou do João) para fechar a migração

- **Estrutura do banco `<prefixo>_orangeofc`, sem dados**: hPanel → Bancos de dados → phpMyAdmin → banco `<prefixo>_orangeofc` → Exportar → Personalizado → em "Saída" marcar só **Estrutura** → Executar. Mandar o `.sql` aqui.
- **Código da API PHP** do `api-app.bebaorange.com`: zip de `public_html/src` e `public_html/migrations` (**sem** `orange-config.php`, que tem senhas).
- **As mudanças locais do João de 22/12** (checkout, conta, métricas, cupom com reserva) ainda não publicadas: um zip da pasta dele, ou ele mesmo manda aqui.
- Decidido (23/12): no site, o WhatsApp fica como opção ao lado de e-mail e Google (fácil de mudar depois).
