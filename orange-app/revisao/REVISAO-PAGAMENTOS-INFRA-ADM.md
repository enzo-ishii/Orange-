# Revisão: pagamentos, infra e modo adm — 2026-12-23

## Pagamentos (backend/src/payments/)
Bom: preço sempre do banco, webhook confere x-signature (HMAC, tolerância de tempo, compara em tempo constante) e busca o estado real no MP, evento não processa 2x.
- **ALTA — aprovação grátis se NODE_ENV for esquecido**: sem MP_ACCESS_TOKEN e sem `production`, `checkout` aprova na hora e dá número Founders. Mesmo problema do OTP: exigir `PAYMENTS_LOCAL=true` explícito para o modo local.
- **ALTA — assinatura PENDING trava o cliente**: em `create`, a assinatura é gravada como PENDING antes de chamar o MP; se o MP recusar o cartão (422/502), ela fica PENDING e conta como "aberta", e o cliente passa a receber "Você já tem uma assinatura" para sempre. Apagar ou cancelar a linha quando o gateway falhar (try/catch em volta).
- **MÉDIA — duas assinaturas em corrida**: dois POST /subscription juntos passam do `openSubscription` e criam duas cobranças. Travar a linha do usuário (FOR UPDATE, como no toque) ou índice único parcial (userId com status aberto).
- **MÉDIA — valor não conferido**: `syncPayment` aprova sem comparar `transaction_amount`/`currency_id` com `amountCents` do pagamento local. Conferir e marcar divergência em vez de aprovar.
- **MÉDIA — estorno não tira benefício**: REFUNDED/charged_back só muda o status; número Founders e (futuro) cashback continuam. Decidir a regra e aplicar em `applyPayment`.
- BAIXA: assinatura cancelada no app só é gravada depois do MP responder; se o MP cair, o cliente não consegue cancelar (dar caminho de cancelamento local + reconciliação).

## Infra (codigo/infra/)
Bom: só Nginx exposto, SSH sem senha, ufw, fail2ban, atualizações automáticas, release versionado com rollback, backup diário testado com gzip -t.
- **ALTA — deploy sempre volta atrás**: `deploy.sh` espera `GET /api/health`, mas o back end não tem essa rota. Todo deploy falha no health e faz rollback. Criar a rota no back end (`@Get('health')` que faz `SELECT 1`) ou trocar o teste.
- **ALTA — freio de login derruba clientes de 4G**: `limit_req 10r/m` por IP em todo `/api/auth*`, inclusive `GET /api/auth/me` que o app chama ao abrir. Operadoras no Brasil usam CGNAT (muita gente no mesmo IP). Limitar só os POST de login/código/senha e afrouxar (o back end já tem limite por número). Tirar `mobile/auth`, que não existe mais.
- MÉDIA: backup copia `.env` (segredos) para o Google Drive sem criptografia. Usar remoto `rclone crypt`.
- MÉDIA: rollback não desfaz migration; versão antiga pode quebrar com banco novo. Escrever migrations só aditivas (já é o caso hoje) e dizer isso no README.
- BAIXA: compose local não define `OTP_DEV_CONSOLE=true` (depois da correção do OTP o login local para de mostrar o código); `apt-get install openssl` a cada subida deixa o start lento (imagem própria ou `node:22-bookworm`).

## Modo adm iOS (ios/OrangeApp/Features/Admin/)
Bom: token no Keychain (AfterFirstUnlockThisDeviceOnly), papel só esconde telas e o servidor confere tudo, staff não vê faturamento nos dois lados.
- **MÉDIA — telas chamando rotas que não existem**: o app chama `/admin/orders`, `/admin/inventory`, `/admin/coupons` e edição de cliente; o back end ainda não tem (fase 2). Conferir que essas telas mostram "em breve" em 404 em vez de erro, ou escondê-las até a fase 2.
- Eficiência: cada aba recarrega com `.task` ao aparecer; ok para o volume atual.
