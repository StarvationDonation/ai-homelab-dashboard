#!/usr/bin/env bash
# auxiliary-watchdog.sh — lightweight monitor for loki, promtail, and beszel-agent
# Sends Discord alerts to channel #1570700030854168659 when containers are down
# Designed to run from cron every 2 minutes (offset from main container-watchdog)

set -u

# Discord webhook configuration
# Format: https://discord.com/api/webhooks/WEBHOOK_ID/WEBHOOK_TOKEN
# You'll need to create a webhook in the target Discord channel and paste the URL here
DISCORD_WEBHOOK_URL="${DISCORD_WEBHOOK_URL:-}"

# Fallback: if webhook URL is not set, log to file only
if [ -z "$DISCORD_WEBHOOK_URL" ]; then
    ALERT_LOG="$HOME/.hermes/logs/auxiliary-watchdog.log"
    mkdir -p "$(dirname "$ALERT_LOG")"
    log_alert() {
        echo "[$(date '+%F %T')] $*" | tee -a "$ALERT_LOG"
    }
else
    log_alert() {
        echo "[$(date '+%F %T')] $*"
        # Send to Discord
        curl -s -X POST "$DISCORD_WEBHOOK_URL" \
            -H "Content-Type: application/json" \
            -d "{\"content\": \"**$HOSTNAME**: $*\"}" \
            > /dev/null 2>&1 || true
    }
fi

HN="$(hostname 2>/dev/null || echo unknown)"
LOG="$HOME/.hermes/logs/auxiliary-watchdog.log"
mkdir -p "$(dirname "$LOG")"

log() {
    echo "[$(date "+%F %T")] $*" | tee -a "$LOG"
}

# Check for specific containers based on node
case "$HN" in
    swarm-omen)
        REQUIRED="loki promtail beszel-agent-omen"
        ;;
    swarm-beelink|swarm-K53E|swarm-thinkpad)
        case "$HN" in
            swarm-beelink) NODE=beelink ;;
            swarm-K53E)    NODE=k53 ;;
            swarm-thinkpad) NODE=thinkpad ;;
        esac
        REQUIRED="beszel-agent-$NODE"
        ;;
    *)
        log "WARN: unknown hostname '$HN' — skipping auxiliary check"
        exit 0
        ;;
esac

# Check each required container
missing=""
for c in $REQUIRED; do
    if ! docker ps --format "{{.Names}}" 2>/dev/null | grep -qx "$c"; then
        missing="$missing $c"
    fi
done

if [ -z "$missing" ]; then
    log "OK: all auxiliary containers running"
    exit 0
fi

# Send alert
ALERT_MSG="Auxiliary containers missing:$missing"
log_alert "$ALERT_MSG"
log "ALERT: $ALERT_MSG"

# Optional: attempt recovery for beszel-agent specifically
if [[ "$missing" =~ beszel-agent ]]; then
    log "Attempting to restart beszel-agent..."
    # Try to restart via docker compose if available
    if command -v docker-compose >/dev/null 2>&1; then
        cd /home/fleet 2>/dev/null || cd /home/swarm/ai-homelab 2>/dev/null || true
        docker-compose restart beszel-agent >>"$LOG" 2>&1 || true
    fi
fi

exit 0