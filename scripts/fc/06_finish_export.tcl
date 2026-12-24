# =============================================================================
# NEORV32 Workshop - Module 8: fillers, design checks, export
# -----------------------------------------------------------------------------
#   make finish CONFIG=A     (runs it through scripts/run_step.tcl)
# Input : block <BLOCK>/routed
# Output: block <BLOCK>/final, outputs/<BLOCK>.{v,spef,sdf,gds},
#         reports/config_<CONFIG>/final/*.rpt
#
# What these checks are - and are not:
#   check_routes          router DRC/opens/shorts inside Fusion Compiler
#   check_lvs             connectivity check inside Fusion Compiler
#   check_pg_connectivity floating power/ground shapes and pins
# None of these is SIGN-OFF DRC/LVS. Sign-off needs IC Validator (or another
# sign-off verifier) on the merged GDS - not part of this 2-day course.
#
# outputs/*.gds contains SAED32 cell and SRAM layouts (licensed data): it stays
# on the server and is never copied out or committed.
# =============================================================================

source ./scripts/fc/00_common.tcl
# the layout files that write_gds merges in, and the layer map it needs
ws_require STD_GDS GDS_LAYER_MAP
# SRAM_GDS may list several files (one GDS per macro in some EDK releases)
foreach g $SRAM_GDS { if {![file exists $g]} { puts "Error: SRAM_GDS file '$g' does not exist (edit config/site.tcl)"; exit 1 } }

open_lib $LIB_NAME
copy_block -from $BLOCK/routed -to $BLOCK/final -force
open_block $BLOCK/final
ws_setup_scenario

# ---- filler cells, then reconnect power -----------------------------------------
# Fillers have no logic. They fill the empty space in every row, so that the
# n-well and the M1 power rails run unbroken from one end of a row to the
# other, as the manufacturing rules require. FILLER_CELLS (site.tcl) lists
# them from widest to narrowest.
create_stdcell_fillers -lib_cells [get_lib_cells */$FILLER_CELLS]
# join the new fillers' power pins to VDD/VSS
connect_pg_net -automatic

# ---- checks ---------------------------------------------------------------------
# golden run: check_routes 0 opens and 23 off-grid DRCs; check_lvs 0 shorts and
# 0 opens; check_pg_connectivity 0 floating objects
set d $REPORT_ROOT/final
file mkdir $d
redirect -file $d/check_routes.rpt          {check_routes}
redirect -file $d/check_lvs.rpt             {check_lvs -max_errors 0}
redirect -file $d/check_pg_connectivity.rpt {check_pg_connectivity}
# library mismatches: since Module 1 every run has said "Total 1 mismatches are
# found" (DMM-116); write_gds refuses to export while one is unrepaired
redirect -file $d/design_mismatch.rpt       {report_design_mismatch -verbose}
ws_reports final

# ---- export -----------------------------------------------------------------------
# netlist for simulation and STA: without power nets and without the fillers,
# which have no logic
write_verilog -exclude {pg_objects physical_only_cells} $OUT_DIR/${BLOCK}.v
# SPEF: resistance and capacitance of every routed net (for PrimeTime)
write_parasitics -format spef -output $OUT_DIR/${BLOCK}
# SDF: the delay of every cell and wire (for gate-level simulation)
write_sdf $OUT_DIR/${BLOCK}.sdf
# GDS with the standard-cell and SRAM layouts merged in.
# -allow_design_mismatch: the one library mismatch reported since Module 1 (see
# reports/.../final/design_mismatch.rpt) does not change the layout; without
# the option write_gds stops (GDS-035).
# Without -merge_files the GDS would hold only our wires and empty boxes where
# the cells and SRAMs are (about 47 MB with them).
write_gds -design $BLOCK/final -layer_map $GDS_LAYER_MAP -long_names \
  -allow_design_mismatch \
  -merge_files [concat [list $STD_GDS] $SRAM_GDS] $OUT_DIR/${BLOCK}.gds

save_block
save_lib
# the line students look for at the end of logs/finish_<CONFIG>.log
puts "\[OK\] finished: outputs/${BLOCK}.gds - now read the reports in $d"
exit
