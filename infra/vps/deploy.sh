#!/usr/bin/env bash
# Publica a API (ou o site) na VPS com release versionado e rollback em 1 comando.
# Uso, do seu computador:
#   VPS=deploy@IP bash infra/vps/deploy.sh api  caminho/da/api      (pasta que contém public_html/)
#   VPS=deploy@IP bash infra/vps/deploy.sh site caminho/do/out
#   VPS=deploy@IP bash infra/vps/deploy.sh rollback
set -euo pipefail
: "${VPS:?defina VPS=deploy@IP}"
ALVO="${1:?api | site | rollback}"; ORIGEM="${2:-}"
TS="$(date +%Y%m%d-%H%M%S)"; MANTER=5

case "$ALVO" in
api)
  [ -d "$ORIGEM/public_html" ] || { echo "Não achei $ORIGEM/public_html"; exit 1; }
  R=/srv/orange/api/releases/$TS
  rsync -az --delete --exclude '.git' --exclude 'logs/' --exclude '*.bak*' --exclude 'orange-config.php' \
    "$ORIGEM/" "$VPS:$R/"
  ssh "$VPS" bash -s <<SSH
set -e
ln -sfn /srv/orange/api/shared/orange-config.php $R/orange-config.php
ln -sfn /srv/orange/api/shared/logs    $R/public_html/logs
ln -sfn /srv/orange/api/shared/uploads $R/public_html/uploads
chgrp -R www-data $R && chmod -R g+rX $R
ln -sfn $R /srv/orange/api/current.new && mv -T /srv/orange/api/current.new /srv/orange/api/current
sudo /bin/systemctl reload php8.3-fpm
cd /srv/orange/api/releases && ls -1t | tail -n +$((MANTER+1)) | xargs -r rm -rf
SSH
  HOST="$(ssh "$VPS" "grep -m1 -oP 'server_name \K[^; ]+' /etc/nginx/sites-enabled/orange-api")"
  if curl -fsS "https://$HOST/api/health" >/dev/null; then echo "OK: $HOST no ar ($TS)"
  else echo "Health falhou: voltando versão"; VPS="$VPS" bash "$0" rollback; exit 1; fi
  ;;
site)
  [ -f "$ORIGEM/index.html" ] || { echo "Rode 'next build' (output: export) e passe a pasta out/"; exit 1; }
  R=/srv/orange/site/releases/$TS
  ssh "$VPS" "mkdir -p /srv/orange/site/releases"
  rsync -az --delete "$ORIGEM/" "$VPS:$R/"
  ssh "$VPS" "ln -sfn $R /srv/orange/site/current.new && mv -T /srv/orange/site/current.new /srv/orange/site/current && cd /srv/orange/site/releases && ls -1t | tail -n +$((MANTER+1)) | xargs -r rm -rf"
  echo "OK: site publicado ($TS)"
  ;;
rollback)
  ssh "$VPS" bash -s <<'SSH'
set -e
cd /srv/orange/api/releases
ATUAL="$(basename "$(readlink -f /srv/orange/api/current)")"
ANT="$(ls -1t | grep -v "^$ATUAL$" | head -1)"
[ -n "$ANT" ] || { echo "Sem versão anterior"; exit 1; }
ln -sfn /srv/orange/api/releases/$ANT /srv/orange/api/current.new && mv -T /srv/orange/api/current.new /srv/orange/api/current
sudo /bin/systemctl reload php8.3-fpm
echo "Voltou para $ANT"
SSH
  ;;
*) echo "Use: api | site | rollback"; exit 1;;
esac
