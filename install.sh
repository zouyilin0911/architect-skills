#!/usr/bin/env bash
# install.sh -- install the seven skills into the DSH skills directory
# usage:
#   ./install.sh                 install into ~/.dsh/skills
#   ./install.sh --force         overwrite existing copies
#   ./install.sh --target <dir>  install into a custom directory (e.g. project .dsh/skills)
set -euo pipefail

TARGET="$HOME/.dsh/skills"
FORCE=0

while [ $# -gt 0 ]; do
  case "$1" in
    --force|-f) FORCE=1; shift ;;
    --target|-t) TARGET="$2"; shift 2 ;;
    -h|--help) sed -n '2,7p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 1 ;;
  esac
done

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS=(architect architect-radical architect-conservative frontend-engineer quality-engineer code-reviewer boss-reviewer)

mkdir -p "$TARGET"

for s in "${SKILLS[@]}"; do
  src="$HERE/$s"
  if [ ! -f "$src/SKILL.md" ]; then
    echo "skip $s (missing SKILL.md at $src)" >&2
    continue
  fi
  dst="$TARGET/$s"
  if [ -e "$dst" ]; then
    if [ "$FORCE" -ne 1 ]; then
      echo "skip $s (already exists, use --force): $dst" >&2
      continue
    fi
    rm -rf "$dst"
  fi
  cp -R "$src" "$dst"
  echo "installed $s -> $dst"
done

echo
echo "done. keep all seven skills side by side (radical / conservative / frontend share ../architect/references)."
echo "enable them in DSH GUI: Settings -> Skills."
