# federation-vm

Self-contained deploy of the Units federation (central registry + two sovereign
instances) for a **VM**, using **pre-built images** — no source build, no CLI.
Everything needed lives in this folder; `stubs/` is not required.

```
federation-vm/
├── compose/                     docker-compose stacks (image-based)
│   ├── registry/                registry + its postgres (+ app profile, off by default)
│   ├── instance-1/              units instance  a.local
│   ├── instance-2/              units instance  b.local
│   ├── registry.images.override.yml
│   ├── instance-1.images.override.yml
│   ├── instance-2.images.override.yml
│   ├── bootstrap-instance.sh    one-shot DB DDL+migrations+seed
│   ├── .env                     image tags + REGISTRAR_PUBKEY  ← edit tags here
│   ├── up.sh / down.sh
│   └── network.md
├── fixtures/                    DB/migration/seed/realm files + dev keys (mounted by compose)
├── build-fixtures.sh            (re)generate fixtures/ from a full finternet checkout
├── health.sh                    grouped status of all 3 stacks
├── help.sh                      quick reference
└── README.md
```

Mount paths in the compose files are rewritten to `../../fixtures/...`, so the
folder is portable — copy it anywhere on the VM and it resolves.

## Prerequisites on the VM

- **Docker Engine + Compose v2 (>= 2.20)** — the override files use the `!reset`
  tag. Debian's `docker.io` is too old; install Docker CE:
  ```bash
  sudo install -m0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/debian/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian bookworm stable" \
    | sudo tee /etc/apt/sources.list.d/docker.list
  sudo apt-get update && sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
  ```
- **GHCR login** (images are private):
  ```bash
  echo "$GHCR_PAT" | docker login ghcr.io -u <user> --password-stdin
  ```

## Copy to the VM

```bash
# from your machine, run in the dir that CONTAINS federation-vm/ (the finternet root):
COPYFILE_DISABLE=1 tar --exclude='.DS_Store' -czf federation-vm.tar.gz federation-vm
gcloud compute scp --zone "<zone>" --project "<project>" federation-vm.tar.gz "<dev>":~/
# on the VM:
tar -xzf ~/federation-vm.tar.gz && cd federation-vm
```

## First-time on a clean VM (full from-scratch run)

### A. On your machine — build the tarball and ship it

Run from the directory that *contains* `federation-vm/` (i.e. the finternet root):

```bash
# (re)build fixtures if you haven't already:
bash federation-vm/build-fixtures.sh      # then put the printed REGISTRAR_PUBKEY in compose/.env

# create the tarball (COPYFILE_DISABLE + exclude avoids macOS xattr warnings on Linux):
COPYFILE_DISABLE=1 tar --exclude='.DS_Store' -czf federation-vm.tar.gz federation-vm

# copy it to the VM:
gcloud compute scp --zone "<zone>" --project "<project>" federation-vm.tar.gz "<dev>":~/
```

### B. On the VM — wipe, run, verify

```bash
# 0. WIPE old state (dedicated dev VM only — removes ALL docker data)
docker rm -f $(docker ps -aq) 2>/dev/null || true
docker system prune -af --volumes
docker network rm federation-net 2>/dev/null || true
rm -rf ~/federation ~/federation-vm
rm -f  ~/fed-vm-all.tar.gz ~/fed-vm-bundle.tar.gz ~/fixtures-partial.tar.gz
df -h /                              # confirm disk freed

# 1. prereqs (once): Docker CE + Compose v2 (see "Prerequisites"), then GHCR login
docker compose version               # must be >= 2.20
echo "$GHCR_PAT" | docker login ghcr.io -u <user> --password-stdin

# 2. extract + bring up
tar -xzf ~/federation-vm.tar.gz && cd ~/federation-vm
cat compose/.env                     # sanity-check image tags + REGISTRAR_PUBKEY
cd compose && ./up.sh                # serial pull -> registry -> instance-1 -> instance-2

# 3. verify infrastructure end-to-end
cd ~/federation-vm && ./health.sh
curl -fsS http://localhost:3100/health    ; echo   # registry
curl -fsS http://localhost:3000/v1/health ; echo   # units-api-1 (a.local)
curl -fsS http://localhost:3001/v1/health ; echo   # units-api-2 (b.local)
docker exec units-api-1 wget -qO- http://registry:3000/health ; echo   # cross-stack reachability
```

Green health on all three stacks + cross-stack reachability = the federation is
fully wired (bootstrap applied DDL+seed, instances registered against the shared
registry). Note: the automated signup/transfer scenario suite needs the harness
CLI (not included here) — this folder verifies infrastructure end-to-end.

## Pre-flight verification (before seeding or transferring)

Most "it deployed but signup/transfer fails" cases come from a subtle mismatch
between **images**, **DDL/fixtures**, and the **registrar key**. Run these checks
**after `up.sh`** and **before** seeding — each maps to a failure we actually hit.

```bash
cd ~/federation/federation-vm/compose

# 1. All services on ONE build train (same date tag). A mixed set = contract skew.
for c in registry units-api-1 units-api-2 workflows-1 workflows-2 token-engine-1 token-engine-2; do
  printf '%-16s ' "$c:"; docker inspect "$c" --format '{{.Config.Image}}'; done
#    Mind tag CASE: e.g. token-engine may be _FED while others are _fed.

# 2. Registrar pubkey: units-api MUST verify with the key the registry SIGNS with.
#    Mismatch → transfer 503 "registry service unavailable" + recipient 404s.
docker exec units-api-1 printenv | grep REGISTRAR_PUBKEY
docker exec units-api-2 printenv | grep REGISTRAR_PUBKEY
grep REGISTRAR_PUBKEY .env
#    All three identical AND must match fixtures/units-automation/tests/smoke/
#    registry-keys/registrar.ed25519 (it drifts on every redeploy — see pitfalls).

# 3. Instance capabilities PUBLISHED (units-api auto-publishes on boot).
#    404 here → signup aborts "home instance has no published capability".
for ns in a.local b.local; do
  echo -n "instances/$ns: "
  curl -s -H "X-Developer-Token: smoke-dev-token" http://localhost:3100/v1/instances/$ns -w " [%{http_code}]\n" | head -c 90; echo
done
#    Expect HTTP 200 + a capability doc for BOTH instances.

# 4. DB schema matches the (consolidated) units-api image:
#    workflows must be txn_id-keyed (federation Prisma migration applied):
docker exec postgres-1 psql -U units -d units -At \
  -c "SELECT 1 FROM information_schema.columns WHERE table_name='workflows' AND column_name='txn_id';"      # → 1
#    primitive_ops must have the split status columns:
docker exec postgres-1 psql -U units -d units -At \
  -c "SELECT count(*) FROM information_schema.columns WHERE table_name='primitive_ops' AND column_name IN ('command_status','signal_status');"   # → 2
```

Only when **all four pass** should you run the harness `Seed everything` → transfer.
If any fails, fix it first (see **Known pitfalls**). After seeding, a quick sanity
check before transfer: `GET /v1/names/alice` and `/v1/names/bob` on the registry
(`-H "X-Developer-Token: smoke-dev-token"`) both resolve to their DIDs.

## Run (subsequent times)

```bash
cd compose
./up.sh           # serial image pull, then registry -> instance-1 -> instance-2
cd .. && ./health.sh
```

Stop:
```bash
cd compose
./down.sh         # keep data
./down.sh -v      # wipe volumes (fresh DBs next time)
```

## Endpoints

Every service in both instance stacks is forwarded to a host port. The rule is
**instance-2 host port = instance-1 host port + 1**.

| Service | URL / port |
|---|---|
| registry | http://localhost:3100/health (admin :3101) |
| otp-service | :4000 (registry-level, shared — ADR-007) |
| units-api-1 (a.local) | http://localhost:3000  (health: `/v1/health`) |
| units-api-2 (b.local) | http://localhost:3001 |
| postgres | :5432 (i1) · :5433 (i2) · :5434 (registry) |
| kafka | :9092 (i1) · :9093 (i2) |
| restate (ingress/admin) | :8082/:9070 (i1) · :8083/:9071 (i2) |
| vault | :8200 (i1) · :8201 (i2) |
| keycloak | :8090 (i1) · :8091 (i2) |
| minio (api/console) | :9000/:9010 (i1) · :9001/:9011 (i2) |
| token-engine (health) | :8060 (i1) · :8061 (i2) |
| workflows | :9080 (i1) · :9081 (i2) |

## Regenerating fixtures

`fixtures/` is prebuilt. To rebuild (e.g. after pulling newer `units-api` DDL, or
to rotate keys), run from a **full finternet checkout** (this folder at
`finternet/federation-vm/`):

```bash
# FIRST: check out the federation branch in every sibling repo, or build-fixtures
# will silently vendor stale DDL/migrations from whatever branch is checked out.
for r in units-api units-workflows units-token-runtime units-services; do
  git -C ../$r checkout federation-primitive-ops-consolidation 2>/dev/null
done   # (use each repo's actual federation branch name)

bash build-fixtures.sh
# then copy the printed REGISTRAR_PUBKEY into compose/.env
```

Two things that bit us — verify both after building:

1. **Branch consistency.** `build-fixtures.sh` copies DDL/migrations/prisma from
   the sibling repos *as currently checked out*. If `units-workflows` is on a
   non-federation branch, the `workflows`→`txn_id` Prisma migration won't be
   vendored (it silently copies an empty migrations dir); if `units-api` is on
   the wrong branch, `primitive_ops` DDL won't match the image. **Build the
   service images and the fixtures from the same branch.** Confirm:
   ```bash
   ls fixtures/units-workflows/packages/workflow-db/prisma/migrations/*/migration.sql
   grep -rl command_status fixtures/units-api/specs/db/
   ```
2. **Registrar key.** Each run mints a **fresh** registrar key, so
   `compose/.env`'s `REGISTRAR_PUBKEY` must match the key in the fixtures from the
   *same* run (the script prints it). A mismatch → transfer 503 + recipient 404s.

## Known pitfalls (hard-won — each cost real debugging time)

| Symptom | Cause | Fix |
|---|---|---|
| signup workflow `ABORTED`; `workflows` table empty or missing `txn_id` column | the federation Prisma migration (`workflow-db/prisma/migrations/*/migration.sql`, the `workflow_id → txn_id` reshape) wasn't vendored into `fixtures/` — `build-fixtures.sh` copies it from whatever branch `units-workflows` is checked out on, and it only exists on the **federation** branch | check out the federation branch in `units-workflows` **before** `build-fixtures.sh`; verify `fixtures/units-workflows/.../migrations/*/migration.sql` exists |
| transfer Lock → `ulip_envelope_txn_id_required` | units-api image predates the dual-key `txnId`/`txn_id` envelope parsing | build units-api from `federation-primitive-ops-consolidation` |
| outbox errors `column "command_status"/"signal_status" does not exist` | `fixtures/units-api/specs/db` vendored from a different branch than the image | re-vendor `specs/db` from the **same** branch the image was built from |
| signup aborts `home instance ... has no published capability`; `POST /v1/registry/capability/publish` → 500/403 `CAPABILITY_SELF_BIND_VIOLATION` | units-api signs `lifecycle_state` in the capability body, but the registry's `docToCanonicalMap` omitted it (cross-repo contract drift) | the registry fix (add `lifecycle_state` to the verifier) must be in the registry image |
| transfer → 503 `registry service unavailable`, or recipient → 404 `recipient_address_not_found` | `REGISTRAR_PUBKEY` ≠ the fixtures registrar key the registry signs with — **drifts on every redeploy** | set `REGISTRAR_PUBKEY` in `.env` to the fixtures key (derive from `registrar.ed25519`); recreate units-api |
| service won't start; `bootstrap-* exit 3` | the bootstrap one-shot re-runs on every `up -d` and errors against an already-seeded DB (non-idempotent SQL); units-api `depends_on` it | recreate a single service with `--no-deps`, or do a clean `down.sh -v && up.sh` (fresh DB → bootstrap succeeds) |
| pulled the "new" image but behavior unchanged | same tag name → docker reused the cached image; or tag CASE mismatch (`_fed` vs `_FED`) | `docker pull <img>` explicitly, then recreate; verify `docker image inspect` `Created` is recent and `.env` tag case matches exactly |

**Golden rule:** build **all** service images **and** vendor **all**
DDL/migration/prisma fixtures from the **same** branch/commit. Almost every failure
above was a skew between an image built from one branch and fixtures from another.

### Running the scenario harness over an SSH tunnel (from your laptop)

The harness (`stubs/federation-test-harness`, not shipped here) talks to Postgres
and the APIs directly. To drive it from your laptop against the VM:

```bash
# one tunnel covers HTTP + all three postgres:
ssh -N <vm> \
  -L 3000:localhost:3000 -L 3001:localhost:3001 \
  -L 3100:localhost:3100 -L 3101:localhost:3101 \
  -L 5432:localhost:5432 -L 5433:localhost:5433 -L 5434:localhost:5434

# in the harness dir (needs a local psql client on PATH):
DB_OVER_TUNNEL=1 \
SMOKE_DIR=<abs>/federation-vm/fixtures/units-automation/tests/smoke \
  node bin/units-test.js
```

Seed / signup / transfer / inspect work over the tunnel. **Stack lifecycle**
scenarios (up/down/status/logs) must run **on the VM** — they call `docker compose`.

## Notes

- `bootstrap-*`, `kafka-init-*`, `vault-init-*` show `Exited (0)` — they're
  one-shots, that's expected. A `bootstrap-* exit 3` on a re-run against a
  populated DB is benign (see pitfalls) but blocks dependents — prefer
  `down.sh -v` for a clean run.
- The `units-workflows` Prisma federation migration (`workflows` → `txn_id`
  reshape) is **required**, not optional — the signup workflow writes to that
  table. It must be vendored into `fixtures/` (see pitfalls).
- `REGISTRAR_PUBKEY` in `compose/.env` must equal the public key of the fixtures
  `registrar.ed25519`. Bake the correct value into the tarball's `.env` so it
  survives prune/redeploy instead of falling back to a stale default.
- The dev keys/wallets here are **throwaway** — never use in staging/prod.
