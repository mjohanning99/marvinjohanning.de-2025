#!/usr/bin/env bash
# Create a new log note from _notes/_template.md.
# Usage: tools/new-note.sh "Title of the note" [slug]
set -euo pipefail
cd "$(dirname "$0")/.."

title="${1:?usage: tools/new-note.sh \"Title of the note\" [slug]}"
if [ -n "${2:-}" ]; then
	slug="$2"
else
	slug=$(printf '%s' "$title" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g')
fi
[ -n "$slug" ] || { echo "could not derive a slug from the title" >&2; exit 1; }

date="$(date +%F)"
out="_notes/${date}-${slug}.md"
[ -e "$out" ] && { echo "already exists: $out" >&2; exit 1; }

sed -e "s|^title: .*|title: \"${title//\"/\\\"}\"|" \
    -e "s|^date: .*|date: ${date} 12:00:00 +0100|" \
    _notes/_template.md > "$out"
echo "wrote $out"