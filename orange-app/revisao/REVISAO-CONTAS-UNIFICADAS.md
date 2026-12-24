# Revisão da união de contas app + site (backend/src/identities/) — 2026-12-23

Bom: só identidade verificada entra/junta sozinha; e-mail não verificado de outra conta perde senha e sessões antes (fecha o pré-sequestro); telefone só digitado sai da conta do site; equipe nunca é juntada; duas assinaturas ativas bloqueiam a junção; link de 60 s com 32 bytes, uso único atômico e sessão web de 12 h; códigos de e-mail com as mesmas travas do WhatsApp.

## ALTA
1. **Código por e-mail entra na conta da equipe sem MFA** (`IdentitiesService.signIn` via `/auth/email/verify`). Login por senha exige MFA, mas o código no e-mail abre a conta do dono direto. Com o e-mail do dono invadido, a pessoa entra como OWNER. Além disso, como as contas de adm criadas pelo seed têm `emailVerifiedAt` nulo, cair no ramo "não verificado" apaga a senha do adm. Para papel ≥ STAFF: não aceitar signIn por e-mail/telefone sem passar pelo MFA (`finishLogin`), ou bloquear e mandar para o login por senha+MFA. Marcar `emailVerifiedAt` no seed.
2. **Link do app → site passa por cima do MFA da equipe** (`/auth/handoff`): uma sessão de app de STAFF+ (que hoje sai só com o código do WhatsApp) vira cookie no painel web sem MFA. Bloquear o handoff para STAFF+ até existir TOTP para equipe.

## MÉDIA
3. **Adm perde a senha numa junção recusada** (`link`, ramo e-mail não verificado): apaga sessões e senha do `holder` e SÓ DEPOIS chama `merge`, que recusa conta de equipe (409). A mudança já foi gravada. Conferir `role` antes de mexer, e fazer tudo na mesma transação do merge.
4. **Merge move tudo que tem `userId` por SQL dinâmico**: inclui `auth_sessions`, `password_reset_tokens` e `handoff_codes` da conta que some (um link de redefinir senha mandado para o e-mail antigo passa a trocar a senha da conta mantida). Apagar sessões/tokens/desafios da conta que some em vez de mover. E qualquer tabela futura com `userId` único quebra a junção inteira (500): listar as tabelas explicitamente.
5. **Cartão NFC da conta que some para de funcionar sem aviso**: fica o `cardNfcId` da conta mantida. Avisar no app para baixar o cartão de novo na Wallet.
6. **Código de e-mail no log se NODE_ENV for esquecido** (`email-otp.service.ts send`): mesmo caso já corrigido no WhatsApp. Usar `OTP_DEV_CONSOLE=true`.

## BAIXA
7. Migração do PHP depois: o importador não pode marcar `phoneVerifiedAt` para telefones só digitados no site, e deve trazer o "e-mail confirmado" do PHP como `emailVerifiedAt`.
8. `/auth/handoff/redeem` sem proteção de login-CSRF (um site de terceiro pode logar o navegador da vítima na conta do atacante). Exigir header `X-Client: web` + checar `Origin` igual ao FRONTEND_URL. O código na URL: o site deve tirá-lo da barra (`history.replaceState`) logo ao usar.

## Saldo e assinaturas
- Saldo: o ledger é movido e o saldo é a soma, então junta certo. Founders: fica o menor número, o outro é liberado. Ok.
- Assinaturas: bloqueia se as duas tiverem ativa/pausada/pendente; com uma só, ela vai para a conta mantida. Ok. (O `try/catch` que devolve `false` se a tabela não existir esconde erro real de banco: trocar por checar a tabela uma vez.)

## Conferência (03:15)
Os pontos 1 a 6 foram corrigidos e conferidos no código: 403 para a equipe no código por e-mail e no handoff, seed com emailVerifiedAt, papel conferido antes de mexer, lista fixa MOVE_TABLES, sessões e tokens da conta que some apagados, cardReplaced e OTP_DEV_CONSOLE. Continua aberto: a equipe ainda entra pelo código do WhatsApp sem TOTP (sessão de 12 h). Isso fica registrado como pendência de segurança. As baixas 7 e 8 também seguem abertas.
