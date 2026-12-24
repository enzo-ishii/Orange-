# Revisão do bot de WhatsApp (codigo/bot-whatsapp/) — 2026-12-23

Bom: assinatura da Meta (HMAC sobre o corpo cru) conferida, cada mensagem processada uma vez, comandos de equipe só para números de BOT_EQUIPE, novidade só para quem aceitou, 9h–20h de Brasília, intervalo mínimo e rodapé com SAIR. Login reverso desligado por padrão.

## ALTA
1. **Webhook sem assinatura se NODE_ENV for esquecido** (`bot.controller.ts receber`): sem WHATSAPP_APP_SECRET e fora de `production`, aceita qualquer POST. Dá para forjar mensagem "de" qualquer número: com o login reverso ligado, isso é entrar na conta de qualquer pessoa (até do dono); desligado, ainda dá para criar/fechar pendências como se fosse da equipe e mexer no consentimento de qualquer número. Exigir flag explícita (`BOT_WEBHOOK_SEM_ASSINATURA=true`, só local), igual ao OTP_DEV_CONSOLE.
2. **rawBody**: o README pede `NestFactory.create(AppModule, { rawBody: true })`, mas o `application.ts` do back end não tem. Sem isso `req.rawBody` fica vazio e toda mensagem real é recusada (401). Fazer no encaixe.

## MÉDIA
3. **Login reverso (se ligado) permite "sequestro por link"**: quem inicia o login recebe o link wa.me; se mandar esse link para outra pessoa e ela enviar a mensagem, a sessão dela vai para o app de quem iniciou. Antes de ligar: o bot pede confirmação ("Alguém está entrando na sua conta Orange. Foi você? Responda SIM") e nunca vale para STAFF+.
4. **Sessão longa para equipe no login reverso**: `conferir` usa sempre a sessão de 180 dias. Usar a mesma regra do /auth/phone (12 h para STAFF+).
5. **Consentimento fraco**: `voltar` aceita "quero", "aceito" e "sim, quero" soltos. Um cliente que responde "quero" a qualquer coisa entra na lista de marketing. A LGPD pede consentimento inequívoco: aceitar só QUERO (ou "QUERO NOVIDADES") e só quando a última mensagem do bot ofereceu isso.
6. **Desmarcar a caixinha não desfaz o aceite**: em `aoCadastrar`, `aceitaNovidades=false` não muda nada, então um opt-in anterior continua valendo. Gravar `optInMarketing:false` quando vier false.
7. **Mensagem de cliente se perde**: no caso `livre`, a mensagem só vai para o log. Abrir (ou anexar a) um chamado de suporte para a equipe ver no app adm.
8. **Template fora da janela sem SAIR garantido**: o rodapé só vai no texto. O template de marketing na Meta precisa ter o botão/texto de sair; deixar isso escrito no README.

## BAIXA
9. `processar` grava a mensagem como vista antes de responder; se a resposta falhar, nunca tenta de novo.
10. `mandarNovidade` roda até 1000 envios em sequência dentro da requisição HTTP; pode estourar o tempo. Mandar em segundo plano e devolver só o "iniciado".

## Conferência (03:14)
Os 8 pontos foram corrigidos e conferidos no código encaixado em codigo/backend (flag explícita no webhook, rawBody no application.ts, login reverso em 2 passos com SIM e bloqueado para a equipe). O que sobra: o SIM ainda pode ser obtido por engenharia social, então a mensagem do bot precisa dizer claramente "alguém está entrando na sua conta". As baixas 9 e 10 continuam abertas.
