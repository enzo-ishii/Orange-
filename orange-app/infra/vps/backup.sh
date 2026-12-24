#!/usr/bin/env bash
# Backup diário do banco + config + uploads. Guarda 14 dias local.
# Cópia fora da VPS (recomendado): instale rclone, configure um remoto (ex.: Google Drive) e
# defina RCLONE_DESTINO em /etc/orange-backup.env, ex.: RCLONE_DESTINO=gdrive:orange-backups
set -euo pipefail
[ -f /etc/orange-backup.env ] && . /etc/orange-backup.env
. /root/.orange-db
DIR=/srv/orange/backups; TS="$(date +%Y%m%d-%H%M)"; DIAS="${DIAS:-14}"
umask 077
mysqldump --single-transaction --routines --triggers --default-character-set=utf8mb4 "$DB_NOME" | gzip -9 > "$DIR/db-$TS.sql.gz"
tar -czf "$DIR/arquivos-$TS.tar.gz" -C /srv/orange/api/shared .env uploads 2>/dev/null || true
gzip -t "$DIR/db-$TS.sql.gz"
find "$DIR" -type f -mtime +"$DIAS" -delete
# Fora da VPS só vai criptografado (o backup tem .env e dados de clientes, LGPD).
if [ -n "${RCLONE_DESTINO:-}" ] && command -v rclone >/dev/null; then
  if rclone config show "${RCLONE_DESTINO%%:*}" | grep -q '^type = crypt'; then
    rclone copy "$DIR" "$RCLONE_DESTINO" --max-age 25h
  else
    echo "ERRO: $RCLONE_DESTINO não é um remoto 'crypt' do rclone; cópia externa NÃO enviada" >&2; exit 1
  fi
fi
echo "$(date -Is) backup ok: db-$TS.sql.gz"
