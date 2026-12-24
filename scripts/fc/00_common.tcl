# =============================================================================
# NEORV32 Workshop - shared setup, sourced by every fc_shell script
# -----------------------------------------------------------------------------
# * reads config/site.tcl (EDK paths) and checks that every file exists
# * defines the run configuration (CONFIG = A|B|C|D) and its generics
# * defines helpers: ws_read_filelist, ws_setup_scenario, ws_reports
# Run all fc_shell scripts from the repository root, e.g.
#     make elab CONFIG=B     (runs it through scripts/run_step.tcl)
#
# Every procedure defined here starts with "ws_" (workshop), so students can
# tell our helpers from Fusion Compiler's own commands in the log.
# =============================================================================

# All paths below are built from the folder the tool was started in. make runs
# from the repository root, so WS_ROOT is the repository root.
set WS_ROOT [pwd]
if {![file exists $WS_ROOT/config/site.tcl]} {
  puts "Error: config/site.tcl not found. Copy config/site_template.tcl and edit it."
  exit 1
}
# site.tcl sets TECH_TF, STD_NDM, SRAM_LEF, TLUP_MAX, ... (paths into the EDK)
source $WS_ROOT/config/site.tcl

# One design library holds every block of every configuration and stage:
#   work/neorv32_asic_top.nlib
#     neorv32_asic_top_A/elaborated, .../synthesized, .../floorplan, ...
#     neorv32_asic_top_B/elaborated, .../synthesized
#     ...
# Files for other tools (netlists, SPEF, SDF, GDS) go to outputs/.
set DESIGN_NAME "neorv32_asic_top"
set WORK_DIR    "$WS_ROOT/work"
set LIB_NAME    "$WORK_DIR/${DESIGN_NAME}.nlib"
set OUT_DIR     "$WS_ROOT/outputs"
file mkdir $WORK_DIR $OUT_DIR

# ---- configuration under test (Module 3: one change at a time against A) -------
# CONFIG comes from make ("make synth CONFIG=B"). Each configuration sets ONE
# top-level generic of rtl/top/neorv32_asic_top.vhd. The values are 0/1
# integers because elaborate -parameters does not accept VHDL true/false.
if {![info exists CONFIG]} { set CONFIG "A" }
switch -- $CONFIG {
  A { set CONFIG_DESC "baseline: RV32IMC, serial multiplier, flip-flop register file"
      set CONFIG_PARAMS "" }
  B { set CONFIG_DESC "A + single-cycle-array multiplier (CPU_FAST_MUL_EN)"
      set CONFIG_PARAMS "CPU_FAST_MUL_EN=1" }
  C { set CONFIG_DESC "A + 16-register RV32E (RISCV_ISA_E)"
      set CONFIG_PARAMS "RISCV_ISA_E=1" }
  D { set CONFIG_DESC "A + latch-based register file (CPU_RF_ARCH_SEL=3)"
      set CONFIG_PARAMS "CPU_RF_ARCH_SEL=3" }
  default { puts "Error: CONFIG must be A, B, C or D (got '$CONFIG')"; exit 1 }
}
# Block name prefix for this configuration, e.g. neorv32_asic_top_B. Each
# stage adds a label: neorv32_asic_top_B/elaborated, .../synthesized, ...
set BLOCK "${DESIGN_NAME}_${CONFIG}"
# Text reports go to reports/config_<X>/<stage>/ (ws_reports below)
set REPORT_ROOT "$WS_ROOT/reports/config_${CONFIG}"
file mkdir $REPORT_ROOT
# This banner is the first thing to check in every log: right configuration?
puts "\n=== NEORV32 workshop: configuration $CONFIG - $CONFIG_DESC ===\n"

# Cores per student (HOST_CORES in site.tcl). More cores = faster runs, but
# the server is shared by the whole class.
set_host_options -max_cores $HOST_CORES

# ---- check site paths before anything else ----------------------------------------
# Usage: ws_require TECH_TF STD_NDM ...   (variable NAMES, not values)
# Stops with the variable name to fix, instead of a tool error much later.
proc ws_require {args} {
  set missing 0
  foreach v $args {
    # upvar #0: look the variable up in the global scope (where site.tcl set it)
    upvar #0 $v p
    if {![file exists $p]} { puts "Error: $v = '$p' does not exist (edit config/site.tcl)"; incr missing }
  }
  if {$missing} { exit 1 }
}

# ---- blocks in the design library -------------------------------------------------
# get_blocks alone only sees OPEN blocks; -all also finds blocks that are saved in
# the library but closed (e.g. one made by an earlier make step).
# The catch keeps the helper working on a tool release without -all.
proc ws_blocks {pattern} {
  if {[catch {get_blocks -quiet -all $pattern} c]} { set c [get_blocks -quiet $pattern] }
  return $c
}
# 1 if at least one block matches the pattern, else 0
proc ws_block_exists {pattern} { expr {[sizeof_collection [ws_blocks $pattern]] > 0} }
# delete matching blocks from the library (used to make reruns start clean)
proc ws_remove_block {pattern} {
  set c [ws_blocks $pattern]
  if {[sizeof_collection $c] > 0} { remove_blocks -force $c }
}

# ---- RTL file list: one source of truth for FC, VCS and GHDL ----------------------
# Reads filelists/rtl_asic.f: one path per line, relative to the repository
# root; empty lines and lines starting with # are skipped. Returns a Tcl list
# of absolute paths, in the file's order (= VHDL compile order).
proc ws_read_filelist {fl} {
  global WS_ROOT
  set files {}
  set fh [open "$WS_ROOT/$fl" r]
  while {[gets $fh line] >= 0} {
    set line [string trim $line]
    if {$line eq "" || [string index $line 0] eq "#"} { continue }
    lappend files "$WS_ROOT/$line"
  }
  close $fh
  return $files
}

# ---- one mode / one corner / one scenario (typical, 1.05 V, 25 C) -----------------
# The workshop uses the TT libraries only. Multi-corner analysis is an
# extension exercise (instructor notes).
# Vocabulary for students:
#   mode     = how the chip is used (here: "func", normal operation)
#   corner   = process/voltage/temperature + parasitics (here: "tt")
#   scenario = mode x corner; timing and power are analysed per scenario
# Called after every open_block, because each step works on a new copy.
proc ws_setup_scenario {} {
  global TLUP_MAX TLUP_MIN TLUP_MAP WS_ROOT
  # start from nothing, so a rerun never keeps a stale scenario
  remove_scenarios -all
  remove_modes -all
  remove_corners -all
  create_mode func
  create_corner tt
  create_scenario -name func@tt -mode func -corner tt
  current_scenario func@tt
  # TLU+ = tables of wire resistance and capacitance per layer, from the EDK.
  # Read once per library: the check avoids reading them twice.
  if {[sizeof_collection [get_parasitic_techs -quiet]] == 0} {
    read_parasitic_tech -tlup $TLUP_MAX -layermap $TLUP_MAP -name maxTLU
    read_parasitic_tech -tlup $TLUP_MIN -layermap $TLUP_MAP -name minTLU
  }
  # late (setup) uses maximum capacitance, early (hold) uses minimum: the
  # pessimistic choice for each check
  set_parasitic_parameters -late_spec maxTLU -early_spec minTLU -corners tt
  # the timing constraints of Module 6 apply to every stage
  source $WS_ROOT/constraints/neorv32_asic_top.sdc
  # analyse setup, hold, leakage and dynamic power, and the design rules
  # (max transition, max capacitance) in this scenario
  set_scenario_status func@tt -active true -setup true -hold true \
    -leakage_power true -dynamic_power true -max_transition true -max_capacitance true
}

# ---- standard report set --------------------------------------------------------
# Usage: ws_reports synthesis   -> reports/config_<X>/synthesis/*.rpt
# The same seven reports at every stage, so students can diff stage against
# stage (e.g. synthesis/qor.rpt against routed/qor.rpt).
proc ws_reports {stage} {
  global REPORT_ROOT
  set d "$REPORT_ROOT/$stage"
  file mkdir $d
  # summary: WNS/TNS for setup and hold, cell counts, area
  redirect -file $d/qor.rpt          {report_qor -summary}
  # the 10 worst setup (max delay) and hold (min delay) paths
  redirect -file $d/timing_setup.rpt {report_timing -delay_type max -max_paths 10 -nosplit}
  redirect -file $d/timing_hold.rpt  {report_timing -delay_type min -max_paths 10 -nosplit}
  # register-to-register paths only: reset recovery checks and input/output paths
  # (fixed 4 ns I/O delay) otherwise fill the top-10 and hide the CPU's own
  # critical path
  redirect -file $d/timing_setup_reg2reg.rpt {report_timing -delay_type max -max_paths 10 -nosplit -from [all_registers -clock_pins] -to [all_registers -data_pins]}
  # area per hierarchy level (combinational, sequential, black boxes = SRAMs)
  redirect -file $d/area.rpt         {report_area -hierarchy -nosplit}
  # internal, switching and leakage power (mostly SRAM leakage in this design)
  redirect -file $d/power.rpt        {report_power}
  puts "Reports written to $d"
}
