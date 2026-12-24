#!/usr/bin/env bash
# =============================================================================
# NEORV32 Workshop - RTL simulation with GHDL (free; used by CI and at home)
# -----------------------------------------------------------------------------
# usage: scripts/sim/run_ghdl.sh [--cfu lab|solution] [--expect-fail] [--wave]
#   --cfu lab        simulate the student file rtl/lab/neorv32_cpu_alu_cfu.vhd (default)
#   --cfu solution   simulate instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd instead
#   --expect-fail    succeed only if the testbench reports FAIL (CI check that the
#                    unfinished skeleton is caught by the test)
#   --wave           also write sim_ghdl/wave.ghw (open with GTKWave)
#   -g<NAME>=<VAL>   testbench generic, e.g. -gCPU_FAST_MUL_EN=1 -gCPU_RF_ARCH_SEL=3
# Needs: ghdl (>= 3.0), make, python3, a RISC-V GCC (see sw/cfu_test/Makefile)
# Run from the repository root.
# =============================================================================
# -e stop on the first failing command, -u stop on an unset variable,
# -o pipefail a pipe fails if any part of it fails
set -euo pipefail

# ---- command-line options ----------------------------------------------------
CFU=lab
EXPECT_FAIL=0
WAVE=0
GENERICS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --cfu) CFU="$2"; shift 2 ;;
    --expect-fail) EXPECT_FAIL=1; shift ;;
    --wave) WAVE=1; shift ;;
    -g*) GENERICS+=("$1"); shift ;;
    *) echo "unknown option: $1"; exit 2 ;;
  esac
done

# work from the repository root, wherever the script was called from;
# everything this script makes goes into sim_ghdl/ (deleted at each run)
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT=sim_ghdl
rm -rf "$OUT"; mkdir -p "$OUT"

# 1. firmware -> imem.hex
scripts/sim/get_firmware.sh "$OUT"

# 2. RTL file list (+ CFU choice) + SRAM models + testbench
# the same file list Fusion Compiler uses, without comments and empty lines
FILES=()
while IFS= read -r f; do FILES+=("$f"); done < <(grep -v "^[[:space:]]*#" filelists/rtl_asic.f | sed "/^[[:space:]]*$/d")
# --cfu solution: put the instructor's CFU in place of the student file
# (bash pattern substitution on every list entry)
if [ "$CFU" = "solution" ]; then
  [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ] || { echo "instructor/ (private repository) not present: no solution to simulate"; exit 2; }
  FILES=("${FILES[@]/rtl\/lab\/neorv32_cpu_alu_cfu.vhd/instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd}")
elif [ "$CFU" != "lab" ]; then
  echo "--cfu must be lab or solution"; exit 2
fi
# simulation only: SRAM behavioural models and the testbench
FILES+=(sim/models/saed32_sram_models.vhd sim/tb/tb_neorv32_asic_top.vhd)

# VHDL-2008, every file into library neorv32 (as in Fusion Compiler);
# -frelaxed accepts a few constructs of upstream NEORV32 that strict GHDL refuses
GFLAGS=(--std=08 --work=neorv32 --workdir="$ROOT/$OUT" -frelaxed)
echo ">>> GHDL: analysing ${#FILES[@]} files (CFU: $CFU)"
ghdl -a "${GFLAGS[@]}" "${FILES[@]}"

# 3. run (from $OUT so the IMEM model finds imem.hex)
# --ieee-asserts=disable: hides the many harmless numeric_std warnings at time 0
# ${GENERICS[@]+...}: pass -g options only if there are any (safe with set -u)
RUNFLAGS=(--max-stack-alloc=0 --ieee-asserts=disable ${GENERICS[@]+"${GENERICS[@]}"})
[ "$WAVE" = 1 ] && RUNFLAGS+=(--wave=wave.ghw)
set +e
# elaborate + run in one step (works with the mcode, LLVM and GCC GHDL backends)
( cd "$OUT" && ghdl --elab-run "${GFLAGS[@]}" tb_neorv32_asic_top "${RUNFLAGS[@]}" ) 2>&1 | tee "$OUT/sim.log"
RC=${PIPESTATUS[0]}
set -e

# 4. the verdict comes from the testbench's own line, not from GHDL's exit code
if grep -q "TB RESULT: PASS" "$OUT/sim.log"; then RESULT=pass; else RESULT=fail; fi
echo ">>> simulation result: $RESULT (exit code $RC)"
if [ "$EXPECT_FAIL" = 1 ]; then
  [ "$RESULT" = fail ] && { echo ">>> expected FAIL seen - OK"; exit 0; }
  echo ">>> expected FAIL but the test passed"; exit 1
fi
[ "$RESULT" = pass ]
