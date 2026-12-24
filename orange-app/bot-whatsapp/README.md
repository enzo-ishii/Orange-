# Bot de WhatsApp da Orange

Módulo `bot` do back end único (NestJS). Usa a **API oficial da Meta** e o **mesmo número do login**. Testado aqui: 8 de 8 testes e, num MariaDB novo, `npm run build` + `npm start` (migrações aplicadas, `prisma migrate diff` vazio) com o fluxo completo pelo webhook (login com SIM, boas-vindas, QUERO, chamado de suporte, pendências, mensagem repetida ignorada, webhook sem assinatura recusado). Não foi testado com a Meta de verdade (falta o número/token).

## O que faz
1. **Login**: o principal é o código de 6 dígitos que **chega no WhatsApp da pessoa** (`/auth/phone/*`, já pronto no back end). Opcional, desligado (`BOT_LOGIN_REVERSO=1` liga), há o **login sem custo ("ao contrário")**: o app mostra "Entrar pelo WhatsApp", que abre o WhatsApp com `Entrar na Orange: ORANGE-K7Q2X9` já escrito. A pessoa manda, o bot pergunta "Foi você? Responde SIM" (evita alguém repassar o link para outra pessoa), e só então o app recebe a sessão. Contas da equipe nunca entram por aqui. Código descartável de 6 caracteres, vale 10 min, uso único.
2. **Boas-vindas com o Gominho**: depois do cadastro o app chama `POST /api/account/whatsapp` (caixinha de consentimento). Com o login principal a conversa não está aberta, então vai o template `BOT_TEMPLATE_BOAS_VINDAS` (pago, utilidade); quando a pessoa responde QUERO, o Gominho animado vai junto da confirmação. Com o login ao contrário, as boas-vindas saem logo, na conversa aberta.
3. **Novidades de vez em quando**: só para quem aceitou (caixinha no cadastro ou respondendo *QUERO* depois que o bot ofereceu; caixinha desmarcada desfaz o aceite), das 9h às 20h de Brasília, no máximo 1 a cada 14 dias por pessoa. *SAIR* para na hora. Só o dono dispara.
4. **Atendimento básico**: *oi/ajuda* explica o que o bot faz; outra mensagem de cliente vira chamado no suporte (o mesmo do app e do painel) e recebe "alguém da equipe responde" (no máximo 1 resposta automática por dia).
5. **Pendências da equipe**: quem está em `BOT_EQUIPE` manda no privado do bot `anota: ligar pra Emater sexta`, `pendências`, `feito 12`. Com a IA ligada, dá para mandar a frase solta que ele tira as tarefas. Ficam no banco e em `GET /api/admin/bot/pendencias` (painel). Não escreve no Notion.

## Rotas novas
| Rota | Quem | Para quê |
|---|---|---|
| `GET/POST /api/bot/webhook` | Meta | verificação e mensagens recebidas (assinatura conferida) |
| `POST /api/auth/whatsapp/start` | app (só com `BOT_LOGIN_REVERSO=1`) | devolve `{loginId, pollKey, link, code, expiresIn}` |
| `POST /api/auth/whatsapp/check` | app | `{loginId, pollKey}` → `{status:"pending"}` ou `{status:"ok", token, user, isNew}` |
| `POST /api/account/whatsapp` | logado | `{aceitaNovidades}` da caixinha do cadastro; manda as boas-vindas |
| `GET /api/admin/bot/pendencias` | staff+ | pendências abertas |
| `POST /api/admin/bot/novidade` | owner | `{template, texto, limite?}` |

## Encaixe no back end (JÁ FEITO em 23/12 em codigo/backend; passos ficam de referência)
1. Copiar `backend/src/bot/` para `codigo/backend/src/bot/` e somar `BotModule` em `app.module.ts`.
2. Em `application.ts`: `NestFactory.create(AppModule, { rawBody: true })`. **Obrigatório**: sem isso toda mensagem real é recusada. O webhook só aceita POST sem assinatura com `BOT_WEBHOOK_SEM_ASSINATURA=true` fora de produção (teste local).
3. Colar `prisma/schema-bot.prisma` no fim do `schema.prisma`, copiar a migração `20261223060000_bot_whatsapp`, `npm i @anthropic-ai/sdk` e somar `env-bot.example` ao `.env`.

## Mídia
`midia/gominho-oi-sticker.webp` (512x512, 290 KB, animada) e `midia/gominho-oi.mp4` (480x480, 60 KB, sem som), feitas do `mascote/animacao/gominho-laranja.mp4`. O WhatsApp não aceita .gif pela API: figurinha .webp toca sozinha em loop; vídeo .mp4 permite legenda.

## Custo (tabela pública da Meta, conferir antes)
- Mensagem que a pessoa manda: grátis. Por isso o login ao contrário (opcional) custa zero.
- Resposta dentro de 24 h: grátis ou no preço de utilidade, ~US$ 0,0068 (~R$ 0,04); fontes divergem desde out/2026 e algumas citam 1.000 grátis por mês.
- Código enviado pela Orange (login principal): ~US$ 0,0068 por código entregue.
- Novidade fora da conversa (template de marketing): ~US$ 0,0625 (~R$ 0,35) cada. É o único gasto relevante, por isso vai pouco e só para quem aceitou.
- IA das pendências: centavos por mês no Haiku; desligada sem chave.

## O que só o Enzo faz (no painel da Meta)
- Tudo do login (número, token, cartão): ver `../login-whatsapp/docs/LOGIN-WHATSAPP.md`.
- Webhook: URL `https://<api>/api/bot/webhook`, campo `messages`, mesmo `WHATSAPP_WEBHOOK_VERIFY_TOKEN`. Exige a API num endereço público com HTTPS (VPS ou túnel); rodando só local, não recebe mensagens.
- Templates de marketing com botão "Parar promoções" da própria Meta.
- Figurinha/vídeo num link https público ou subidos na Meta (id dura 30 dias).

## Grupo da equipe
A API oficial **não entra em grupo que já existe**. Ela só cria grupos novos (até 8 pessoas, por convite) e exige conta oficial verificada (selo, precisa de CNPJ). Por isso o bot anota pendências **no privado**: cada pessoa da equipe escreve para o número da Orange. Bibliotecas não oficiais (que entram em grupo usando um WhatsApp comum) são grátis, mas a Meta pode bloquear o número, e o login depende dele. Não use no número da Orange.

## Regras
- Consentimento guardado com data (LGPD), *SAIR* respeitado sempre, novidade sempre lembra como sair.
- Textos em `src/bot/textos.ts`: sem preço/plano como final, sem "100% natural", "sem açúcar" ou "proteico".
- A Meta proíbe chatbot de IA "genérico" no WhatsApp Business desde jan/2026; este bot é de atendimento da própria marca, e a IA só lê mensagens da equipe.
