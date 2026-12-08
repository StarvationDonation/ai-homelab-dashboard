# Beszel Agent Auth Resolution — 2026-12-08

## Problem
All 4 Beszel agents got `WebSocket connection failed err="unexpected status code: 401"` — hub showed no systems.

## Root Cause
Two compounding issues:
1. **Wrong TOKEN** — nodes had `cc36d048-e285-472d-b12d-005b13118ca1` but the correct agent token is `cc36dfa9-a4f4-4d95-8c14-00411a9e8ca1` (user-supplied). Different UUIDs.
2. **Docker env baking** — Docker bakes env vars into the container at CREATE time. `docker restart` does NOT re-read `--env-file`. After fixing the env file, containers MUST be recreated (`docker rm` + `docker run`).

## Fix (applied 2026-12-08 18:15 UTC)
1. `sudo sed -i 's|^TOKEN=.*|TOKEN=<correct>|' /home/fleet/beszel_agent.env` on all 4 nodes
2. `docker rm -f beszel-agent-<node>` then `docker run` recreate with `--env-file`
3. Verified: all 4 agents log `WebSocket connected host=100.113.28.11:8090`

## Lesson
**Never trust `docker restart` to pick up env-file changes.** The durability chain for env changes is: edit file → `docker rm` → `docker run` → verify logs. This is the same "verify the full chain" rule that applies to compose files.

## Agent Deployment Shape (canonical)
```
docker run -d --name beszel-agent-<node> --restart=unless-stopped \
  --network host --env-file /home/fleet/beszel_agent.env \
  -v /var/run/docker.sock:/var/run/docker.sock:ro \
  -v /home/fleet/beszel_agent_data:/var/lib/beszel-agent \
  henrygd/beszel-agent:latest
```
Env file `/home/fleet/beszel_agent.env` (chmod 600): KEY, TOKEN, HUB_URL=http://100.113.28.11:8090, LISTEN=45876.