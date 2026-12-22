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

# ---- standard-cell power rails on M1 (Module 7 built the ring and M5/M6 mesh) --
# Built now that the cells sit on the rows: compile_pg keeps the stacked vias
# from a rail up to the vertical M6 straps only where the rail feeds cells.
foreach {cmd obj} {remove_pg_strategy_via_rules rail_vias remove_pg_strategies s_rail remove_pg_patterns rail_pat} {
  catch {$cmd $obj}
}
create_pg_std_cell_conn_pattern rail_pat -layers {M1}
set_pg_strategy s_rail -core -pattern {{name: rail_pat} {nets: {VDD VSS}}}
set_pg_strategy_via_rule rail_vias -via_rule { \
  {{{strategies: s_rail} {layers: M1}} {{existing: strap} {layers: M6}} {via_master: default}} \
  {{intersection: undefined} {via_master: NIL}} }
compile_pg -strategies {s_rail} -via_rule rail_vias

ws_reports placed
# power connection of the placed standard cells: expect 0 floating wires,
# std cells and hard macros for both VDD and VSS
redirect -file $REPORT_ROOT/placed/pg_connectivity.rpt {check_pg_connectivity}
redirect -file $REPORT_ROOT/placed/pg_drc.rpt          {check_pg_drc}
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
