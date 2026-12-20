#!/usr/bin/env bash
# =============================================================================
# Regenerate filelists/rtl_asic.f from upstream's file_list_core.f.
# Run after updating third_party/neorv32 to a new NEORV32 release.
# =============================================================================
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="$ROOT/third_party/neorv32/rtl/file_list_core.f"
OUT="$ROOT/filelists/rtl_asic.f"

{
cat <<'EOF'
# ============================================================================
# RTL file list for the NEORV32 workshop ASIC (single source of truth).
# Used by Fusion Compiler (scripts/fc/02_elaborate.tcl), VCS (scripts/sim/run_vcs.sh)
# and GHDL (scripts/sim/run_ghdl.sh). Paths are relative to the repository root.
# Every file goes into the VHDL library 'neorv32'. Order = compile order.
#
# Derived from third_party/neorv32/rtl/file_list_core.f (NEORV32 v1.13.9) with:
#   neorv32_imem.vhd, neorv32_imem_image.vhd -> rtl/asic/neorv32_imem_saed32.vhd
#   neorv32_dmem.vhd                         -> rtl/asic/neorv32_dmem_saed32.vhd
#   neorv32_cpu_alu_cfu.vhd                  -> rtl/lab/neorv32_cpu_alu_cfu.vhd
# and the ASIC top level appended. Regenerate with scripts/gen_filelist.sh.
# ============================================================================
EOF
while read -r l; do
  [ -z "$l" ] && continue
  f=$(basename "$l")
  case "$f" in
    neorv32_imem_image.vhd) ;;
    neorv32_imem.vhd)        echo "rtl/asic/neorv32_imem_saed32.vhd" ;;
    neorv32_dmem.vhd)        echo "rtl/asic/neorv32_dmem_saed32.vhd" ;;
    neorv32_cpu_alu_cfu.vhd) echo "rtl/lab/neorv32_cpu_alu_cfu.vhd" ;;
    *)                       echo "third_party/neorv32/rtl/core/$f" ;;
  esac
done < "$UP"
echo "rtl/top/neorv32_asic_top.vhd"
} > "$OUT"
echo "wrote $OUT ($(grep -vc '^#' "$OUT") files)"
