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
create_pg_vias -nets {VDD VSS} -from_layers M6 -to_layers M1 -drc no_check -tag rail_stack
# Each stack has a landing pad on M2-M5 as wide as the 3 um strap. The router did
# not keep clear of all of them: on the first server runs it left 18 signal-to-
# VSS shorts on M3/M4 exactly at these stacks, and extra repair passes did not
# remove them. A routing blockage over every pad makes them hard obstacles.
set stack_vias [get_vias -quiet -filter "tag==rail_stack"]
if {[sizeof_collection $stack_vias] == 0} {
  set stack_vias [get_vias -quiet -filter "net.name==VDD || net.name==VSS"]
}
set seen [dict create]
foreach_in_collection v $stack_vias {
  lassign [get_attribute $v bbox] ll ur
  set box [list [list [expr {[lindex $ll 0]-0.05}] [expr {[lindex $ll 1]-0.05}]] \
                [list [expr {[lindex $ur 0]+0.05}] [expr {[lindex $ur 1]+0.05}]]]
  if {[dict exists $seen $box]} continue
  dict set seen $box 1
  create_routing_blockage -layers {M2 M3 M4 M5} -boundary $box -name_prefix pg_stack
}
puts "Routing blockages over [dict size $seen] PG via stacks (M2-M5)"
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
