# Shared docker network — `federation-net`

The three stacks (`registry`, `instance-1`, `instance-2`) communicate via a
shared external docker network. Each compose file declares the network with
`external: true` and the CLI auto-creates it on stack-up if it doesn't yet
exist (`src/stack/compose.js :: dockerNetworkEnsure`).

To create it manually:

```bash
docker network create federation-net
```

To inspect:

```bash
docker network inspect federation-net
```

To delete (after all stacks are down):

```bash
docker network rm federation-net
```

## Why container names matter

Each stack uses explicit `container_name:` entries. Cross-stack DNS resolves
against those names, so the env vars below resolve consistently regardless of
which docker compose project a service lives in:

| Env var on instance-N            | Resolves to (container) |
|----------------------------------|-------------------------|
| `REGISTRY_BASE_URL=http://registry:3000` | `registry` (registry stack) |
| `VAULT_ADDR=http://vault:8200`          | `vault` (registry stack)    |
| `MINIO_URL=http://minio:9000`           | `minio` (registry stack)    |
| `AUTH_URL=http://keycloak:8080`         | `keycloak` (registry stack) |

Inside an instance stack, services still reach their own peers by short
container name (`postgres-1`, `kafka-1`, `restate-1`, `units-api-1`,
`workflows-1`, `token-engine-1`).
