#!/usr/bin/env bash
# save-state.sh — run this from the in-app Terminal (Control UI → Terminal
# tab) any time you've changed something worth keeping: right after linking
# WhatsApp, right after pasting a new Claude auth token, etc.
#
# It snapshots current state (config, WhatsApp session, auth profiles,
# workspace) and uploads it to Backblaze B2, overwriting the previous
# backup. entrypoint.sh downloads and restores this automatically on the
# next boot.

set -euo pipefail

BUCKET="${B2_BUCKET:-bamc-clawbot-state-01}"
REMOTE="b2:${BUCKET}/latest.tar.gz"

if [ -z "${RCLONE_CONFIG_B2_ACCOUNT:-}" ] || [ -z "${RCLONE_CONFIG_B2_KEY:-}" ]; then
  echo "RCLONE_CONFIG_B2_ACCOUNT / RCLONE_CONFIG_B2_KEY are not set in this" >&2
  echo "container's environment — set them in Render's Environment tab" >&2
  echo "first, then redeploy." >&2
  exit 1
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Creating backup..."
openclaw backup create --output "$TMP/backup" --verify

ARCHIVE="$(ls "$TMP"/backup*.tar.gz 2>/dev/null | head -n1)"
if [ -z "$ARCHIVE" ]; then
  echo "backup create did not produce an archive — aborting upload." >&2
  exit 1
fi

echo "Uploading $ARCHIVE to $REMOTE..."
rclone copyto "$ARCHIVE" "$REMOTE"

echo "Done. State saved — will be restored automatically on next boot."
