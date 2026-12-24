# VPS da Orange: servidor, deploy, banco e backup

Kit para rodar o back end único (NestJS + Prisma + MariaDB, o mesmo para iOS e Android) numa
VPS Ubuntu 24.04. Hoje o Enzo só usa a base local (`infra/local/`); este kit fica pronto para quando
houver VPS. O site Next.js pode continuar na Hostinger ou vir junto (opcional).

| Arquivo | Para quê |
|---|---|
| `setup.sh` | Prepara a VPS do zero (1 vez): Node 22, Nginx, MariaDB, firewall, fail2ban, atualizações automáticas, usuário `deploy`, backup diário |
| `orange-api.service` | Mantém a API rodando (systemd), reinicia se cair |
| `nginx/api.conf` | HTTPS na frente da API (porta 4000 fica fechada); freio contra força bruta em login e código do WhatsApp |
| `nginx/site.conf` | Site estático (`out/` do Next.js), opcional |
| `deploy.sh` | Publica com versão datada; se `/api/health` falhar, volta sozinho; `rollback` volta na hora |
| `backup.sh` | Dump do banco + `.env` + uploads, 14 dias, cópia opcional para fora (rclone) |

## Estrutura no servidor
```
/srv/orange/api/releases/AAAAMMDD-HHMMSS/   cada deploy (guarda os 5 últimos)
/srv/orange/api/current -> releases/...      o que está no ar
/srv/orange/api/shared/.env                  segredos (nunca vai pro Git), chmod 600, dono deploy
/srv/orange/api/shared/uploads               não muda entre deploys
/srv/orange/backups/                          backups diários
```

## Passo a passo (≈1 h)
1. **Contratar** VPS Ubuntu 24.04, 2 vCPU / 4 GB (ex.: Hostinger KVM 2). Colocar sua chave SSH no painel.
2. **Preparar**: `scp -r infra/vps root@IP:/root/` e depois
   `ssh root@IP "DOMINIO_API=api-app.bebaorange.com EMAIL_SSL=seu@email bash /root/vps/setup.sh"`
3. **Segredos**: criar `/srv/orange/api/shared/.env` a partir de `backend/.env.example`, com
   `DATABASE_URL=mysql://USER:SENHA@localhost:3306/NOME` (dados em `/root/.orange-db`).
   Usar **chaves novas** (SMTP, Mercado Pago, WhatsApp) (não reaproveitar as da Hostinger).
4. **Dados antigos** (se for migrar do PHP): exportar `<prefixo>_orangeofc` no phpMyAdmin da Hostinger e
   importar só depois de alinhar com o esquema Prisma (o mapeamento é da conversa do back end).
5. **Primeiro deploy**: `VPS=deploy@IP bash infra/vps/deploy.sh api backend   # rodar de dentro de codigo/` (as migrations rodam no start).
6. **Testar antes do DNS**: `curl --resolve api-app.bebaorange.com:80:IP http://api-app.bebaorange.com/api/health`
7. **Virar o DNS**: no hPanel, apontar `api-app` (registro A) para o IP, com TTL 300 um dia antes.
8. **HTTPS**: `certbot --nginx -d api-app.bebaorange.com -m seu@email --agree-tos -n --redirect` (renova sozinho).
9. **Backup fora da VPS (criptografado)**: `apt install rclone`, `rclone config` criando um remoto `gdrive`
   (Google Drive) e por cima um remoto `orangecrypt` do tipo **crypt** apontando para `gdrive:orange-backups`
   (guarde a senha do crypt fora da VPS). Em `/etc/orange-backup.env`: `RCLONE_DESTINO=orangecrypt:`.
   O script recusa enviar para remoto sem criptografia. Testar: `orange-backup && ls /srv/orange/backups`.
10. **Manter** a API antiga na Hostinger por 1–2 semanas (sem apagar) até confirmar que tudo roda.

## Dia a dia
- Publicar: `VPS=deploy@IP bash infra/vps/deploy.sh api backend   # rodar de dentro de codigo/`
- Voltar versão: `VPS=deploy@IP bash infra/vps/deploy.sh rollback`. **Migrations não voltam**, então toda migration
  tem que ser só aditiva (criar tabela/coluna, nunca apagar ou renomear no mesmo deploy), para a versão anterior seguir funcionando.
- Ver logs: `ssh deploy@IP journalctl -u orange-api -f`
- Restaurar backup: `gunzip -c db-XXXX.sql.gz | mysql orange` (como root)

## Pontos a confirmar
- Se a API usa `trust proxy` (para ver o IP real atrás do Nginx).
- E-mail: usar SMTP da Hostinger/Google, não enviar direto da VPS (cai em spam).
