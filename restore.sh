#!/usr/bin/env bash
# Puts the files back as they were before an install.
#
#   ./restore.sh            undo the last install
#   ./restore.sh <backup>   undo the install that made this backup folder
#
# Files the kit added are moved into the backup folder, not deleted.
set -euo pipefail

ROOT="$HOME/.config/shell-backups"
BACKUP="${1:-}"
if [ -z "$BACKUP" ]; then
  for d in "$ROOT"/*/; do
    [ -f "$d/manifest" ] && [ ! -e "$d/restored" ] && BACKUP=${d%/}
  done
fi
if [ -z "$BACKUP" ] || [ ! -f "$BACKUP/manifest" ]; then
  echo "No backup to restore in $ROOT" >&2
  exit 1
fi

echo "Restoring $BACKUP"
while read -r kind path; do
  if [ -e "$HOME/$path" ]; then
    mkdir -p "$BACKUP/removed/$(dirname "$path")"
    mv "$HOME/$path" "$BACKUP/removed/$path"
  fi
  if [ "$kind" = had ]; then
    cp -pR "$BACKUP/files/$path" "$HOME/$path"
    echo "  put back  ~/$path"
  else
    echo "  removed   ~/$path"
  fi
done <"$BACKUP/manifest"
touch "$BACKUP/restored"
echo "Done. Open a new terminal."
