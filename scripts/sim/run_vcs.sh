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
set -euo pipefail

CFU=lab
GUI=0
while [ $# -gt 0 ]; do
  case "$1" in
    --cfu) CFU="$2"; shift 2 ;;
    --gui) GUI=1; shift ;;
    *) echo "unknown option: $1"; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT=sim_vcs
rm -rf "$OUT"; mkdir -p "$OUT/libs/neorv32"

# 1. firmware
make -C sw/cfu_test --no-print-directory imem.hex
cp sw/cfu_test/imem.hex "$OUT/imem.hex"

# 2. VHDL library mapping: everything goes into 'neorv32'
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
ABS=(); for f in "${FILES[@]}"; do ABS+=("$ROOT/$f"); done

cd "$OUT"
echo ">>> vhdlan: ${#ABS[@]} files (CFU: $CFU)"
vhdlan -full64 -nc -kdb -vhdl08 -work neorv32 "${ABS[@]}" | tee vhdlan.log

echo ">>> vcs: elaborate"
vcs -full64 -nc -kdb -debug_access+all -lca neorv32.tb_neorv32_asic_top -o simv | tee vcs.log

# 3. run, dumping all signals to an FSDB for Verdi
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

if grep -q "TB RESULT: PASS" sim.log; then echo ">>> PASS"; RC=0; else echo ">>> FAIL"; RC=1; fi
[ "$GUI" = 1 ] && verdi -ssf wave.fsdb -dbdir simv.daidir &
exit $RC
