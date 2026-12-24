#!/usr/bin/env bash
# =============================================================================
# NEORV32 Workshop - RTL simulation with Synopsys VCS + Verdi (Module 4)
# -----------------------------------------------------------------------------
# usage: scripts/sim/run_vcs.sh [--cfu lab|solution] [--gui]
#   --gui   open Verdi on the waveform after the run
# Same file list, SRAM models, testbench and firmware as run_ghdl.sh, so a
# design that passes in GHDL at home behaves the same here.
# Run from the repository root.
# =============================================================================
# stop on errors and unset variables; a pipe fails if any part fails
set -euo pipefail

# ---- command-line options ----------------------------------------------------
CFU=lab
GUI=0
while [ $# -gt 0 ]; do
  case "$1" in
    --cfu) CFU="$2"; shift 2 ;;
    --gui) GUI=1; shift ;;
    *) echo "unknown option: $1"; exit 2 ;;
  esac
done

# work from the repository root; all output goes into sim_vcs/ (deleted at each run)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT=sim_vcs
rm -rf "$OUT"; mkdir -p "$OUT/libs/neorv32"

# 1. firmware
scripts/sim/get_firmware.sh "$OUT"

# 2. VHDL library mapping: everything goes into 'neorv32'
# synopsys_sim.setup tells vhdlan/vcs where each VHDL library lives on disk
cat > "$OUT/synopsys_sim.setup" <<EOF
WORK > DEFAULT
DEFAULT : ./libs/neorv32
neorv32 : ./libs/neorv32
EOF

FILES=()
while IFS= read -r f; do FILES+=("$f"); done < <(grep -v "^[[:space:]]*#" filelists/rtl_asic.f | sed "/^[[:space:]]*$/d")
if [ "$CFU" = "solution" ]; then
  [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ] || { echo "instructor/ (private repository) not present: no solution to simulate"; exit 2; }
  FILES=("${FILES[@]/rtl\/lab\/neorv32_cpu_alu_cfu.vhd/instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd}")
fi
FILES+=(sim/models/saed32_sram_models.vhd sim/tb/tb_neorv32_asic_top.vhd)
# absolute paths, because the tools run inside sim_vcs/
ABS=(); for f in "${FILES[@]}"; do ABS+=("$ROOT/$f"); done

cd "$OUT"
# analyse: VHDL-2008, 64-bit, no banner (-nc); -kdb writes the database Verdi reads
echo ">>> vhdlan: ${#ABS[@]} files (CFU: $CFU)"
vhdlan -full64 -nc -kdb -vhdl08 -work neorv32 "${ABS[@]}" | tee vhdlan.log

# elaborate the testbench into the executable simv; -debug_access+all keeps
# every signal visible for the waveform; -lca allows VCS limited-availability
# features (kept from the first working server run)
echo ">>> vcs: elaborate"
vcs -full64 -nc -kdb -debug_access+all -lca neorv32.tb_neorv32_asic_top -o simv | tee vcs.log

# 3. run, dumping all signals to an FSDB for Verdi
# (dump.ucli: commands simv runs at start-up through its UCLI command line)
cat > dump.ucli <<'EOF'
fsdbDumpfile wave.fsdb
fsdbDumpvars 0 tb_neorv32_asic_top +all
run
quit
EOF
echo ">>> run"
set +e
./simv -ucli -do dump.ucli 2>&1 | tee sim.log
set -e

# the verdict comes from the testbench's own "TB RESULT" line
if grep -q "TB RESULT: PASS" sim.log; then echo ">>> PASS"; RC=0; else echo ">>> FAIL"; RC=1; fi
# --gui: open Verdi on the waveform, in the background
[ "$GUI" = 1 ] && verdi -ssf wave.fsdb -dbdir simv.daidir &
exit $RC
