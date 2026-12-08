#!/usr/bin/env bash
# container-watchdog.sh — node-aware container watchdog for the AI fleet.
#
# Single script, deployed identically to all four nodes. Auto-detects the node
# from its hostname and sets the node-specific compose file (COMPOSE) and the
# required container list.
#
# Node map (hostname -> compose file, required containers):
#   swarm-omen      -> /home/swarm/ai-homelab/docker-compose.yml : ollama hermes-gateway
#   swarm-beelink   -> /home/fleet/beelink-compose.yml            : ollama hermes-sub
#   swarm-K53E      -> /home/fleet/k53-compose.yml                 : ollama hermes-sub
#   swarm-thinkpad  -> /home/fleet/thinkpad-compose.yml            : ollama hermes-sub
#
# SCOPE (2026-12-08): this watchdog watches ONLY the two core containers per
# node — `ollama` and the Hermes container (`hermes-gateway` on Omen,
# `hermes-sub` on the aux nodes). It deliberately does NOT watch loki,
# promtail, or the beszel agent; those have their own lighter-weight guards.
# Keeping the required set minimal prevents a missing/renamed helper container
# from triggering a destructive full-stack teardown (see the 2026-12-08 Omen
# outage: a REQUIRED entry with no matching compose service caused `compose
# down` to nuke the whole stack every 2 minutes).
#
# Ollama-aware (2026-11-30): HWMON (thermal-watch.py) stops the `ollama`
# container on a thermal breach and restarts it after the recovery window.
# During that window Ollama is *intentionally* down — this watchdog must NOT
# treat that as a failure and do a full `docker compose down && up`.
#
# Rule:
#   - If ONLY `ollama` is missing AND HWMON state says "mitigated" -> wait.
#   - If `ollama` is missing but HWMON is NOT mitigated (real crash) -> restart Ollama only.
#   - If the Hermes container is missing -> full clean restart of the compose file.
#
# Designed to run from a host cron job (independent of hermes-gateway).

set -u

# --- Node detection: hostname -> (compose file, required containers) ---
HN="$(hostname 2>/dev/null || echo unknown)"
case "$HN" in
  swarm-omen)
    COMPOSE=/home/swarm/ai-homelab/docker-compose.yml
    REQUIRED="ollama hermes-gateway"
    ;;
  swarm-beelink|swarm-K53E|swarm-thinkpad)
    case "$HN" in
      swarm-beelink) NODE=beelink ;;
      swarm-K53E)    NODE=k53 ;;
      swarm-thinkpad) NODE=thinkpad ;;
    esac
    COMPOSE=/home/fleet/${NODE}-compose.yml
    REQUIRED="ollama hermes-sub"
    ;;
  *)
    # Unknown hostname: fail loudly rather than guessing and tearing down the
    # wrong stack. Operator must add this node to the case map above.
    echo "[$(date '+%F %T')] FATAL: unknown hostname '$HN' — not in node map; refusing to act" >&2
    exit 1
    ;;
esac

if [ ! -f "$COMPOSE" ]; then
  echo "[$(date '+%F %T')] FATAL: compose file '$COMPOSE' not found — refusing to act" >&2
  exit 1
fi

LOG=$HOME/.hermes/logs/container-watchdog.log
mkdir -p "$(dirname "$LOG")"

log() { echo "[$(date "+%F %T")] $*" | tee -a "$LOG"; }

# --- HWMON state: is Ollama intentionally down (thermal mitigation active)? ---
# State file is written by /usr/local/bin/thermal-watch.py (root-owned).
HWMON_STATE=/var/lib/thermal-watch/state.json
hmon_mitigated() {
  # Returns 0 (true) if HWMON is currently in a mitigated/recovery state.
  if [ -r "$HWMON_STATE" ]; then
    if command -v jq >/dev/null 2>&1; then
      local m
      m=$(jq -r '.mitigated // false' "$HWMON_STATE" 2>/dev/null)
      [ "$m" = "true" ]
      return $?
    fi
    grep -qE '"mitigated"[[:space:]]*:[[:space:]]*true' "$HWMON_STATE" 2>/dev/null
    return $?
  fi
  return 1
}

# --- Check each required container ---
missing=""
for c in $REQUIRED; do
  if ! docker ps --format "{{.Names}}" 2>/dev/null | grep -qx "$c"; then
    missing="$missing $c"
  fi
done

if [ -z "$missing" ]; then
  log "OK: all required containers running"
  exit 0
fi

# --- Classify what's missing ---
non_ollama_missing=""
ollama_missing=0
for c in $REQUIRED; do
  case "$missing" in
    *" $c"*)
      if [ "$c" = "ollama" ]; then ollama_missing=1
      else non_ollama_missing="$non_ollama_missing $c"; fi
      ;;
  esac
done

# --- Case A: only Ollama missing AND HWMON is mitigating (expected) ---
if [ -z "$non_ollama_missing" ] && [ "$ollama_missing" -eq 1 ] && hmon_mitigated; then
  log "Ollama down but HWMON is mitigating (thermal breach/recovery) — WAITING, no full restart."
  exit 0
fi

# --- Case B: Ollama missing but HWMON NOT mitigating (real crash) ---
if [ -z "$non_ollama_missing" ] && [ "$ollama_missing" -eq 1 ]; then
  log "Ollama missing and HWMON NOT mitigating — likely a real crash. Restarting Ollama only."
  docker start ollama >>"$LOG" 2>&1
  sleep 3
  if docker ps --format "{{.Names}}" 2>/dev/null | grep -qx "ollama"; then
    log "Ollama restarted OK (no full-stack restart needed)."
    exit 0
  fi
  log "Ollama failed to start — falling through to full clean restart."
fi

# --- Case C: Hermes container missing, or Ollama restart failed -> full clean restart ---
log "MISSING:$missing — executing full clean restart"

# Step 1: bring the stack down (scoped to THIS node's compose file)
docker compose -f "$COMPOSE" down --remove-orphans >>"$LOG" 2>&1

# Step 2: bring it back up (only the required services)
docker compose -f "$COMPOSE" up -d $REQUIRED >>"$LOG" 2>&1
log "restart complete: $(docker ps --format "{{.Names}} {{.Status}}" 2>/dev/null | grep -E "ollama|hermes-gateway|hermes-sub" | tr "\n" "; ")"
