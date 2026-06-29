#!/usr/bin/env bash
# Populates ./fixtures/ with everything the compose mounts need, and generates
# the throwaway dev secrets. Run from a full finternet checkout (this folder
# must sit at finternet/federation-vm/, with units-api/ etc. one level up):
#
#   bash federation-vm/build-fixtures.sh
#
# Output: ./fixtures/<repo>/...  +  ./fixtures/units-automation/tests/smoke/{keys,wallets,otp}
# Prints the REGISTRAR_PUBKEY to put in compose/.env (the generated key is fresh).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"     # federation-vm/
ROOT="$(cd "$HERE/.." && pwd)"            # finternet/  (source repos live here)
FIX="$HERE/fixtures"
COMPOSE_DIR="$HERE/compose"
rm -rf "$FIX"; mkdir -p "$FIX"

echo "==> copying real fixtures from repos in $ROOT"
copy() { # src-relative-to-ROOT  dest-relative-to-FIX
  if [ -e "$ROOT/$1" ]; then mkdir -p "$FIX/$(dirname "$2")"; cp -R "$ROOT/$1" "$FIX/$2"; echo "    + $2";
  else echo "    ! MISSING (skipped): $1"; fi
}
copy units-api/specs/db                                      units-api/specs/db
copy units-api/scripts/seed                                  units-api/scripts/seed
copy units-token-runtime/tokenEngine/migrations              units-token-runtime/tokenEngine/migrations
copy units-workflows/packages/workflow-db/prisma/migrations  units-workflows/packages/workflow-db/prisma/migrations
copy units-services/registry/specs/db/migrations             units-services/registry/specs/db/migrations
copy finternet-app/manifests/specs/db                        finternet-app/manifests/specs/db
copy finternet-app/manifests/scripts/seed                    finternet-app/manifests/scripts/seed
copy units-automation/tests/smoke/keycloak-realm.json        units-automation/tests/smoke/keycloak-realm.json

echo "==> generating dev secrets (throwaway — never use in staging/prod)"
FIX="$FIX" COMPOSE_DIR="$COMPOSE_DIR" node <<'NODE'
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const FIX = process.env.FIX, COMPOSE_DIR = process.env.COMPOSE_DIR;
const PKCS8_HDR = Buffer.from('302e020100300506032b657004220420', 'hex');
const pubFromSeed = (seed) => {
  const priv = crypto.createPrivateKey({ key: Buffer.concat([PKCS8_HDR, seed]), format: 'der', type: 'pkcs8' });
  const spki = crypto.createPublicKey(priv).export({ format: 'der', type: 'spki' });
  return spki.subarray(spki.length - 32);
};
const smoke = path.join(FIX, 'units-automation/tests/smoke');
for (const d of ['registry-keys', 'test-wallets', 'smoke-otp-keys']) fs.mkdirSync(path.join(smoke, d), { recursive: true });

const regSeed = crypto.randomBytes(32);
fs.writeFileSync(path.join(smoke, 'registry-keys/registrar.ed25519'), regSeed.toString('base64') + '\n');
for (const name of ['alice', 'bob', 'bobfail'])
  fs.writeFileSync(path.join(smoke, `test-wallets/${name}.ed25519`), crypto.randomBytes(32).toString('base64') + '\n');

const composePath = path.join(COMPOSE_DIR, 'instance-1/docker-compose.yml');
const m = fs.readFileSync(composePath, 'utf8').match(/JWT_PRIVATE_KEY:\s*"([^"]+)"/);
if (!m) { console.error('!! JWT_PRIVATE_KEY not found in', composePath); process.exit(1); }
const pem = m[1].replace(/\\n/g, '\n'); crypto.createPrivateKey(pem);
fs.writeFileSync(path.join(smoke, 'smoke-otp-keys/private.pem'), pem.endsWith('\n') ? pem : pem + '\n');

console.log('    + units-automation/tests/smoke/registry-keys/registrar.ed25519');
console.log('    + units-automation/tests/smoke/test-wallets/{alice,bob,bobfail}.ed25519');
console.log('    + units-automation/tests/smoke/smoke-otp-keys/private.pem');
console.log('\nREGISTRAR_PUBKEY=' + pubFromSeed(regSeed).toString('base64'));
NODE

echo ""
echo "==> fixtures ready in $FIX"
echo "    Put the REGISTRAR_PUBKEY printed above into compose/.env"
