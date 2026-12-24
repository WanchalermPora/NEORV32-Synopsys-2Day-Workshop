# =============================================================================
# NEORV32 Workshop - Module 7: floorplan, macro placement, power network
# -----------------------------------------------------------------------------
#   make floorplan CONFIG=A     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/synthesized
# Output: block <BLOCK>/floorplan, reports/config_<CONFIG>/floorplan/*.rpt
# Day 2 normally runs configuration A only.
#
# Order of work: routing layers -> die and core size -> I/O pins -> SRAM
# macros (placed and fixed) -> power nets -> power ring, straps and macro
# connections -> checks. The standard-cell rails come later (Module 8).
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME
# work on a copy of the synthesised block; synthesis results stay untouched
copy_block -from $BLOCK/synthesized -to $BLOCK/floorplan -force
open_block $BLOCK/floorplan
ws_setup_scenario

# ---- routing layers: M1-M7 for signals (the power grid uses M5/M6 too) ------------
# Preferred direction per metal layer, alternating so that wires on adjacent
# layers cross at right angles. The SAED32 tech file sets none, which is why
# earlier logs show NEX-001 / DMM-115 warnings.
set_attribute [get_layers {M1 M3 M5 M7 M9}] routing_direction horizontal
set_attribute [get_layers {M2 M4 M6 M8}]    routing_direction vertical
# the top redistribution layer has no preferred direction in the tech file; give
# it one, or every later step reports a mismatch (DMM-116) and write_gds refuses
catch {set_attribute [get_layers MRDL] routing_direction vertical}
# signals may use M1 to M7 only; M8 and M9 stay free
set_ignored_layers -max_routing_layer M7

# ---- die and core: square, 50 % utilisation, 10 um ring space ---------------
# 50 % (not 70 %) because five SRAM macros take a large share of a small core.
#   -core_utilization 0.50  cell + macro area = half the core area
#   -shape R -side_ratio    rectangle, width : height = 1 : 1 (a square)
#   -core_offset {10}       10 um between the core and the die edge, room
#                           for the power ring
# The log shows the result: "Core utilization ratio = 50.05%"
initialize_floorplan -core_utilization 0.50 -shape R -side_ratio {1 1} -core_offset {10}

# ---- pins on all four sides ------------------------------------------------
# the tool spreads the I/O pins (clk_i, rstn_i, gpio, uart) round the die edge
place_pins -self

# ---- SRAM macros: placed by the tool, then fixed, with a keep-out halo -----
set macros [get_cells -hierarchical -filter "design_type==macro"]
puts "Placing [sizeof_collection $macros] SRAM macros"
# hard keep-out: no standard cell within 5 um of a macro on any side; leaves
# room for pin access and power connections
create_keepout_margin -type hard -outer {5 5 5 5} $macros
# coarse placement of everything; we keep only the macro positions
create_placement -floorplan
# fixed = no later step may move them
set_fixed_objects $macros

# create_placement also dropped the standard cells roughly into the core, only
# to guide the macro placer; they are not on the rows. Unplace them, so that the
# power-network checks below are not flooded with shorts from cells lying across
# the grid. Module 8 (compile_fusion) places the cells properly on the rows.
set std_cells [get_flat_cells -filter "design_type==lib_cell"]
set_attribute $std_cells physical_status unplaced
puts "Unplaced [sizeof_collection $std_cells] standard cells (Module 8 places them on the rows)"

# ---- power network ----------------------------------------------------------
# VDD and VSS nets (created only if the netlist does not have them yet)
if {[sizeof_collection [get_nets -quiet VDD]] == 0} { create_net -power VDD }
if {[sizeof_collection [get_nets -quiet VSS]] == 0} { create_net -ground VSS }
# logical connection: every power pin of every cell and macro joins VDD or VSS
# (the wires that carry the current are built below and in Module 8)
connect_pg_net -automatic

# Power grid: a ring on M5 (horizontal) / M6 (vertical) around the core, and
# vertical M6 straps across it, as in the SAED32 kit's reference flows
# (references/orca: straps on M5/M6, 3.04-6.08 um wide, pitch up to 30.4 um).
# No horizontal M5 straps inside the core: the via stacks that join the M6
# straps to the M1 rails (Module 8) pass through M5, and wherever an M5 strap
# lay across them they shorted to it (25,000 PG DRC errors). The M1 rails are
# the horizontal part of the grid. A grid on M7/M8 did not work at all: every
# stacked via down to M1 was dropped. Signals still route on M1-M7.
#
# Each piece is built the same way in Fusion Compiler:
#   create_pg_..._pattern  = WHAT to draw (layers, widths, spacing)
#   set_pg_strategy        = WHERE and for which nets
#   compile_pg             = draw it
# core ring on M5/M6
#   4 um wide wires, 1 um apart; VDD and VSS each get one ring
create_pg_ring_pattern core_ring -horizontal_layer M5 -vertical_layer M6 \
  -horizontal_width 4 -vertical_width 4 -horizontal_spacing 1 -vertical_spacing 1
set_pg_strategy s_ring -core -pattern {{name: core_ring} {nets: {VDD VSS}} {offset: {2 2}}}

# vertical M6 straps over the core, VDD and VSS alternating, every 15.2 um
#   width 3.04 um; pitch 30.4 um between two straps of the same net;
#   "interleaving" puts the other net half way between
#   -extension stop: outermost_ring  = each strap runs out to the ring
create_pg_mesh_pattern core_mesh -layers { \
  {{vertical_layer: M6} {width: 3.04} {spacing: interleaving} {pitch: 30.4}} }
set_pg_strategy s_mesh -core -pattern {{name: core_mesh} {nets: {VDD VSS}}} \
  -extension {{stop: outermost_ring}}

# SRAM power pins to the mesh
#   scattered_pin: the macro's power pins are spread over its area; each one is
#   joined up to the grid on M5/M6
create_pg_macro_conn_pattern macro_pat -pin_conn_type scattered_pin -layers {M5 M6}
set_pg_strategy s_macro -macros $macros -pattern {{name: macro_pat} {nets: {VDD VSS}}}

# ring, mesh and SRAM connections (default vias where they cross)
compile_pg -strategies {s_ring s_mesh s_macro}

# The M1 standard-cell rails are NOT built here. compile_pg keeps a rail-to-strap
# via only where the rail is connected to something: on empty rows (no cells
# placed yet) it removes every one as "dangling" and the rails float. The rails
# are therefore built in Module 8, right after placement (05_place_cts_route.tcl).
# The SAED32 reference flow solves the same problem by filling the rows with
# filler cells before preroute_standard_cells.

# ---- checks -------------------------------------------------------------------
# expected (golden run): 0 floating wires and macros, "No errors found." in
# pg_drc.rpt, five macros with their origins in macros.rpt
file mkdir $REPORT_ROOT/floorplan
redirect -file $REPORT_ROOT/floorplan/pg_connectivity.rpt {check_pg_connectivity}
redirect -file $REPORT_ROOT/floorplan/pg_drc.rpt          {check_pg_drc}
redirect -file $REPORT_ROOT/floorplan/macros.rpt {
  foreach_in_collection m $macros {
    puts "[get_object_name $m]  [get_attribute $m ref_name]  origin=[get_attribute $m origin]"
  }
}

save_block
save_lib
# the line students look for at the end of logs/floorplan_<CONFIG>.log
puts "\[OK\] floorplan and power network: $BLOCK/floorplan"
exit
