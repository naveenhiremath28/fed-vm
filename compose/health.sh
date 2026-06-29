#!/usr/bin/env bash
# Grouped, color-coded health view of the federation, split by stack. Reads
# containers by their docker-compose project label, so it works no matter
# where you run it from.
#
#   ./health.sh             # full status
#   NO_COLOR=1 ./health.sh  # plain text (also auto-off when piped)
#
# Exit status (CI / analysis friendly):
#   0  every container healthy/running; one-shots that Exited(0) count as OK
#   1  at least one container is unhealthy, restarting, or exited non-zero
#   2  docker not available
set -uo pipefail

# ── colors (auto-off when not a TTY or NO_COLOR is set) ─────────────────
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'; C_DIM=$'\033[2m'; C_BOLD=$'\033[1m'
  C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_CYAN=$'\033[36m'
else
  C_RESET=; C_DIM=; C_BOLD=; C_GREEN=; C_YELLOW=; C_RED=; C_CYAN=
fi

RULE="──────────────────────────────────────────────────────────────────────────"
DRULE="══════════════════════════════════════════════════════════════════════════"

# running totals across all stacks
T_OK=0 T_ONESHOT=0 T_ISSUE=0 T_TOTAL=0

# unique published host ports from a docker Ports string -> "3100,3101"
host_ports() {
  printf '%s' "$1" | grep -oE ':[0-9]+->' | grep -oE '[0-9]+' | sort -un | paste -sd, - 2>/dev/null
}

# one-shot jobs are expected to Exit(0) and stay stopped
is_oneshot() {
  case "$1" in
    bootstrap-*|*-init|*-init-*) return 0 ;;
    *) return 1 ;;
  esac
}

show() { # title  project  subtitle
  local title="$1" proj="$2" subtitle="$3"
  local out
  out="$(docker ps -a --filter "label=com.docker.compose.project=$proj" \
         --format '{{.Names}}\t{{.State}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null | sort)"

  echo ""
  printf '%s%s▌ %s%s\n' "$C_BOLD" "$C_CYAN" "$title" "$C_RESET"
  [ -n "$subtitle" ] && printf '%s    %s%s\n' "$C_DIM" "$subtitle" "$C_RESET"
  printf '  %s\n' "$RULE"

  if [ -z "$out" ]; then
    printf '  %s(no containers — stack not up)%s\n' "$C_YELLOW" "$C_RESET"
    return
  fi

  local ok=0 oneshot=0 issue=0 total=0
  local name state status ports sym color label code hp padlabel
  while IFS=$'\t' read -r name state status ports; do
    [ -z "$name" ] && continue
    total=$((total + 1))
    case "$state" in
      running)
        case "$status" in
          *unhealthy*)         sym='✗'; color=$C_RED;    label='unhealthy'; issue=$((issue + 1)) ;;
          *health:\ starting*) sym='…'; color=$C_YELLOW; label='starting';  ok=$((ok + 1)) ;;
          *healthy*)           sym='✓'; color=$C_GREEN;  label='healthy';   ok=$((ok + 1)) ;;
          *)                   sym='✓'; color=$C_GREEN;  label='running';   ok=$((ok + 1)) ;;
        esac ;;
      restarting) sym='✗'; color=$C_RED;    label='restarting'; issue=$((issue + 1)) ;;
      paused)     sym='⏸'; color=$C_YELLOW; label='paused';     issue=$((issue + 1)) ;;
      created)    sym='…'; color=$C_YELLOW; label='created';    ok=$((ok + 1)) ;;
      exited)
        code="$(printf '%s' "$status" | grep -oE 'Exited \([0-9]+\)' | grep -oE '[0-9]+' | head -1)"
        code="${code:-?}"
        if [ "$code" = "0" ]; then
          if is_oneshot "$name"; then
            sym='⏹'; color=$C_DIM;    label='done (one-shot)'; oneshot=$((oneshot + 1))
          else
            sym='⚠'; color=$C_YELLOW; label='stopped (exit 0)'; issue=$((issue + 1))
          fi
        else
          sym='✗'; color=$C_RED; label="exited ($code)"; issue=$((issue + 1))
        fi ;;
      *) sym='?'; color=$C_YELLOW; label="$state"; issue=$((issue + 1)) ;;
    esac

    hp="$(host_ports "$ports")"
    printf -v padlabel '%-16s' "$label"
    printf '  %s%s%s %-22s %s%s%s %s%s%s\n' \
      "$color" "$sym" "$C_RESET" "$name" \
      "$color" "$padlabel" "$C_RESET" \
      "$C_DIM" "$hp" "$C_RESET"
  done <<< "$out"

  # per-stack footer
  printf '  %s─ %d/%d up' "$C_DIM" "$ok" "$total"
  [ "$oneshot" -gt 0 ] && printf ' · %d one-shot done' "$oneshot"
  if [ "$issue" -gt 0 ]; then
    printf ' · %s%d issue(s)%s%s\n' "$C_RED" "$issue" "$C_RESET" "$C_RESET"
  else
    printf ' · %sok%s%s\n' "$C_GREEN" "$C_RESET" "$C_RESET"
  fi

  T_OK=$((T_OK + ok)); T_ONESHOT=$((T_ONESHOT + oneshot))
  T_ISSUE=$((T_ISSUE + issue)); T_TOTAL=$((T_TOTAL + total))
}

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker not found on PATH." >&2
  exit 2
fi

printf '\n%s%s%s\n' "$C_BOLD" "$DRULE" "$C_RESET"
printf '%s  FEDERATION STATUS%s\n' "$C_BOLD" "$C_RESET"
printf '%s%s%s\n' "$C_BOLD" "$DRULE" "$C_RESET"

# instance-2 host ports = instance-1 + 1 across the board. otp-service is now
# shared at the registry level (ADR-007), no longer per-instance.
show "REGISTRY  (shared)"   "units-fed-registry"   "registry :3100 (admin :3101) · otp-service :4000 (shared)"
show "INSTANCE-1 (a.local)" "units-fed-instance-1" "units-api :3000 · pg :5432 · kafka :9092 · restate :8082/:9070 · vault :8200 · keycloak :8090 · minio :9000/:9010 · token-engine :8060 · workflows :9080"
show "INSTANCE-2 (b.local)" "units-fed-instance-2" "units-api :3001 · pg :5433 · kafka :9093 · restate :8083/:9071 · vault :8201 · keycloak :8091 · minio :9001/:9011 · token-engine :8061 · workflows :9081"

# ── legend + federation rollup ──────────────────────────────────────────
echo ""
printf '  %s\n' "$RULE"
printf '  %sLegend%s  %s✓%s healthy/running  %s…%s starting  %s⏹%s one-shot done  %s⚠%s stopped  %s✗%s problem\n' \
  "$C_BOLD" "$C_RESET" "$C_GREEN" "$C_RESET" "$C_YELLOW" "$C_RESET" "$C_DIM" "$C_RESET" "$C_YELLOW" "$C_RESET" "$C_RED" "$C_RESET"
printf '  %sNote%s    one-shots (bootstrap-* / *-init-*) that Exited(0) are NORMAL\n' "$C_BOLD" "$C_RESET"
printf '  %sLogs%s    docker logs <container>    e.g. docker logs units-api-1\n' "$C_BOLD" "$C_RESET"

echo ""
printf '%s%s%s\n' "$C_BOLD" "$DRULE" "$C_RESET"
if [ "$T_ISSUE" -eq 0 ]; then
  printf '%s  FEDERATION:  %d running · %d one-shot done · %s0 issues%s%s        %sALL HEALTHY%s\n' \
    "$C_BOLD" "$T_OK" "$T_ONESHOT" "$C_GREEN" "$C_RESET" "$C_BOLD" "$C_GREEN" "$C_RESET"
else
  printf '%s  FEDERATION:  %d running · %d one-shot done · %s%d issue(s)%s%s     %sNEEDS ATTENTION%s\n' \
    "$C_BOLD" "$T_OK" "$T_ONESHOT" "$C_RED" "$T_ISSUE" "$C_RESET" "$C_BOLD" "$C_RED" "$C_RESET"
fi
printf '%s%s%s\n\n' "$C_BOLD" "$DRULE" "$C_RESET"

[ "$T_ISSUE" -eq 0 ]
