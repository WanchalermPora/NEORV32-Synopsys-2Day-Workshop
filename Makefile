# =============================================================================
# NEORV32 Workshop - top-level Makefile (run from the repository root)
# -----------------------------------------------------------------------------
#  Simulation (free tools, runs anywhere)
#    make sim              GHDL: your CFU (rtl/lab) + firmware, PASS/FAIL
#    make sim-solution     GHDL: instructor solution (needs instructor/)
#    make check            CI: Tcl well-formed, untouched skeleton must FAIL,
#                          solution must PASS (when instructor/ is present)
#  Synopsys flow (training server; needs config/site.tcl)
#    make vcs [CFU=solution]          Module 4: VCS + Verdi
#    make ndm                         Module 1: SRAM NDM (lm_shell)
#    make elab  CONFIG=A              Module 1: create library + elaborate
#    make synth CONFIG=A              Module 3: synthesis (run A, B, C, D)
#    make ppa                         Module 3: compare configurations
#    make floorplan CONFIG=A          Module 7: floorplan + power
#    make pnr CONFIG=A                Module 8: place, CTS, route
#    make finish CONFIG=A             Module 8: fillers, checks, GDS
#  Housekeeping
#    make fw | clean | distclean
# =============================================================================

# Defaults; override on the command line, e.g.  make synth CONFIG=B
#   CONFIG = A|B|C|D  configuration under test (Module 3; scripts/fc/00_common.tcl)
#   CFU    = lab|solution  which CFU file make vcs simulates (solution needs instructor/)
#   FC_SHELL, LM_SHELL  tool commands (change only if the tools have other names)
CONFIG ?= A
CFU    ?= lab
FC_SHELL ?= fc_shell
LM_SHELL ?= lm_shell

# bash + pipefail: a failing tool stops make even though its output goes through tee
# (without pipefail the exit code of the pipe would be tee's, which is always 0)
SHELL := /bin/bash
# $(call RUN_TOOL,tool,script,log): run one flow script, exit the tool on any error
#   -x "..."  Tcl run first: sets CONFIG and STEP for scripts/run_step.tcl
#   -f ...    the wrapper that sources STEP and exits 1 on any error
#   | tee     output on the screen AND in the log file
RUN_TOOL = set -o pipefail; $(1) -x "set CONFIG $(CONFIG); set STEP $(2)" -f scripts/run_step.tcl 2>&1 | tee $(3)

# none of these targets is a file: always run them when asked
.PHONY: help fw fw-prebuilt sim sim-solution check tcl-check vcs ndm elab synth ppa floorplan pnr finish clean distclean
# make help prints the header of this file
help:
	@sed -n '2,22p' Makefile

# build the test firmware (needs a RISC-V GCC; see sw/cfu_test/Makefile)
fw:
	$(MAKE) -C sw/cfu_test

# refresh the committed firmware image (for servers without a RISC-V GCC)
fw-prebuilt: fw
	cp sw/cfu_test/imem.hex sw/cfu_test/imem_prebuilt.hex

# Module 4 with GHDL (free): student CFU, or the instructor solution
sim:
	scripts/sim/run_ghdl.sh --cfu lab

sim-solution:
	scripts/sim/run_ghdl.sh --cfu solution

# every Tcl/SDC file must parse (balanced braces etc.); no EDA tool needed
tcl-check:
	tclsh scripts/check_tcl_syntax.tcl scripts/run_step.tcl scripts/fc/*.tcl scripts/lm/*.tcl config/site_template.tcl constraints/*.sdc

# The CI check (GitHub Actions runs it on every push):
#   1. Tcl syntax
#   2. if instructor/ is present: the solution passes in configs A, B and D
#      (C, RV32E, cannot run the RV32I firmware)
#   3. the untouched student skeleton must FAIL (proves the test catches it)
#   4. the committed firmware image matches a fresh build
check: tcl-check
	@if [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ]; then \
	  scripts/sim/run_ghdl.sh --cfu solution && \
	  scripts/sim/run_ghdl.sh --cfu solution -gCPU_FAST_MUL_EN=1 && \
	  scripts/sim/run_ghdl.sh --cfu solution -gCPU_RF_ARCH_SEL=3; \
	else \
	  echo "instructor/ not present: skipping solution simulations"; \
	fi
	scripts/sim/run_ghdl.sh --cfu lab --expect-fail
	@if [ ! -f sw/cfu_test/imem.hex ]; then echo "firmware: no RISC-V GCC build here, the simulation used the committed imem_prebuilt.hex"; \
	elif cmp -s sw/cfu_test/imem.hex sw/cfu_test/imem_prebuilt.hex; then echo "firmware: committed imem_prebuilt.hex matches the build"; \
	else echo "Warning: sw/cfu_test/imem_prebuilt.hex differs from this build (other compiler version, or main.c changed: then run make fw-prebuilt)"; fi

# Module 4 on the server: VCS + FSDB waveforms for Verdi
vcs:
	scripts/sim/run_vcs.sh --cfu $(CFU)

# "| logs" below = make sure logs/ exists first (order-only prerequisite)
logs:
	mkdir -p logs

# ---- Synopsys flow: one target per step; each writes logs/<step>_<CONFIG>.log ----
# Module 1: SRAM reference library (lm_shell)
ndm: | logs
	$(call RUN_TOOL,$(LM_SHELL),scripts/lm/build_sram_ndm.tcl,logs/ndm.log)

# Module 1: design library + elaboration of CONFIG
elab: | logs
	$(call RUN_TOOL,$(FC_SHELL),scripts/fc/02_elaborate.tcl,logs/elab_$(CONFIG).log)

# Module 3: synthesis of CONFIG (needs make elab with the same CONFIG)
synth: | logs
	$(call RUN_TOOL,$(FC_SHELL),scripts/fc/03_synthesis.tcl,logs/synth_$(CONFIG).log)

# Module 3: compare the synthesis reports of all four configurations
ppa:
	scripts/compare_ppa.sh A B C D

# Module 7: floorplan and power grid (needs make synth)
floorplan: | logs
	$(call RUN_TOOL,$(FC_SHELL),scripts/fc/04_floorplan_power.tcl,logs/floorplan_$(CONFIG).log)

# Module 8: placement, M1 rails, clock tree, routing (needs make floorplan)
pnr: | logs
	$(call RUN_TOOL,$(FC_SHELL),scripts/fc/05_place_cts_route.tcl,logs/pnr_$(CONFIG).log)

# Module 8: fillers, checks, Verilog/SPEF/SDF/GDS (needs make pnr)
finish: | logs
	$(call RUN_TOOL,$(FC_SHELL),scripts/fc/06_finish_export.tcl,logs/finish_$(CONFIG).log)

# clean: simulation output and logs only; the design library (work/) stays
clean:
	rm -rf sim_ghdl sim_vcs logs
	$(MAKE) -C sw/cfu_test clean

# distclean: everything the flow made, including work/, reports/, outputs/.
# Keeps config/site.tcl and instructor/.
distclean: clean
	rm -rf work outputs reports HDL_LIBRARIES *.svf *.ems fc_command.log fc_output.txt lm_command.log lm_output.txt
