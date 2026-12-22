# =============================================================================
# NEORV32 Workshop - Module 8: placement, clock tree, routing
# -----------------------------------------------------------------------------
#   make pnr CONFIG=A     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/floorplan
# Output: blocks <BLOCK>/placed, <BLOCK>/cts, <BLOCK>/routed (checkpoints:
#         if one step fails in class, start the next from the saved block)
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME

# ---- placement + optimisation ---------------------------------------------------
copy_block -from $BLOCK/floorplan -to $BLOCK/placed -force
open_block $BLOCK/placed
ws_setup_scenario
compile_fusion -from initial_place -to final_opto
ws_reports placed
# power connection of the now-placed standard cells: expect 0 floating
# wires, std cells and hard macros for both VDD and VSS
redirect -file $REPORT_ROOT/placed/pg_connectivity.rpt {check_pg_connectivity}
save_block

# ---- clock tree synthesis + clock optimisation ---------------------------------
copy_block -from $BLOCK/placed -to $BLOCK/cts -force
open_block $BLOCK/cts
ws_setup_scenario
clock_opt
file mkdir $REPORT_ROOT/cts
redirect -file $REPORT_ROOT/cts/clock_qor.rpt {report_clock_qor}
ws_reports cts
save_block

# ---- routing + post-route optimisation -------------------------------------------
copy_block -from $BLOCK/cts -to $BLOCK/routed -force
open_block $BLOCK/routed
ws_setup_scenario
route_auto
route_opt
ws_reports routed
save_block
save_lib
puts "\[OK\] routed: $BLOCK/routed"
exit
