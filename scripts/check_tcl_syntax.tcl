#!/usr/bin/env tclsh
# =============================================================================
# Structural check of the workshop's Tcl scripts with plain tclsh (no EDA
# tools needed): balanced braces/brackets/quotes in every command. Catches the
# kind of slip that otherwise only shows up in class. Used by CI.
#   tclsh scripts/check_tcl_syntax.tcl scripts/fc/*.tcl scripts/lm/*.tcl config/*.tcl constraints/*.sdc
# =============================================================================
set bad 0
foreach f $argv {
  set fh [open $f r]
  set src [read $fh]
  close $fh
  set cmd ""
  set lineno 0
  set start 0
  foreach line [split $src "\n"] {
    incr lineno
    if {$cmd eq ""} { set start $lineno }
    append cmd $line "\n"
    if {[info complete $cmd]} { set cmd "" }
  }
  if {$cmd ne ""} {
    puts "FAIL $f: command starting at line $start is never closed"
    incr bad
  } else {
    puts "ok   $f"
  }
}
exit [expr {$bad ? 1 : 0}]
