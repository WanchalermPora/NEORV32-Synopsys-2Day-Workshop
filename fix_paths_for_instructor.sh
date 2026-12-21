#!/usr/bin/env bash
# =============================================================================
# fix_paths_for_instructor.sh
# -----------------------------------------------------------------------------
# For a public repository whose solutions now live in the PRIVATE repository
# cloned as ./instructor (ignored by the public .gitignore). Updates only:
#   scripts/sim/run_ghdl.sh, scripts/sim/run_vcs.sh  solutions/ -> instructor/solutions/,
#                                                    and macOS bash 3.2 fixes
#   Makefile                       solution tests only when instructor/ is present
#   scripts/make_student_release.sh  leaves out instructor/
#   .github/workflows/check.yml    fetches the private repo if INSTRUCTOR_TOKEN is set
# Moves nothing and commits nothing: review the changes in GitHub Desktop.
#
#   bash fix_paths_for_instructor.sh            # preview
#   bash fix_paths_for_instructor.sh --apply    # edit the files
# =============================================================================
set -euo pipefail
APPLY=0
[ "${1:-}" = "--apply" ] && APPLY=1
REPO="${REPO:-$HOME/Downloads/NEORV32-Synopsys-2Day-Workshop}"
GH_USER="${GH_USER:-WanchalermPora}"
PRIVATE_NAME="${PRIVATE_NAME:-NEORV32-Synopsys-2Day-Workshop_instructor}"

say()  { printf '%s\n' "$*"; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
edit() { if [ "$APPLY" = 1 ]; then perl -0pi -e "$2" "$1"; else say "   would edit: $1"; fi; }

[ -f "$REPO/filelists/rtl_asic.f" ] || die "$REPO is not the workshop repository (set REPO=...)"
cd "$REPO"
command -v perl >/dev/null || die "perl is required (it ships with macOS)"
if grep -q "instructor/solutions/rtl" scripts/sim/run_ghdl.sh; then die "already updated: nothing to do"; fi
[ "$APPLY" = 1 ] && say "Editing files in $REPO" || say "PREVIEW for $REPO (add --apply to edit)"

# simulation scripts: new solution path; no 'mapfile' and no empty-array
# expansion under 'set -u' (both fail in macOS bash 3.2)
for s in scripts/sim/run_ghdl.sh scripts/sim/run_vcs.sh; do
  edit "$s" '
    s!^mapfile -t FILES < <\(grep[^\n]*$!FILES=()\nwhile IFS= read -r f; do FILES+=("\$f"); done < <(grep -v "^[[:space:]]*#" filelists/rtl_asic.f | sed "/^[[:space:]]*\$/d")!m;
    s!/solutions/rtl/neorv32_cpu_alu_cfu\.vhd!/instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd!g;
    s!simulate solutions/rtl/!simulate instructor/solutions/rtl/!g;
    s!^(if \[ "\$CFU" = "solution" \]; then\n)!$1  [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ] || { echo "instructor/ (private repository) not present: no solution to simulate"; exit 2; }\n!m;
    s!"\$\{GENERICS\[\@\]\}"!\$\{GENERICS[\@]+"\$\{GENERICS[\@]\}"\}!g;
  '
done

# Makefile: solution runs only when instructor/ is present
edit Makefile '
  s{check: tcl-check\n\tscripts/sim/run_ghdl.sh --cfu solution\n\tscripts/sim/run_ghdl.sh --cfu solution -gCPU_FAST_MUL_EN=true\n\tscripts/sim/run_ghdl.sh --cfu solution -gCPU_RF_ARCH_SEL=3\n\tscripts/sim/run_ghdl.sh --cfu lab --expect-fail\n}
   {check: tcl-check\n\t\@if [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ]; then \\\n\t  scripts/sim/run_ghdl.sh --cfu solution && \\\n\t  scripts/sim/run_ghdl.sh --cfu solution -gCPU_FAST_MUL_EN=true && \\\n\t  scripts/sim/run_ghdl.sh --cfu solution -gCPU_RF_ARCH_SEL=3; \\\n\telse \\\n\t  echo "instructor/ not present: skipping solution simulations"; \\\n\tfi\n\tscripts/sim/run_ghdl.sh --cfu lab --expect-fail\n};
  s{#    make sim-solution     GHDL: instructor solution\n}{#    make sim-solution     GHDL: instructor solution (needs instructor/)\n};
  s{#    make check            CI: solution must PASS, untouched skeleton must FAIL,\n#                          Tcl scripts must be well-formed\n}
   {#    make check            CI: Tcl well-formed, untouched skeleton must FAIL,\n#                          solution must PASS (when instructor/ is present)\n};
'

# student release: instructor/ is untracked anyway; keep .github out
edit scripts/make_student_release.sh '
  s{\Q^(solutions/|golden/|docs/instructor_notes.md|docs/audit_resolution.md|\.github/)\E}{^(instructor/|\\.github/)};
'

# GitHub check: fetch the private repo when the INSTRUCTOR_TOKEN secret exists
edit .github/workflows/check.yml '
  s{(      - name: Install GHDL, RISC-V GCC, Tcl\n)}
   {      - name: Fetch private instructor repository (optional)\n        env:\n          TOKEN: \${{ secrets.INSTRUCTOR_TOKEN }}\n        run: |\n          if [ -n "\$TOKEN" ]; then\n            git clone --depth 1 "https://x-access-token:\${TOKEN}\@github.com/'"$GH_USER/$PRIVATE_NAME"'.git" instructor\n          else\n            echo "INSTRUCTOR_TOKEN not set: solution simulations will be skipped"\n          fi\n\n$1};
'

if [ "$APPLY" = 1 ]; then
  ok=1
  chk() { grep -q -- "$2" "$1" || { say "   EDIT NOT APPLIED: $1 (expected: $2)"; ok=0; }; }
  nochk() { if grep -q -- "$2" "$1"; then say "   EDIT NOT APPLIED: $1 (still contains: $2)"; ok=0; fi; }
  for s in scripts/sim/run_ghdl.sh scripts/sim/run_vcs.sh; do
    chk "$s" "instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd"; nochk "$s" "mapfile"
    chk "$s" "while IFS= read -r f"
  done
  chk scripts/sim/run_ghdl.sh 'GENERICS\[@\]+'
  chk Makefile "instructor/ not present: skipping solution simulations"
  chk scripts/make_student_release.sh "instructor/"
  chk .github/workflows/check.yml "INSTRUCTOR_TOKEN"
  [ "$ok" = 1 ] || die "some edits did not apply. Undo with: cd \"$REPO\" && git checkout -- ."
  say "   all edits verified"
fi

if [ "$APPLY" = 1 ]; then
  say ""
  say "Done. In GitHub Desktop: review the 5 changed files, commit, push."
  say "The private repository must be cloned as the folder 'instructor':"
  say "  git clone https://github.com/$GH_USER/$PRIVATE_NAME.git \"$REPO/instructor\""
fi

