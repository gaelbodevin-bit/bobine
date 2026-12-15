#!/usr/bin/env bash
# Playwatch — statistiques d'usage des jeux vidéo : règles Firestore (gstats + taille des bibliothèques)
# puis relais « games » avec ses compteurs.
# À lancer dans Cloud Shell (projet bobine-4d524) :
#   rm -rf ~/bobine-st && git clone --depth 1 https://github.com/gaelbodevin-bit/bobine ~/bobine-st && bash ~/bobine-st/cloud/deploy-stats.sh
set -euo pipefail
P=bobine-4d524; R=europe-west1
cd "$(dirname "$0")/.."
echo "── 1/2 Règles Firestore ──"
FB="firebase"; command -v firebase >/dev/null || FB="npx -y firebase-tools"
$FB deploy --only firestore:rules --project "$P" --non-interactive
echo "── 2/2 Relais jeux (compteurs) ──"
RK=$(grep -oP 'RAWG_KEY = "\K[^"]+' js/config.js)
SECRETS=""
gcloud secrets describe IGDB_CLIENT_SECRET --project "$P" >/dev/null 2>&1 && SECRETS="--set-secrets=IGDB_CLIENT_ID=IGDB_CLIENT_ID:latest,IGDB_CLIENT_SECRET=IGDB_CLIENT_SECRET:latest"
(cd cloud/games && gcloud functions deploy games --gen2 --project="$P" --region="$R" \
  --runtime=nodejs22 --source=. --entry-point=games --trigger-http --allow-unauthenticated \
  --memory=512Mi --cpu=1 --concurrency=40 --timeout=30s --max-instances=10 --set-env-vars=RAWG_KEY="$RK" $SECRETS --quiet >/dev/null)
code=$(curl -s -o /dev/null -w '%{http_code}' -H "Origin: https://app.playwatch.app" "https://$R-$P.cloudfunctions.net/games/games?search=zelda&page_size=1")
echo "Relais jeux : HTTP $code"
echo "Terminé ✔  Les compteurs démarrent maintenant ; ouvre Profil → Comptes pour les voir."
