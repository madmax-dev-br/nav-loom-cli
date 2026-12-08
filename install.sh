#!/usr/bin/env bash
# Install the navloom command and the three skills.
#   ./install.sh                      # navloom em ~/.local/bin + skills em ~/.cursor/skills
#   ./install.sh --claude             # também ~/.claude/skills
#   ./install.sh --project <pasta>    # skills em <pasta>/.cursor/skills (e .claude/skills com --claude)
#   ./install.sh --bin <pasta>        # outro lugar para o comando
set -e
ROOT=$(cd "$(dirname "$0")" && pwd)
BIN="$HOME/.local/bin"; PROJECT=""; CLAUDE=0
while [ $# -gt 0 ]; do
  case "$1" in --claude) CLAUDE=1 ;; --project) PROJECT="$2"; shift ;; --bin) BIN="$2"; shift ;; *) echo "opção desconhecida: $1" >&2; exit 2 ;; esac
  shift
done
for t in awk jq; do command -v $t >/dev/null || { echo "falta $t" >&2; exit 1; }; done
command -v adb >/dev/null || [ -x "$HOME/Library/Android/sdk/platform-tools/adb" ] || echo "aviso: adb não encontrado (Android SDK platform-tools)"
mkdir -p "$BIN"; ln -sf "$ROOT/bin/navloom" "$BIN/navloom"
echo "comando: $BIN/navloom -> $ROOT/bin/navloom"
case ":$PATH:" in *":$BIN:"*) ;; *) echo "aviso: $BIN não está no PATH" ;; esac
base="${PROJECT:-$HOME}"
dests="$base/.cursor/skills"; [ $CLAUDE = 1 ] && dests="$dests $base/.claude/skills"
for d in $dests; do
  mkdir -p "$d"
  for s in "$ROOT"/skills/*/; do n=$(basename "$s"); rm -rf "$d/$n"; cp -R "$s" "$d/$n"; done
  echo "skills: $d/{$(ls "$ROOT/skills" | paste -sd, -)}"
done
