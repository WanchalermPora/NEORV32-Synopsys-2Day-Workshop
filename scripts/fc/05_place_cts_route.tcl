# =============================================================================
# NEORV32 Workshop - Module 8: placement, clock tree, routing
# -----------------------------------------------------------------------------
#   make pnr CONFIG=A     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/floorplan
# Output: blocks <BLOCK>/placed, <BLOCK>/cts, <BLOCK>/routed (checkpoints:
#         if one step fails in class, start the next from the saved block)
#
# About 3 minutes on the training server with 2 cores. Each of the three
# parts copies the previous block, works on the copy and saves it.
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME

# ---- placement + optimisation ---------------------------------------------------
copy_block -from $BLOCK/floorplan -to $BLOCK/placed -force
open_block $BLOCK/placed
ws_setup_scenario
# Continues the compile_fusion flow where synthesis stopped: place the cells
# on the rows, legalise (no overlaps), then optimise timing with real wire
# lengths. Most of the run time is here.
compile_fusion -from initial_place -to final_opto

# ---- standard-cell power rails on M1 (Module 7 built the ring and M5/M6 mesh) --
# 1. the rails: one M1 wire along every row edge (0.06 um, SAED32's rail width)
# The loop removes rail settings left by an earlier run of this script, so a
# rerun starts clean (catch: nothing to remove on the first run).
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
# One rule per via layer: r12 = M1-M2 vias, r23 = M2-M3, ... r56 = M5-M6.
foreach {rule code} {r12 VIA12SQ_C r23 VIA23SQ_C r34 VIA34SQ_C r45 VIA45SQ_C r56 VIA56SQ_C} {
  catch {remove_pg_via_master_rules $rule}
  set_pg_via_master_rule $rule -contact_code $code -via_array_dimension {2 1}
}
# -drc no_check: build every stack; check_pg_drc below checks the result
create_pg_vias -nets {VDD VSS} -from_layers M6 -to_layers M1 -drc no_check \
  -via_masters {r12 r23 r34 r45 r56}
# 3. remove the short rail pieces that no strap crosses (beside the SRAMs and
#    at the core edge): no cell sits on them, they only show up as "floating"
# check_pg_connectivity returns the floating objects; the filter keeps only
# wire shapes. Wrapped in catch: if a tool release returns something else,
# the pieces stay, and they are harmless.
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
# clock_opt builds buffered clock trees from clk_i to every flip-flop and every
# SRAM CE pin, balances their latency, then re-optimises timing (setup and
# hold) with the real, propagated clock instead of the ideal one.
clock_opt
file mkdir $REPORT_ROOT/cts
# sinks, levels, latency, skew (golden: 2,427 sinks, 7 levels, 0.18 ns skew)
redirect -file $REPORT_ROOT/cts/clock_qor.rpt {report_clock_qor}
ws_reports cts
save_block

# ---- routing + post-route optimisation -------------------------------------------
copy_block -from $BLOCK/cts -to $BLOCK/routed -force
open_block $BLOCK/routed
ws_setup_scenario
# route_auto: global routing, track assignment and detailed routing of every
# signal and clock net. route_opt: fixes timing with the real wire parasitics.
route_auto
route_opt
# the first detailed route leaves a few dozen DRCs (on the first server run:
# 39, some of them signal wires touching the VSS via stacks); more search-and-
# repair iterations clean them up
route_detail -incremental true -max_number_iterations 20
ws_reports routed
# router DRCs, opens, shorts (golden: 0 opens, 23 off-grid DRCs on M3 and below)
redirect -file $REPORT_ROOT/routed/check_routes.rpt {check_routes}
save_block
save_lib
# the line students look for at the end of logs/pnr_<CONFIG>.log
puts "\[OK\] routed: $BLOCK/routed"
exit
