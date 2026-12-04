#!/usr/bin/env bash
# Playwatch — déménagement vers app.playwatch.app : redéploie le relais « jeux » (nouvelle adresse autorisée)
# et le calendrier abonnable (liens vers la nouvelle adresse).
# À lancer dans Cloud Shell (projet bobine-4d524) :
#   rm -rf ~/bobine-mig && git clone --depth 1 https://github.com/gaelbodevin-bit/bobine ~/bobine-mig && bash ~/bobine-mig/cloud/deploy-migration.sh
set -euo pipefail
P=bobine-4d524; R=europe-west1
cd "$(dirname "$0")/.."

echo "── 1/3 Relais jeux ──"
RK=$(grep -oP 'RAWG_KEY = "\K[^"]+' js/config.js)
SECRETS=""
gcloud secrets describe IGDB_CLIENT_SECRET --project "$P" >/dev/null 2>&1 && SECRETS="--set-secrets=IGDB_CLIENT_ID=IGDB_CLIENT_ID:latest,IGDB_CLIENT_SECRET=IGDB_CLIENT_SECRET:latest"
(cd cloud/games && gcloud functions deploy games --gen2 --project="$P" --region="$R" \
  --runtime=nodejs22 --source=. --entry-point=games --trigger-http --allow-unauthenticated \
  --memory=512Mi --cpu=1 --concurrency=40 --timeout=30s --max-instances=10 --set-env-vars=RAWG_KEY="$RK" $SECRETS --quiet >/dev/null)
echo "Relais jeux déployé."

echo "── 2/3 Calendrier ──"
TK=$(grep -oP 'TMDB_KEY = "\K[^"]+' js/config.js || true)
[[ -n "$TK" ]] || TK=$(grep -oP 'tmdbKey: *"\K[^"]+' js/config.js || true)
[[ -n "$TK" ]] || { echo "Clé TMDB introuvable dans js/config.js"; exit 1; }
(cd cloud/calendar && gcloud functions deploy calendar --gen2 --project="$P" --region="$R" \
  --runtime=nodejs22 --source=. --entry-point=calendar --trigger-http --allow-unauthenticated \
  --memory=256Mi --timeout=120s --max-instances=3 --set-env-vars=TMDB_KEY="$TK" --quiet >/dev/null)
echo "Calendrier déployé."

echo "── 3/3 Vérification ──"
U="https://$R-$P.cloudfunctions.net/games/games?search=zelda&page_size=1"
code=$(curl -s -o /dev/null -w '%{http_code}' -H "Origin: https://app.playwatch.app" "$U")
acao=$(curl -s -D - -o /dev/null -H "Origin: https://app.playwatch.app" "$U" | grep -i '^access-control-allow-origin' | tr -d '\r' || true)
echo "Jeux depuis app.playwatch.app : HTTP $code · ${acao:-aucun en-tête CORS}"
echo "Terminé ✔"
