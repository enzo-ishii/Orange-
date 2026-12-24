#!/usr/bin/env bash
# Prepara uma VPS Ubuntu 24.04 limpa para a Orange (rodar 1 vez, como root).
# Uso: sudo DOMINIO_API=api-app.bebaorange.com EMAIL_SSL=voce@exemplo.com bash setup.sh
set -euo pipefail
: "${DOMINIO_API:?defina DOMINIO_API}"; : "${EMAIL_SSL:?defina EMAIL_SSL}"
DOMINIO_SITE="${DOMINIO_SITE:-}"          # opcional: bebaorange.com
DB_NOME="${DB_NOME:-orange}"; DB_USER="${DB_USER:-orange_api}"
BASE=/srv/orange; AQUI="$(cd "$(dirname "$0")" && pwd)"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y && apt-get upgrade -y
curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
apt-get install -y nginx mariadb-server nodejs openssl \
  certbot python3-certbot-nginx ufw fail2ban unattended-upgrades rsync curl
dpkg-reconfigure -f noninteractive unattended-upgrades

# Usuário de deploy (sem senha; entra só por chave SSH)
id deploy &>/dev/null || adduser --disabled-password --gecos "" deploy
usermod -aG www-data deploy
install -d -m 700 -o deploy -g deploy /home/deploy/.ssh
[ -f /root/.ssh/authorized_keys ] && [ ! -f /home/deploy/.ssh/authorized_keys ] && \
  install -m 600 -o deploy -g deploy /root/.ssh/authorized_keys /home/deploy/.ssh/authorized_keys
echo "deploy ALL=(root) NOPASSWD: /bin/systemctl restart orange-api, /bin/systemctl reload nginx" > /etc/sudoers.d/deploy
chmod 440 /etc/sudoers.d/deploy

# SSH só por chave, sem root
sed -i -E 's/^#?PasswordAuthentication .*/PasswordAuthentication no/; s/^#?PermitRootLogin .*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config
systemctl reload ssh

# Firewall
ufw allow OpenSSH && ufw allow 'Nginx Full' && ufw --force enable
systemctl enable --now fail2ban

# Pastas: releases versionadas + shared (config, logs, uploads) que não muda entre deploys
install -d -o deploy -g deploy -m 2775 $BASE/api/{releases,shared/uploads} $BASE/site $BASE/backups
chmod 750 $BASE/backups

# Serviço da API (NestJS) no systemd: sobe sozinho e reinicia se cair
cp "$AQUI/orange-api.service" /etc/systemd/system/orange-api.service
systemctl daemon-reload && systemctl enable orange-api

# Banco: senha gerada aqui e guardada só no servidor
mysql -e "DELETE FROM mysql.user WHERE User=''; DROP DATABASE IF EXISTS test; FLUSH PRIVILEGES;"
if [ ! -f /root/.orange-db ]; then
  SENHA="$(openssl rand -base64 30 | tr -d '/+=' | cut -c1-32)"
  mysql -e "CREATE DATABASE IF NOT EXISTS \`$DB_NOME\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
            CREATE USER IF NOT EXISTS '$DB_USER'@'localhost' IDENTIFIED BY '$SENHA';
            GRANT ALL PRIVILEGES ON \`$DB_NOME\`.* TO '$DB_USER'@'localhost'; FLUSH PRIVILEGES;"
  printf 'DB_NOME=%s\nDB_USER=%s\nDB_SENHA=%s\n' "$DB_NOME" "$DB_USER" "$SENHA" > /root/.orange-db
  chmod 600 /root/.orange-db
fi
# MariaDB só escuta local (padrão do Ubuntu); confirmar:
grep -q '^bind-address.*127.0.0.1' /etc/mysql/mariadb.conf.d/50-server.cnf || echo "AVISO: confira bind-address do MariaDB"

# Nginx
cp "$AQUI/nginx/orange-proxy.conf" /etc/nginx/snippets/orange-proxy.conf
sed "s/__DOMINIO_API__/$DOMINIO_API/g" "$AQUI/nginx/api.conf" > /etc/nginx/sites-available/orange-api
ln -sf /etc/nginx/sites-available/orange-api /etc/nginx/sites-enabled/orange-api
if [ -n "$DOMINIO_SITE" ]; then
  sed "s/__DOMINIO_SITE__/$DOMINIO_SITE/g" "$AQUI/nginx/site.conf" > /etc/nginx/sites-available/orange-site
  ln -sf /etc/nginx/sites-available/orange-site /etc/nginx/sites-enabled/orange-site
fi
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

# Backup diário às 03:15 (horário do servidor) + scripts
install -m 750 "$AQUI/backup.sh" /usr/local/bin/orange-backup
echo "15 3 * * * root /usr/local/bin/orange-backup >> /var/log/orange-backup.log 2>&1" > /etc/cron.d/orange-backup
timedatectl set-timezone America/Sao_Paulo

echo
echo "Pronto. Próximos passos:"
echo " 1. Aponte o DNS de $DOMINIO_API ${DOMINIO_SITE:+e $DOMINIO_SITE }para o IP desta VPS."
echo " 2. Depois rode: certbot --nginx -d $DOMINIO_API ${DOMINIO_SITE:+-d $DOMINIO_SITE -d www.$DOMINIO_SITE} -m $EMAIL_SSL --agree-tos -n --redirect"
echo " 3. Crie $BASE/api/shared/.env a partir de backend/.env.example (DATABASE_URL com os dados de /root/.orange-db; veja README)."
