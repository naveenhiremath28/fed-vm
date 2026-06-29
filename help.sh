#!/usr/bin/env bash
# Prints what's in this folder and how to use it on the VM.
cat <<'TXT'

  ╔══════════════════════════════════════════════════════════════════════╗
  ║                 FEDERATION — VM DEPLOY (compose + images)              ║
  ╚══════════════════════════════════════════════════════════════════════╝

  WHAT'S HERE
  ───────────
  compose/                     the three docker-compose stacks + overrides
    ├── registry/              shared: registry + its postgres (+ app profile)
    ├── instance-1/            sovereign units instance  a.local
    ├── instance-2/            sovereign units instance  b.local
    ├── *.images.override.yml  pull images instead of building (needs Compose v2.20+)
    ├── bootstrap-instance.sh  one-shot DB DDL+migrations+seed (mounted into a postgres)
    ├── .env                   image tags + REGISTRAR_PUBKEY  (EDIT tags here)
    ├── up.sh                  bring everything up (serial pull -> start, in order)
    └── down.sh                tear everything down  (pass -v to wipe volumes)
  fixtures/                    all DB/migration/seed/realm files + dev keys the
                               compose mounts (built by build-fixtures.sh)
  build-fixtures.sh            (re)generate fixtures/ from a full finternet checkout
  health.sh                    grouped status view of all 3 stacks
  help.sh                      this message

  ONE-TIME ON THE VM
  ──────────────────
  1. Install Docker Engine + Compose v2 (>=2.20):
       sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
       (needs Docker's official apt repo — see README.md)
  2. Log in to GHCR:
       echo "$GHCR_PAT" | docker login ghcr.io -u <user> --password-stdin

  RUN
  ───
       cd compose && ./up.sh         # pulls serially, starts registry -> 1 -> 2
       ../health.sh                  # see grouped status
       ./down.sh                     # stop (keep data)   |   ./down.sh -v  (wipe)

  ENDPOINTS   (instance-2 host ports = instance-1 + 1)
  ─────────
       registry      http://localhost:3100/health   (admin :3101)
       otp-service   :4000 (registry, shared)
       units-api     :3000 (i1)   :3001 (i2)
       postgres      :5432 (i1)   :5433 (i2)   :5434 (registry)
       kafka         :9092 (i1)   :9093 (i2)
       restate       :8082/:9070 (i1)   :8083/:9071 (i2)
       vault         :8200 (i1)   :8201 (i2)
       keycloak      :8090 (i1)   :8091 (i2)
       minio api/ui  :9000/:9010 (i1)   :9001/:9011 (i2)
       token-engine  :8060 (i1)   :8061 (i2)   (health)
       workflows     :9080 (i1)   :9081 (i2)

TXT
