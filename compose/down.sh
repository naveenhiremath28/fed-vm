#!/usr/bin/env bash
# Tear down the whole federation (reverse order). Pass -v to also drop volumes.
#   ./down.sh        # stop + remove containers, keep data
#   ./down.sh -v     # also wipe postgres/kafka/etc volumes (fresh start)
set -euo pipefail
cd "$(dirname "$0")"

# Load + EXPORT .env (REGISTRAR_PUBKEY, image tags) so compose can interpolate
# them regardless of which dir it treats as the project root. Compose treats
# instance-2/ as the project dir (first -f file's parent) and looks for .env
# there, not here — so `down` fails on missing vars without this. Mirrors up.sh.
if [ ! -f .env ]; then echo "ERROR: .env not found in $(pwd)"; exit 1; fi
set -a; . ./.env; set +a

VOL="${1:-}"   # pass -v to remove volumes

docker compose -f instance-2/docker-compose.yml -f instance-2.images.override.yml -p units-fed-instance-2 down $VOL
docker compose -f instance-1/docker-compose.yml -f instance-1.images.override.yml -p units-fed-instance-1 down $VOL
docker compose -f registry/docker-compose.yml   -f registry.images.override.yml   -p units-fed-registry   down $VOL

echo "==> down."
