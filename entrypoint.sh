#!/usr/bin/env bash
# entrypoint.sh — restore-on-boot for Render Free tier (no persistent disk).
#
# Free tier wipes the container's filesystem on every restart (idle spin-down,
# redeploy, etc). This script runs before the gateway starts: if a backup
# archive exists in Backblaze B2, it's downloaded and restored so config,
# the WhatsApp link, and Claude auth survive the wipe. If no backup exists
# yet (first-ever boot), it just starts fresh.
#
# Pushing a NEW backup after you change something (link WhatsApp, paste a
# Claude token) is a separate, manual step — run `save-state.sh` from the
# in-app Terminal. There's no reliable shutdown hook on Free tier to automate
# that half safely.

set -euo pipefail

STATE_DIR="${OPENCLAW_STATE_DIR:-/data/.openclaw}"
WORKSPACE_DIR="${OPENCLAW_WORKSPACE_DIR:-/data/workspace}"
BUCKET="${B2_BUCKET:-bamc-clawbot-state-01}"
REMOTE="b2:${BUCKET}/latest.tar.gz"

if [ -z "${RCLONE_CONFIG_B2_ACCOUNT:-}" ] || [ -z "${RCLONE_CONFIG_B2_KEY:-}" ]; then
  echo "[startup] RCLONE_CONFIG_B2_ACCOUNT / RCLONE_CONFIG_B2_KEY not set —" >&2
  echo "[startup] skipping restore, starting with empty state (nothing will" >&2
  echo "[startup] persist across restarts until these are set in Render's" >&2
  echo "[startup] Environment tab)." >&2
elif rclone lsf "$REMOTE" >/dev/null 2>&1; then
  echo "[startup] Found remote backup at $REMOTE — restoring..."
  rm -rf "$STATE_DIR"
  mkdir -p /tmp/restore
  rclone copyto "$REMOTE" /tmp/restore/backup.tar.gz
  openclaw backup restore /tmp/restore/backup.tar.gz --target "$STATE_DIR"
  rm -rf /tmp/restore
  echo "[startup] Restore complete. Running doctor checks..."
  openclaw doctor || echo "[startup] doctor reported issues (non-fatal, continuing)"
else
  echo "[startup] No remote backup found at $REMOTE — starting fresh."
fi

mkdir -p "$STATE_DIR" "$WORKSPACE_DIR"

if [ "$#" -gt 0 ]; then
  exec "$@"
else
  exec node openclaw.mjs gateway --allow-unconfigured
fi
