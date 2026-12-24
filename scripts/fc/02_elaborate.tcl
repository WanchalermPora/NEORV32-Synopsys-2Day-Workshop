# =============================================================================
# NEORV32 Workshop - Module 1: create the design library and elaborate the RTL
# -----------------------------------------------------------------------------
#   make elab CONFIG=A     (runs it through scripts/run_step.tcl)
# Output: block ${DESIGN_NAME}_<CONFIG>/elaborated in work/neorv32_asic_top.nlib
#
# Elaboration = read the VHDL, apply this configuration's generic, build the
# design as generic logic (not yet standard cells) and link it to the
# reference libraries. The SRAM macros appear as five black boxes.
# =============================================================================

# paths, CONFIG, helpers (scripts/fc/00_common.tcl)
source ./scripts/fc/00_common.tcl
# SRAM_NDM is made by "make ndm": that step must have run first
ws_require TECH_TF STD_NDM SRAM_NDM TLUP_MAX TLUP_MIN TLUP_MAP

# The library holds one block per configuration. Create it once; later runs
# (other configurations) open it, so earlier results are kept.
# -ref_libs: the libraries the design is built from (standard cells + SRAMs)
if {![file exists $LIB_NAME]} {
  create_lib $LIB_NAME -technology $TECH_TF -ref_libs [list $STD_NDM $SRAM_NDM]
} else {
  open_lib $LIB_NAME
}
# elaborate always creates a block named after the top; clear leftovers
ws_remove_block $BLOCK/elaborated
foreach_in_collection b [ws_blocks ${DESIGN_NAME}*] {
  # unlabelled blocks (no "/") are leftovers of earlier elaborate runs
  if {![string match */* [get_object_name $b]]} { remove_blocks -force $b }
}

# ---- analyse: all NEORV32 files belong to the VHDL library 'neorv32' --------
# VHDL-2008 is accepted by default (no hdlin variable needed in Fusion Compiler)
# The file list is the same one GHDL and VCS use (filelists/rtl_asic.f): it
# replaces upstream IMEM, DMEM and CFU with rtl/asic/ and rtl/lab/ files.
set rtl [ws_read_filelist filelists/rtl_asic.f]
puts "Analysing [llength $rtl] VHDL files into library neorv32"
# In Fusion Compiler -hdl_library is the VHDL library; -library would be the .nlib
analyze -format vhdl -hdl_library neorv32 $rtl

# ---- elaborate with this configuration's generics ---------------------------
# CONFIG_PARAMS comes from 00_common.tcl: "" for A, e.g. "CPU_FAST_MUL_EN=1" for B
if {$CONFIG_PARAMS eq ""} {
  elaborate $DESIGN_NAME -hdl_library neorv32
} else {
  elaborate $DESIGN_NAME -hdl_library neorv32 -parameters $CONFIG_PARAMS
}
# With generics, elaborate names the design after them, e.g.
# neorv32_asic_top_CPU_RF_ARCH_SEL3, so take the name from the current block.
# The two regsub lines turn "lib:name.design" into plain "name".
set elab_name [get_object_name [current_block]]
regsub {^.*:} $elab_name {} elab_name
regsub {\.design$} $elab_name {} elab_name
puts "Elaborated design: $elab_name"
# set_top_module also links the design against the reference libraries
set_top_module $elab_name

# ---- quick health checks ----------------------------------------------------
# link report: must list no unresolved references (a missing macro would show)
redirect -file $REPORT_ROOT/elab_link.rpt {link_block}
# the five SRAM instances are the only cells of type "macro" in the design
set macros [get_cells -hierarchical -filter "design_type==macro" -quiet]
puts "SRAM macros found: [sizeof_collection $macros] (expected 5: 1x SRAM1RW512x32, 4x SRAM1RW1024x8)"
foreach_in_collection m $macros { puts "  [get_object_name $m] : [get_attribute $m ref_name]" }

# keep one elaborated block per configuration
save_block -as $BLOCK/elaborated
# the working block named after the top is no longer needed
close_blocks -force $elab_name
ws_remove_block $elab_name
save_lib
# the line students look for at the end of logs/elab_<CONFIG>.log
puts "\[OK\] elaborated: $BLOCK/elaborated"
exit
