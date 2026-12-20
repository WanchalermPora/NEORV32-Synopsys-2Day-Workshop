#!/usr/bin/env bash
# =============================================================================
# Build the student release: everything except solutions, instructor notes,
# golden results and CI (which needs the solution).
#   scripts/make_student_release.sh   ->  dist/NEORV32_Workshop_student.zip
# =============================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p dist
STAGE="$(mktemp -d)/NEORV32_Workshop"
mkdir -p "$STAGE"
git ls-files 2>/dev/null > /tmp/ws_files.txt || find . -type f -not -path './dist/*' -not -path './.git/*' | sed 's|^\./||' > /tmp/ws_files.txt
grep -vE '^(solutions/|golden/|docs/instructor_notes.md|docs/audit_resolution.md|\.github/)' /tmp/ws_files.txt |
  while read -r f; do mkdir -p "$STAGE/$(dirname "$f")"; cp -p "$f" "$STAGE/$f"; done
# the student Makefile has no solution targets
sed -i -e '/^sim-solution:/,/^$/d' -e '/^check:/,/^$/d' "$STAGE/Makefile"
(cd "$(dirname "$STAGE")" && rm -f "$ROOT/dist/NEORV32_Workshop_student.zip" && zip -qr "$ROOT/dist/NEORV32_Workshop_student.zip" NEORV32_Workshop)
echo "wrote dist/NEORV32_Workshop_student.zip"
