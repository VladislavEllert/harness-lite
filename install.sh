#!/usr/bin/env bash
# harness-lite installer.
#
#   ./install.sh [project-dir] [--update]
#   curl -fsSL https://raw.githubusercontent.com/VladislavEllert/harness-lite/main/install.sh | bash -s -- [project-dir] [--update]
#
# Файлы проекта (AGENTS.md, CLAUDE.md, .memory-bank/) создаются только если их нет — никогда не перезаписываются.
# Файлы harness-lite (.claude/hooks, .claude/skills/<наши>) создаются, а с --update обновляются.
# Хуки дописываются в существующий .claude/settings.json, остальные настройки не трогаются.
set -euo pipefail

REPO_URL="${HARNESS_LITE_REPO:-https://github.com/VladislavEllert/harness-lite.git}"
TARGET="."
UPDATE=0
for arg in "$@"; do
  case "$arg" in
    --update) UPDATE=1 ;;
    -h|--help) sed -n '2,10p' "$0" 2>/dev/null || true; exit 0 ;;
    *) TARGET="$arg" ;;
  esac
done

command -v python3 >/dev/null || { echo "Нужен python3 (хуки и установщик на нём)." >&2; exit 1; }

# Где лежит шаблон: рядом со скриптом или (при запуске через curl) — во временном клоне.
SRC=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  [ -d "$here/template" ] && SRC="$here"
fi
if [ -z "$SRC" ]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  git clone --quiet --depth 1 "$REPO_URL" "$tmp/harness-lite"
  SRC="$tmp/harness-lite"
fi
TPL="$SRC/template"
VERSION="$(cat "$SRC/VERSION" 2>/dev/null || echo dev)"

mkdir -p "$TARGET"
TARGET="$(cd "$TARGET" && pwd)"
NAME="$(basename "$TARGET")"
echo "harness-lite $VERSION → $TARGET"

if ! git -C "$TARGET" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  git -C "$TARGET" init --quiet
  echo "  git init"
fi

created=0; updated=0; kept=0
place() { # place <relpath> <mode: project|managed>
  local rel="$1" mode="$2" src="$TPL/$1" dst="$TARGET/$1"
  mkdir -p "$(dirname "$dst")"
  if [ ! -e "$dst" ]; then
    cp "$src" "$dst"; created=$((created+1))
  elif [ "$mode" = managed ] && [ "$UPDATE" = 1 ]; then
    if ! cmp -s "$src" "$dst"; then cp "$src" "$dst"; updated=$((updated+1)); fi
  else
    kept=$((kept+1))
  fi
}

# Файлы проекта
for f in AGENTS.md CLAUDE.md .memory-bank/index.md .memory-bank/product.md .memory-bank/tech.md .memory-bank/progress.md .memory-bank/decisions.md; do
  [ -e "$TARGET/$f" ] && { kept=$((kept+1)); continue; }
  place "$f" project
  [ "$f" = AGENTS.md ] && python3 -I - "$TARGET/AGENTS.md" "$NAME" <<'PY'
import sys; p, name = sys.argv[1], sys.argv[2]
s = open(p, encoding="utf-8").read().replace("{{PROJECT_NAME}}", name)
open(p, "w", encoding="utf-8").write(s)
PY
done

# Файлы harness-lite
MANIFEST="$TARGET/.claude/harness-lite.files"
NEW_MANIFEST="$(cd "$TPL" && find .claude -type f ! -name settings.json ! -name '.DS_Store' ! -name '*.pyc' | sed 's|^\./||' | sort)"
removed=0
# При --update убираем файлы, которые раньше ставил harness-lite, а теперь их в шаблоне нет.
if [ "$UPDATE" = 1 ] && [ -f "$MANIFEST" ]; then
  while read -r f; do
    [ -n "$f" ] && [ -f "$TARGET/$f" ] && { rm -f "$TARGET/$f"; removed=$((removed+1)); }
  done < <(comm -23 <(sort "$MANIFEST") <(echo "$NEW_MANIFEST"))
  find "$TARGET/.claude/skills" "$TARGET/.claude/hooks" -type d -empty -delete 2>/dev/null || true
fi
while read -r f; do
  place "$f" managed
done <<< "$NEW_MANIFEST"
echo "$NEW_MANIFEST" > "$MANIFEST"
chmod +x "$TARGET"/.claude/hooks/*.py "$TARGET"/.claude/skills/transcribe/scripts/*.sh 2>/dev/null || true

# settings.json: дописываем наши хуки, не трогая остальное
python3 -I - "$TPL/.claude/settings.json" "$TARGET/.claude/settings.json" <<'PY'
import json, sys, os
src, dst = sys.argv[1], sys.argv[2]
ours = json.load(open(src, encoding="utf-8"))
cur = json.load(open(dst, encoding="utf-8")) if os.path.exists(dst) else {}
hooks = cur.setdefault("hooks", {})
for event, groups in ours["hooks"].items():
    existing = hooks.setdefault(event, [])
    have = {h.get("command") for g in existing for h in g.get("hooks", [])}
    for g in groups:
        if not all(h["command"] in have for h in g["hooks"]):
            existing.append(g)
with open(dst, "w", encoding="utf-8") as f:
    json.dump(cur, f, ensure_ascii=False, indent=2); f.write("\n")
PY

# .gitignore
gi="$TARGET/.gitignore"; touch "$gi"
for line in ".env" ".env.*" "!.env.example" ".claude/settings.local.json" "*.transcribe.json" ".DS_Store"; do
  grep -qxF -- "$line" "$gi" || echo "$line" >> "$gi"
done

echo "$VERSION" > "$TARGET/.claude/harness-lite.version"

if [ -f "$TARGET/CLAUDE.md" ] && ! grep -q '@AGENTS.md' "$TARGET/CLAUDE.md"; then
  echo "  ! CLAUDE.md уже был и не подключает AGENTS.md — добавь в него строку @AGENTS.md"
fi

echo "  создано: $created, обновлено: $updated, удалено: $removed, оставлено как есть: $kept"
echo
echo "Дальше: cd \"$TARGET\" && claude, затем /kickoff"
