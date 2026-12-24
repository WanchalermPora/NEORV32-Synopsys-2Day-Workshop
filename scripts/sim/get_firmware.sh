#!/usr/bin/env bash
# =============================================================================
# NEORV32 Workshop - put the test firmware image (imem.hex) into a simulation
# folder. Used by run_ghdl.sh and run_vcs.sh.
#   scripts/sim/get_firmware.sh <output folder>
# With a RISC-V GCC on the PATH the firmware is built from sw/cfu_test.
# Without one (e.g. a training server with only the Synopsys tools) the
# committed copy sw/cfu_test/imem_prebuilt.hex is used: the firmware is the
# same for every lab and configuration, only the hardware changes.
# Refresh the copy after changing main.c:  make fw-prebuilt
# =============================================================================
set -euo pipefail
# $1 = the simulation folder that will hold imem.hex (sim_ghdl or sim_vcs)
OUT="$1"
# compiler name prefix: from RISCV_PREFIX if set (e.g. riscv-none-elf- for the
# xPack toolchain in ~/.tcshrc), else the Ubuntu default
PREFIX="${RISCV_PREFIX:-riscv64-unknown-elf-}"
if command -v "${PREFIX}gcc" >/dev/null 2>&1; then
  make -C sw/cfu_test --no-print-directory imem.hex
  cp sw/cfu_test/imem.hex "$OUT/imem.hex"
elif [ -f sw/cfu_test/imem_prebuilt.hex ]; then
  echo ">>> ${PREFIX}gcc not found: using the committed firmware sw/cfu_test/imem_prebuilt.hex"
  cp sw/cfu_test/imem_prebuilt.hex "$OUT/imem.hex"
else
  echo "Error: no ${PREFIX}gcc and no sw/cfu_test/imem_prebuilt.hex" >&2
  exit 1
fi
