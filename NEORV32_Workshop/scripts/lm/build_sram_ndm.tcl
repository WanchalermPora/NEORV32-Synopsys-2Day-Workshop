# =============================================================================
# NEORV32 Workshop - Module 1: build the SRAM macro NDM library (lm_shell)
# -----------------------------------------------------------------------------
#   lm_shell -f scripts/lm/build_sram_ndm.tcl | tee logs/build_sram_ndm.log
# Combines the SAED32 SRAM physical view (LEF) and timing view (.db, TT corner)
# into work/ndm/saed32_sram.ndm, the reference library fc_shell links against.
# Built in Module 1 because elaboration (Module 1) already needs the macros.
# =============================================================================

source ./config/site.tcl
foreach v {TECH_TF SRAM_LEF SRAM_DB_TT} {
  if {![file exists [set $v]]} { puts "Error: $v = '[set $v]' not found (edit config/site.tcl)"; exit 1 }
}

file mkdir [file dirname $SRAM_NDM]
file delete -force $SRAM_NDM

create_workspace -flow normal -technology $TECH_TF saed32_sram
read_lef $SRAM_LEF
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

check_workspace
commit_workspace -output $SRAM_NDM
puts "\[OK\] $SRAM_NDM written"
exit
