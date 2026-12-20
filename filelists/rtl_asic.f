# ============================================================================
# RTL file list for the NEORV32 workshop ASIC (single source of truth).
# Used by Fusion Compiler (scripts/fc/02_elaborate.tcl), VCS (scripts/sim/run_vcs.sh)
# and GHDL (scripts/sim/run_ghdl.sh). Paths are relative to the repository root.
# Every file goes into the VHDL library 'neorv32'. Order = compile order.
#
# Derived from third_party/neorv32/rtl/file_list_core.f (NEORV32 v1.13.9) with:
#   neorv32_imem.vhd, neorv32_imem_image.vhd -> rtl/asic/neorv32_imem_saed32.vhd
#   neorv32_dmem.vhd                         -> rtl/asic/neorv32_dmem_saed32.vhd
#   neorv32_cpu_alu_cfu.vhd                  -> rtl/lab/neorv32_cpu_alu_cfu.vhd
# and the ASIC top level appended. Regenerate with scripts/gen_filelist.sh.
# ============================================================================
third_party/neorv32/rtl/core/neorv32_package.vhd
third_party/neorv32/rtl/core/neorv32_sys.vhd
third_party/neorv32/rtl/core/neorv32_prim.vhd
third_party/neorv32/rtl/core/neorv32_cpu_decompressor.vhd
third_party/neorv32/rtl/core/neorv32_cpu_frontend.vhd
third_party/neorv32/rtl/core/neorv32_cpu_control.vhd
third_party/neorv32/rtl/core/neorv32_cpu_hwtrig.vhd
third_party/neorv32/rtl/core/neorv32_cpu_counters.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_shifter.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_muldiv.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_bitmanip.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_fpu.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_cond.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu_crypto.vhd
third_party/neorv32/rtl/core/neorv32_cpu_alu.vhd
third_party/neorv32/rtl/core/neorv32_cpu_lsu.vhd
third_party/neorv32/rtl/core/neorv32_cpu_pmp.vhd
third_party/neorv32/rtl/core/neorv32_cpu_trace.vhd
third_party/neorv32/rtl/core/neorv32_cpu.vhd
third_party/neorv32/rtl/core/neorv32_cache.vhd
third_party/neorv32/rtl/core/neorv32_bus.vhd
third_party/neorv32/rtl/core/neorv32_core_complex.vhd
third_party/neorv32/rtl/core/neorv32_dma.vhd
third_party/neorv32/rtl/core/neorv32_smc.vhd
third_party/neorv32/rtl/core/neorv32_xbus.vhd
third_party/neorv32/rtl/core/neorv32_sdi.vhd
third_party/neorv32/rtl/core/neorv32_gpio.vhd
third_party/neorv32/rtl/core/neorv32_wdt.vhd
third_party/neorv32/rtl/core/neorv32_clint.vhd
third_party/neorv32/rtl/core/neorv32_uart.vhd
third_party/neorv32/rtl/core/neorv32_spi.vhd
third_party/neorv32/rtl/core/neorv32_twi.vhd
third_party/neorv32/rtl/core/neorv32_twd.vhd
third_party/neorv32/rtl/core/neorv32_pwm.vhd
third_party/neorv32/rtl/core/neorv32_trng.vhd
third_party/neorv32/rtl/core/neorv32_neoled.vhd
third_party/neorv32/rtl/core/neorv32_gptmr.vhd
third_party/neorv32/rtl/core/neorv32_onewire.vhd
third_party/neorv32/rtl/core/neorv32_slink.vhd
third_party/neorv32/rtl/core/neorv32_tracebuf.vhd
third_party/neorv32/rtl/core/neorv32_sysinfo.vhd
third_party/neorv32/rtl/core/neorv32_debug_dtm.vhd
third_party/neorv32/rtl/core/neorv32_debug_auth.vhd
third_party/neorv32/rtl/core/neorv32_debug_dm.vhd
third_party/neorv32/rtl/core/neorv32_top.vhd
rtl/lab/neorv32_cpu_alu_cfu.vhd
third_party/neorv32/rtl/core/neorv32_cpu_regfile.vhd
third_party/neorv32/rtl/core/neorv32_cache_ram.vhd
rtl/asic/neorv32_imem_saed32.vhd
rtl/asic/neorv32_dmem_saed32.vhd
third_party/neorv32/rtl/core/neorv32_bootrom_image.vhd
third_party/neorv32/rtl/core/neorv32_bootrom.vhd
third_party/neorv32/rtl/core/neorv32_cfs.vhd
rtl/top/neorv32_asic_top.vhd
