#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: $0 <lang> <run_tag> <source_dir_ou_zip> [archive_root]"
  echo "Exemple: $0 es run01 ~/storage/downloads/oel-ocr-fr-eval-hidden-96"
  exit 1
fi

LANG="$1"
RUN_TAG="$2"
SRC="$3"
ARCHIVE_ROOT="${4:-$HOME/storage/downloads/oel-ocr-archives}"
DEST="$ARCHIVE_ROOT/$LANG/$RUN_TAG"

mkdir -p "$DEST"

if [[ -f "$SRC" && "$SRC" == *.zip ]]; then
  unzip -o "$SRC" -d "$DEST"
elif [[ -d "$SRC" ]]; then
  cp -r "$SRC"/. "$DEST"/
else
  echo "Source introuvable : $SRC"
  exit 1
fi

{
  echo "date=$(date -Iseconds)"
  echo "lang=$LANG"
  echo "run_tag=$RUN_TAG"
  ls -lh "$DEST"
} > "$DEST/meta.txt"

echo "Archivé dans : $DEST"
