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
# 1. the rails: one M1 wire along every row edge (0.06 um, SAED32's rail width)
foreach {cmd obj} {remove_pg_strategy_via_rules rail_vias remove_pg_strategies s_rail remove_pg_patterns rail_pat} {
  catch {$cmd $obj}
}
create_pg_std_cell_conn_pattern rail_pat -layers {M1}
set_pg_strategy s_rail -core -pattern {{name: rail_pat} {nets: {VDD VSS}}}
compile_pg -strategies {s_rail}
# 2. the via stacks from each vertical M6 strap down to every rail it crosses.
#    compile_pg builds these too, but then deletes all of them as "dangling"
#    (it does so on M8 and M6, with and without cells), so create_pg_vias makes
#    them explicitly. check_pg_drc below confirms they are clean.
# Two cuts per layer, side by side along the rail: by default create_pg_vias
# fills the whole rail-strap crossing, so every stack got a 3 um wide pad on
# M2-M5 that blocked the signal tracks under each strap (router shorts). One cut
# per layer removed the shorts but broke two rules: the tiny M2-M5 pads were
# below the minimum metal area, and a via into the wide M6 strap needs at least
# two cuts. A 2x1 array is still small and meets both.
foreach {rule code} {r12 VIA12SQ_C r23 VIA23SQ_C r34 VIA34SQ_C r45 VIA45SQ_C r56 VIA56SQ_C} {
  catch {remove_pg_via_master_rules $rule}
  set_pg_via_master_rule $rule -contact_code $code -via_array_dimension {2 1}
}
create_pg_vias -nets {VDD VSS} -from_layers M6 -to_layers M1 -drc no_check \
  -via_masters {r12 r23 r34 r45 r56}
# 3. remove the short rail pieces that no strap crosses (beside the SRAMs and
#    at the core edge): no cell sits on them, they only show up as "floating"
if {[catch {
  set stubs [filter_collection [check_pg_connectivity -nets {VDD VSS}] "object_class==shape"]
  puts "Removing [sizeof_collection $stubs] unconnected rail pieces"
  if {[sizeof_collection $stubs] > 0} { remove_objects $stubs }
} msg]} { puts "Note: rail pieces not removed ($msg); they are harmless" }

ws_reports placed
# power connection of the placed standard cells: expect 0 floating wires,
# std cells and hard macros for both VDD and VSS, and no PG DRC errors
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
# the first detailed route leaves a few dozen DRCs (on the first server run:
# 39, some of them signal wires touching the VSS via stacks); more search-and-
# repair iterations clean them up
route_detail -incremental true -max_number_iterations 20
ws_reports routed
redirect -file $REPORT_ROOT/routed/check_routes.rpt {check_routes}
save_block
save_lib
puts "\[OK\] routed: $BLOCK/routed"
exit
