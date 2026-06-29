#!/usr/bin/env bash
# Bring up the whole federation (registry -> instance-1 -> instance-2).
# Run from anywhere; it cd's to its own dir. Requires Docker Compose v2.20+.
#   ./up.sh
#
# Pulls images SERIALLY first (parallel pulls corrupt layers on small/tight
# disks: "archive/tar: invalid tar header"), then starts containers with the
# images already local.
set -euo pipefail
cd "$(dirname "$0")"

# Require Compose v2 (the `!reset` tag in the override files needs v2.20+).
if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: 'docker compose' (v2) not found."
  echo "Install it:  sudo apt-get install -y docker-compose-plugin"
  echo "      or:    sudo curl -SL https://github.com/docker/compose/releases/latest/download/docker-compose-linux-\$(uname -m) -o /usr/local/lib/docker/cli-plugins/docker-compose && sudo chmod +x /usr/local/lib/docker/cli-plugins/docker-compose"
  exit 1
fi

# Load image tags + REGISTRAR_PUBKEY from .env and EXPORT them, so compose
# interpolates them regardless of which dir it treats as the project root.
if [ ! -f .env ]; then echo "ERROR: .env not found in $(pwd)"; exit 1; fi
set -a; . ./.env; set +a

echo "==> pulling images serially (avoids parallel-unpack corruption)"
for img in \
  postgres:17-alpine \
  apache/kafka:3.7.1 \
  restatedev/restate:1.4 \
  hashicorp/vault:1.17 \
  quay.io/keycloak/keycloak:26.4.1 \
  minio/minio:latest \
  "${OTP_SERVICE_IMAGE:-ghcr.io/finternet-io/units-services/notification-service:latest}" \
  "$REGISTRY_IMAGE" "$UNITS_API_IMAGE" "$TOKEN_ENGINE_IMAGE" "$WORKFLOWS_IMAGE" ; do
  echo "    >>> $img"
  docker pull "$img"
done

docker network create federation-net 2>/dev/null || true

echo "==> registry";   docker compose -f registry/docker-compose.yml   -f registry.images.override.yml   -p units-fed-registry   up -d --wait
echo "==> instance-1"; docker compose -f instance-1/docker-compose.yml -f instance-1.images.override.yml -p units-fed-instance-1 up -d --wait
echo "==> instance-2"; docker compose -f instance-2/docker-compose.yml -f instance-2.images.override.yml -p units-fed-instance-2 up -d --wait

echo ""
echo "==> federation up. all stacks started (registry + instance-1 + instance-2)."
echo "    check containers with: docker ps"
