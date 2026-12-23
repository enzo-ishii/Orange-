# VPS da Orange: servidor, deploy, banco e backup

Kit para tirar a API PHP 8.3 + MariaDB da hospedagem compartilhada (api-app.bebaorange.com)
e rodar numa VPS Ubuntu 24.04. Serve para iOS e Android (é o mesmo back end).
O site Next.js pode continuar na Hostinger ou vir junto (opcional).

| Arquivo | Para quê |
|---|---|
| `setup.sh` | Prepara a VPS do zero (1 vez): Nginx, PHP-FPM, MariaDB, firewall, fail2ban, atualizações automáticas, usuário `deploy`, backup diário |
| `nginx/api.conf` | API: bloqueia `src/`, `logs/`, `.bak`, `.sql`; freio contra força bruta em login e código do WhatsApp |
| `nginx/site.conf` | Site estático (`out/` do Next.js), opcional |
| `php/` | Pool PHP próprio, erros só no log, OPcache |
| `deploy.sh` | Publica com versão datada; se `/api/health` falhar, volta sozinho; `rollback` volta na hora |
| `backup.sh` | Dump do banco + config + uploads, 14 dias, cópia opcional para fora (rclone) |

## Estrutura no servidor
```
/srv/orange/api/releases/AAAAMMDD-HHMMSS/   cada deploy (guarda os 5 últimos)
/srv/orange/api/current -> releases/...      o que está no ar (raiz Nginx = current/public_html)
/srv/orange/api/shared/orange-config.php     segredos (nunca vai pro Git)
/srv/orange/api/shared/{logs,uploads}        não mudam entre deploys
/srv/orange/backups/                          backups diários
```
`deploy.sh api` espera uma pasta com `public_html/` dentro, igual à Hostinger hoje
(`orange-config.php` fica um nível acima de `public_html`, como já é).

## Passo a passo (≈1 h)
1. **Contratar** VPS com Ubuntu 24.04, 2 vCPU / 4–8 GB (ex.: Hostinger KVM 2). Colocar sua chave SSH no painel.
2. **Preparar**: `scp -r infra/vps root@IP:/root/` e depois
   `ssh root@IP "DOMINIO_API=api-app.bebaorange.com EMAIL_SSL=seu@email bash /root/vps/setup.sh"`
3. **Banco**: exportar o banco da API no hPanel (phpMyAdmin → `u734493256_orangeofc` → Exportar) e importar:
   `scp dump.sql deploy@IP:/tmp/` → `ssh root@IP '. /root/.orange-db; mysql $DB_NOME < /tmp/dump.sql && rm /tmp/dump.sql'`
4. **Config**: copiar o `orange-config.php` atual da Hostinger para `/srv/orange/api/shared/`,
   trocando host/usuário/senha do banco pelos de `/root/.orange-db` (host `localhost`). `chmod 640`, grupo `www-data`.
   Aproveitar e **gerar chaves novas** (SMTP, Mercado Pago, WhatsApp) já que as antigas podem ter vazado.
5. **Primeiro deploy**: `VPS=deploy@IP bash infra/vps/deploy.sh api ./caminho-da-api`
6. **Testar antes do DNS**: `curl --resolve api-app.bebaorange.com:80:IP http://api-app.bebaorange.com/api/health`
7. **Virar o DNS**: no hPanel, apontar `api-app` (registro A) para o IP. TTL baixo (300) um dia antes.
8. **HTTPS**: `certbot --nginx -d api-app.bebaorange.com -m seu@email --agree-tos -n --redirect` (renova sozinho).
9. **Backup fora da VPS**: `apt install rclone`, `rclone config` (Google Drive), e em `/etc/orange-backup.env`:
   `RCLONE_DESTINO=gdrive:orange-backups`. Testar: `orange-backup && ls /srv/orange/backups`.
10. **Congelar** a API antiga na Hostinger por 1–2 semanas (sem apagar) até confirmar que tudo roda.

## Dia a dia
- Publicar: `VPS=deploy@IP bash infra/vps/deploy.sh api ./api`
- Voltar versão: `VPS=deploy@IP bash infra/vps/deploy.sh rollback`
- Ver erros: `ssh deploy@IP tail -f /srv/orange/api/shared/logs/php-error.log`
- Restaurar backup: `gunzip -c db-XXXX.sql.gz | mysql orange` (como root)

## Pontos a confirmar
- Caminho que a API usa para achar `orange-config.php` e se ela grava algo fora de `logs/`/`uploads/`
  (o `open_basedir` só libera `/srv/orange/api/` e `/tmp`).
- Rotas exatas de login/WhatsApp (o freio em `nginx/api.conf` cobre `/api/auth*` e `/api/mobile/auth*`).
- E-mail: manter o SMTP da Hostinger/Google, não mandar e-mail direto da VPS (cai em spam).
