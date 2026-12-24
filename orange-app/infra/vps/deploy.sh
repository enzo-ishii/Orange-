#!/usr/bin/env bash
# Publica a API (ou o site) na VPS com release versionado e rollback em 1 comando.
# Uso, do seu computador:
#   VPS=deploy@IP bash infra/vps/deploy.sh api  ../backend     (pasta codigo/backend/)
#   VPS=deploy@IP bash infra/vps/deploy.sh site caminho/do/out
#   VPS=deploy@IP bash infra/vps/deploy.sh rollback
set -euo pipefail
: "${VPS:?defina VPS=deploy@IP}"
ALVO="${1:?api | site | rollback}"; ORIGEM="${2:-}"
TS="$(date +%Y%m%d-%H%M%S)"; MANTER=5

# Rota que testa API + banco (GET /api/health faz SELECT 1).
HEALTH_PATH="${HEALTH_PATH:-/api/health}"
saude() { ssh "$VPS" "for i in \$(seq 1 30); do curl -fsS http://127.0.0.1:4000$HEALTH_PATH >/dev/null && exit 0; sleep 2; done; exit 1"; }

case "$ALVO" in
api)
  [ -f "$ORIGEM/package.json" ] || { echo "Não achei $ORIGEM/package.json"; exit 1; }
  R=/srv/orange/api/releases/$TS
  rsync -az --delete --exclude '.git' --exclude 'node_modules' --exclude 'dist' --exclude '.env*' \
    "$ORIGEM/" "$VPS:$R/"
  ssh "$VPS" bash -s <<SSH
set -e
cd $R
ln -sfn /srv/orange/api/shared/.env .env
ln -sfn /srv/orange/api/shared/uploads uploads
npm ci --no-audit --no-fund && npm run build && npm prune --omit=dev
ln -sfn $R /srv/orange/api/current.new && mv -T /srv/orange/api/current.new /srv/orange/api/current
sudo /bin/systemctl restart orange-api
SSH
  if saude; then
    ssh "$VPS" "cd /srv/orange/api/releases && ls -1t | tail -n +$((MANTER+1)) | xargs -r rm -rf"
    echo "OK: API no ar ($TS)"
  else
    echo "Health falhou: voltando versão"; VPS="$VPS" bash "$0" rollback; exit 1
  fi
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
sudo /bin/systemctl restart orange-api
echo "Voltou para $ANT (atenção: migrations do Prisma não são desfeitas)"
SSH
  ;;
*) echo "Use: api | site | rollback"; exit 1;;
esac
