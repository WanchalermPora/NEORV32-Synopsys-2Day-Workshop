# =============================================================================
# NEORV32 Workshop - Module 3: logic synthesis of one configuration
# -----------------------------------------------------------------------------
#   fc_shell -f scripts/fc/03_synthesis.tcl -x "set CONFIG B" | tee logs/synth_B.log
# Input : block <BLOCK>/elaborated   (run 02_elaborate.tcl with the same CONFIG)
# Output: block <BLOCK>/synthesized, reports/config_<CONFIG>/synthesis/*.rpt,
#         outputs/<BLOCK>_syn.v
# Compare configurations with:  scripts/compare_ppa.sh A B C D
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME
if {[sizeof_collection [get_blocks -quiet $BLOCK/elaborated]] == 0} {
  puts "Error: $BLOCK/elaborated not found - run 02_elaborate.tcl with CONFIG=$CONFIG first"
  exit 1
}
copy_block -from $BLOCK/elaborated -to $BLOCK/synthesized -force
open_block $BLOCK/synthesized

ws_setup_scenario

# Logic synthesis only (no placement yet): map, then logic optimisation.
compile_fusion -to logic_opto

ws_reports synthesis
redirect -file $REPORT_ROOT/synthesis/check_timing.rpt {check_timing}

write_verilog -hierarchy all $OUT_DIR/${BLOCK}_syn.v
save_block
save_lib
puts "\[OK\] synthesized: $BLOCK/synthesized"
exit
