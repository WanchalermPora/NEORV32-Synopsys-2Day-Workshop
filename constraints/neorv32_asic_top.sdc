# =============================================================================
# NEORV32 Workshop - timing constraints for neorv32_asic_top (Module 6)
# -----------------------------------------------------------------------------
# 50 MHz system clock. CLOCK_FREQUENCY in rtl/top/neorv32_asic_top.vhd must
# match the period below (the UART baud-rate divider is computed from it).
#
# Units: time in ns. Capacitance and load are in the LIBRARY's units, which
# this file does not set. Module 6, task 2: find the unit with
#     report_units          (or: report_lib -units / the .lib header)
# and check that OUTPUT_LOAD below really means 50 fF.
# =============================================================================

set CLK_PERIOD   20.0   ;# ns -> 50 MHz
set IO_DELAY      4.0   ;# ns, 20 % of the period for the outside world
set OUTPUT_LOAD   0.05  ;# 50 fF IF the library unit is pF - see note above

# ---- clock --------------------------------------------------------------------
create_clock -name clk -period $CLK_PERIOD [get_ports clk_i]
set_clock_uncertainty -setup 0.30 [get_clocks clk]
set_clock_uncertainty -hold  0.10 [get_clocks clk]
set_clock_transition 0.15 [get_clocks clk]   ;# ideal clock only; ignored after CTS

# ---- inputs and outputs ------------------------------------------------------------
set data_inputs [remove_from_collection [all_inputs] [get_ports {clk_i rstn_i}]]
set_input_delay  $IO_DELAY -clock clk $data_inputs
set_output_delay $IO_DELAY -clock clk [all_outputs]
set_driving_cell -lib_cell NBUFFX2_RVT $data_inputs
set_load $OUTPUT_LOAD [all_outputs]

# ---- reset ------------------------------------------------------------------------
# rstn_i is asynchronous at the pin. NEORV32 synchronises reset internally
# (neorv32_sys.vhd), so only the path into that synchroniser is ignored.
set_false_path -from [get_ports rstn_i]

# ---- asynchronous inputs -------------------------------------------------------------
# GPIO inputs and UART RX are sampled through synchronisers inside NEORV32;
# the input delay above keeps them constrained for check_timing (Module 6
# asks: would set_false_path be better here, and what would it hide?)
