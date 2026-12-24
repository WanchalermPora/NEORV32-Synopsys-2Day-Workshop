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
# -u: stop on an unset variable (catches typos in this script)
set -u
# no arguments -> compare all four configurations
[ $# -eq 0 ] && set -- A B C D
for c in "$@"; do
  d="reports/config_$c/synthesis"
  echo "================ configuration $c ================"
  if [ ! -d "$d" ]; then echo "  (no reports - run 02_elaborate + 03_synthesis with CONFIG=$c)"; continue; fi
  echo "-- area (Total line: combinational, sequential, black boxes = the 5 SRAMs)"
  grep -iE "^total cell area|^Total " "$d/area.rpt" | head -3
  # synthesis flattens the hierarchy, so this section is usually empty
  echo "-- largest blocks (register file, multiplier, CFU)"
  grep -iE "regfile|muldiv|cfu" "$d/area.rpt" | head -6
  # WNS = worst negative slack, TNS = total negative slack; positive WNS = met
  echo "-- timing (WNS/TNS for setup and hold)"
  grep -E "^Design .*\((Setup|Hold)\)" "$d/qor.rpt"
  echo "-- worst register-to-register path (the CPU's own critical path)"
  grep -m3 -E "Startpoint|Endpoint|slack \(" "$d/timing_setup_reg2reg.rpt" 2>/dev/null \
    || echo "  (timing_setup_reg2reg.rpt missing: re-run synthesis)"
  # power is printed in pW: 6.61e+10 pW = 66.1 mW
  echo "-- power (internal, switching, leakage, total)"
  grep -E "^Total " "$d/power.rpt" | head -2
done
