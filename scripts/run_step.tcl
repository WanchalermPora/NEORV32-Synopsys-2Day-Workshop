# =============================================================================
# NEORV32 Workshop - run one flow script in fc_shell / lm_shell, then exit
# -----------------------------------------------------------------------------
# Called by the Makefile, e.g.
#   fc_shell -x "set CONFIG A; set STEP scripts/fc/02_elaborate.tcl" -f scripts/run_step.tcl
# Without this wrapper the tool stays at its prompt after an error and make
# waits. Here any error ends the tool with exit code 1, so make stops.
# =============================================================================
if {![info exists STEP]} {
  puts "Error: STEP not set (run the flow through make, e.g. make elab CONFIG=A)"
  exit 1
}
if {[catch {source -echo -verbose $STEP} err]} {
  puts "\nError: $STEP stopped: $err"
  puts "See the messages above. Fix, then run the same make command again."
  exit 1
}
exit 0
