# =============================================================================
# NEORV32 Workshop - run one flow script in fc_shell / lm_shell, then exit
# -----------------------------------------------------------------------------
# Called by the Makefile, e.g.
#   fc_shell -x "set CONFIG A; set STEP scripts/fc/02_elaborate.tcl" -f scripts/run_step.tcl
# Without this wrapper the tool stays at its prompt after an error and make
# waits. Here any error ends the tool with exit code 1, so make stops.
#
# How the pieces fit together:
#   make elab CONFIG=A
#     -> fc_shell -x "set CONFIG A; set STEP scripts/fc/02_elaborate.tcl"
#                 -f scripts/run_step.tcl
#     -> this file sources scripts/fc/02_elaborate.tcl
#   The "-x" commands run first, so CONFIG and STEP already exist here.
# =============================================================================

# STEP exists only when the tool was started by make. A student who types
# "fc_shell -f scripts/run_step.tcl" by hand gets this message instead of a
# confusing error deep inside a flow script.
if {![info exists STEP]} {
  puts "Error: STEP not set (run the flow through make, e.g. make elab CONFIG=A)"
  exit 1
}

# source -echo -verbose prints every command of the flow script, and its
# result, into the log: students can match each log line to a script line.
# catch turns any Tcl error inside the script into a return value, instead of
# leaving the tool waiting at its prompt.
if {[catch {source -echo -verbose $STEP} err]} {
  puts "\nError: $STEP stopped: $err"
  puts "See the messages above. Fix, then run the same make command again."
  # exit code 1: make sees a failure and stops (pipefail in the Makefile)
  exit 1
}

# The flow scripts end with their own "exit"; this line is reached only if a
# script returns normally without one.
exit 0
