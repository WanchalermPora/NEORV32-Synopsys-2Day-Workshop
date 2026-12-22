# =============================================================================
# NEORV32 Workshop - Module 7: floorplan, macro placement, power network
# -----------------------------------------------------------------------------
#   make floorplan CONFIG=A     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/synthesized
# Output: block <BLOCK>/floorplan, reports/config_<CONFIG>/floorplan/*.rpt
# Day 2 normally runs configuration A only.
# =============================================================================

source ./scripts/fc/00_common.tcl

open_lib $LIB_NAME
copy_block -from $BLOCK/synthesized -to $BLOCK/floorplan -force
open_block $BLOCK/floorplan
ws_setup_scenario

# ---- routing layers: M1-M7 for signals (the power grid uses M5/M6 too) ------------
set_attribute [get_layers {M1 M3 M5 M7 M9}] routing_direction horizontal
set_attribute [get_layers {M2 M4 M6 M8}]    routing_direction vertical
# the top redistribution layer has no preferred direction in the tech file; give
# it one, or every later step reports a mismatch (DMM-116) and write_gds refuses
catch {set_attribute [get_layers MRDL] routing_direction vertical}
set_ignored_layers -max_routing_layer M7

# ---- die and core: square, 50 % utilisation, 10 um ring space ---------------
# 50 % (not 70 %) because five SRAM macros take a large share of a small core.
initialize_floorplan -core_utilization 0.50 -shape R -side_ratio {1 1} -core_offset {10}

# ---- pins on all four sides ------------------------------------------------
place_pins -self

# ---- SRAM macros: placed by the tool, then fixed, with a keep-out halo -----
set macros [get_cells -hierarchical -filter "design_type==macro"]
puts "Placing [sizeof_collection $macros] SRAM macros"
create_keepout_margin -type hard -outer {5 5 5 5} $macros
create_placement -floorplan
set_fixed_objects $macros

# create_placement also dropped the standard cells roughly into the core, only
# to guide the macro placer; they are not on the rows. Unplace them, so that the
# power-network checks below are not flooded with shorts from cells lying across
# the grid. Module 8 (compile_fusion) places the cells properly on the rows.
set std_cells [get_flat_cells -filter "design_type==lib_cell"]
set_attribute $std_cells physical_status unplaced
puts "Unplaced [sizeof_collection $std_cells] standard cells (Module 8 places them on the rows)"

# ---- power network ----------------------------------------------------------
if {[sizeof_collection [get_nets -quiet VDD]] == 0} { create_net -power VDD }
if {[sizeof_collection [get_nets -quiet VSS]] == 0} { create_net -ground VSS }
connect_pg_net -automatic

# Power grid: a ring on M5 (horizontal) / M6 (vertical) around the core, and
# vertical M6 straps across it, as in the SAED32 kit's reference flows
# (references/orca: straps on M5/M6, 3.04-6.08 um wide, pitch up to 30.4 um).
# No horizontal M5 straps inside the core: the via stacks that join the M6
# straps to the M1 rails (Module 8) pass through M5, and wherever an M5 strap
# lay across them they shorted to it (25,000 PG DRC errors). The M1 rails are
# the horizontal part of the grid. A grid on M7/M8 did not work at all: every
# stacked via down to M1 was dropped. Signals still route on M1-M7.
# core ring on M5/M6
create_pg_ring_pattern core_ring -horizontal_layer M5 -vertical_layer M6 \
  -horizontal_width 4 -vertical_width 4 -horizontal_spacing 1 -vertical_spacing 1
set_pg_strategy s_ring -core -pattern {{name: core_ring} {nets: {VDD VSS}} {offset: {2 2}}}

# vertical M6 straps over the core, VDD and VSS alternating, every 15.2 um
create_pg_mesh_pattern core_mesh -layers { \
  {{vertical_layer: M6} {width: 3.04} {spacing: interleaving} {pitch: 30.4}} }
set_pg_strategy s_mesh -core -pattern {{name: core_mesh} {nets: {VDD VSS}}} \
  -extension {{stop: outermost_ring}}

# SRAM power pins to the mesh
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
puts "\[OK\] floorplan and power network: $BLOCK/floorplan"
exit
