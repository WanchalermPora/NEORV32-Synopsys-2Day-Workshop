#!/usr/bin/env bash
# =============================================================================
# NEORV32 Workshop - Module 3: side-by-side PPA summary of synthesised configs
# -----------------------------------------------------------------------------
# usage: scripts/compare_ppa.sh A B C D
# Reads reports/config_<X>/synthesis/{qor,area,timing_setup,power}.rpt and
# prints the lines students compare. Report layouts differ slightly between
# Fusion Compiler releases, so the script prints matching lines rather than
# parsing numbers: read them, then fill in the Module 3 table in the manual.
# =============================================================================
set -u
[ $# -eq 0 ] && set -- A B C D
for c in "$@"; do
  d="reports/config_$c/synthesis"
  echo "================ configuration $c ================"
  if [ ! -d "$d" ]; then echo "  (no reports - run 02_elaborate + 03_synthesis with CONFIG=$c)"; continue; fi
  echo "-- area"
  grep -iE "total cell area|cell area|^ *neorv32_asic_top " "$d/area.rpt" | head -5
  echo "-- largest blocks (register file, multiplier, CFU)"
  grep -iE "regfile|muldiv|cfu" "$d/area.rpt" | head -6
  echo "-- timing"
  grep -iE "wns|tns|slack \(|critical path length" "$d/qor.rpt" "$d/timing_setup.rpt" | head -6
  echo "-- power"
  grep -iE "total power|total *[0-9]" "$d/power.rpt" | head -3
done
