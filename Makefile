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

CONFIG ?= A
CFU    ?= lab
FC_SHELL ?= fc_shell
LM_SHELL ?= lm_shell

.PHONY: help fw sim sim-solution check tcl-check vcs ndm elab synth ppa floorplan pnr finish clean distclean
help:
	@sed -n '2,22p' Makefile

fw:
	$(MAKE) -C sw/cfu_test

sim:
	scripts/sim/run_ghdl.sh --cfu lab

sim-solution:
	scripts/sim/run_ghdl.sh --cfu solution

tcl-check:
	tclsh scripts/check_tcl_syntax.tcl scripts/fc/*.tcl scripts/lm/*.tcl config/site_template.tcl constraints/*.sdc

check: tcl-check
	@if [ -f instructor/solutions/rtl/neorv32_cpu_alu_cfu.vhd ]; then \
	  scripts/sim/run_ghdl.sh --cfu solution && \
	  scripts/sim/run_ghdl.sh --cfu solution -gCPU_FAST_MUL_EN=true && \
	  scripts/sim/run_ghdl.sh --cfu solution -gCPU_RF_ARCH_SEL=3; \
	else \
	  echo "instructor/ not present: skipping solution simulations"; \
	fi
	scripts/sim/run_ghdl.sh --cfu lab --expect-fail

vcs:
	scripts/sim/run_vcs.sh --cfu $(CFU)

logs:
	mkdir -p logs

ndm: | logs
	$(LM_SHELL) -f scripts/lm/build_sram_ndm.tcl 2>&1 | tee logs/ndm.log

elab: | logs
	$(FC_SHELL) -x "set CONFIG $(CONFIG)" -f scripts/fc/02_elaborate.tcl 2>&1 | tee logs/elab_$(CONFIG).log

synth: | logs
	$(FC_SHELL) -x "set CONFIG $(CONFIG)" -f scripts/fc/03_synthesis.tcl 2>&1 | tee logs/synth_$(CONFIG).log

ppa:
	scripts/compare_ppa.sh A B C D

floorplan: | logs
	$(FC_SHELL) -x "set CONFIG $(CONFIG)" -f scripts/fc/04_floorplan_power.tcl 2>&1 | tee logs/floorplan_$(CONFIG).log

pnr: | logs
	$(FC_SHELL) -x "set CONFIG $(CONFIG)" -f scripts/fc/05_place_cts_route.tcl 2>&1 | tee logs/pnr_$(CONFIG).log

finish: | logs
	$(FC_SHELL) -x "set CONFIG $(CONFIG)" -f scripts/fc/06_finish_export.tcl 2>&1 | tee logs/finish_$(CONFIG).log

clean:
	rm -rf sim_ghdl sim_vcs logs
	$(MAKE) -C sw/cfu_test clean

distclean: clean
	rm -rf work outputs reports
