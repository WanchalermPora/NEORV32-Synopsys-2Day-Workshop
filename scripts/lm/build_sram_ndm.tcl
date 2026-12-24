# =============================================================================
# NEORV32 Workshop - Module 1: build the SRAM macro NDM library (lm_shell)
# -----------------------------------------------------------------------------
#   make ndm     (runs it through scripts/run_step.tcl)
# Combines the SAED32 SRAM physical view (LEF) and timing view (.db, TT corner)
# into work/ndm/saed32_sram.ndm, the reference library fc_shell links against.
# Built in Module 1 because elaboration (Module 1) already needs the macros.
#
# Why students build this one and not the standard-cell library: the EDK ships
# the standard cells as a ready NDM, but the SRAMs only as LEF + .db files.
# Fusion Compiler links only against NDM reference libraries.
# =============================================================================

# EDK paths: TECH_TF, SRAM_LEF, SRAM_DB_TT and the output path SRAM_NDM
source ./config/site.tcl
# stop at once, naming the variable, if an input file is missing
foreach v {TECH_TF SRAM_LEF SRAM_DB_TT} {
  if {![file exists [set $v]]} { puts "Error: $v = '[set $v]' not found (edit config/site.tcl)"; exit 1 }
}

# work/ndm/ may not exist yet; an old library is removed so reruns start clean
file mkdir [file dirname $SRAM_NDM]
file delete -force $SRAM_NDM

# A workspace is Library Manager's scratch area for building one library.
# The technology file (layers, units, design rules) must be the same one the
# design library uses in 02_elaborate.tcl.
create_workspace -flow normal -technology $TECH_TF saed32_sram
# physical view: macro size, pin shapes and layers, routing blockages
# (prints some LEFR-055 warnings about LEF attributes: harmless)
read_lef $SRAM_LEF
# timing view: timing arcs, setup/hold, clock-to-output, power, at TT 1.05 V 25 C
read_db  $SRAM_DB_TT

# Keep only what we need? No: the whole SAED32 SRAM set is small. Report the two
# macros the design uses so a wrong EDK version is caught here, not in Module 5.
foreach m {SRAM1RW512x32 SRAM1RW1024x8} {
  if {[sizeof_collection [get_lib_cells -quiet */$m]] == 0} {
    puts "Error: macro $m not found in $SRAM_LEF / $SRAM_DB_TT"
    exit 1
  }
  puts "Found macro $m"
}

# check_workspace: every cell needs a physical AND a timing view that agree
# (same pins). commit_workspace writes the finished NDM to disk.
check_workspace
commit_workspace -output $SRAM_NDM
# the line students look for at the end of logs/ndm.log
puts "\[OK\] $SRAM_NDM written"
exit
