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
tar -czf "$DIR/arquivos-$TS.tar.gz" -C /srv/orange/api/shared orange-config.php uploads 2>/dev/null || true
gzip -t "$DIR/db-$TS.sql.gz"
find "$DIR" -type f -mtime +"$DIAS" -delete
if [ -n "${RCLONE_DESTINO:-}" ] && command -v rclone >/dev/null; then
  rclone copy "$DIR" "$RCLONE_DESTINO" --max-age 25h
fi
echo "$(date -Is) backup ok: db-$TS.sql.gz"
