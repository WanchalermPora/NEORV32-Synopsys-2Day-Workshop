# =============================================================================
# NEORV32 Workshop - Module 3: logic synthesis of one configuration
# -----------------------------------------------------------------------------
#   make synth CONFIG=B     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/elaborated   (run 02_elaborate.tcl with the same CONFIG)
# Output: block <BLOCK>/synthesized, reports/config_<CONFIG>/synthesis/*.rpt,
#         outputs/<BLOCK>_syn.v
# Compare configurations with:  scripts/compare_ppa.sh A B C D
#
# Synthesis = map the generic logic of the elaborated block onto SAED32 RVT
# standard cells and optimise it for the 50 MHz clock in the SDC. About 40 to
# 60 s per configuration on the training server.
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME
# each configuration needs its own "make elab CONFIG=X" first (the generic is
# applied at elaboration)
if {![ws_block_exists $BLOCK/elaborated]} {
  puts "Error: $BLOCK/elaborated not found - run 02_elaborate.tcl with CONFIG=$CONFIG first"
  exit 1
}
# Work on a copy: the elaborated block stays as it is, so synthesis can be
# rerun (e.g. with another clock period) without elaborating again.
copy_block -from $BLOCK/elaborated -to $BLOCK/synthesized -force
open_block $BLOCK/synthesized

# scenario func@tt, TLU+ parasitics, constraints/neorv32_asic_top.sdc
ws_setup_scenario

# Logic synthesis only (no placement yet): map, then logic optimisation.
# compile_fusion runs the whole flow in stages; "-to logic_opto" stops before
# placement. Module 8 continues with "-from initial_place".
compile_fusion -to logic_opto

# qor, setup, hold, reg-to-reg setup, area and power reports
ws_reports synthesis
# check_timing lists anything unconstrained (Module 6 reads this file: 6
# expected warnings, all on the reset synchroniser and the rstn_i pin)
redirect -file $REPORT_ROOT/synthesis/check_timing.rpt {check_timing}

# gate-level netlist, for gate-level simulation (an extension exercise)
write_verilog -hierarchy all $OUT_DIR/${BLOCK}_syn.v
save_block
save_lib
# the line students look for at the end of logs/synth_<CONFIG>.log
puts "\[OK\] synthesized: $BLOCK/synthesized"
exit
