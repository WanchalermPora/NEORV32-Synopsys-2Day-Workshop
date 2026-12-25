# Versions

| Component | Version | Notes |
|---|---|---|
| NEORV32 | **v1.13.9**, commit `f462f142824ee2f31bfaaa174073801bc013a29b` (tagged 6 Dec 2026) | `third_party/neorv32/`, unmodified |
| GHDL | 4.1.0 (Ubuntu 24.04 package) | used to verify RTL, firmware and testbench |
| RISC-V GCC | 13.2.0 (`gcc-riscv64-unknown-elf` + picolibc, Ubuntu 24.04) | firmware build in CI |
| RISC-V GCC (training server) | xPack `riscv-none-elf-gcc` 13.4.0-1, in `~/tools`, `RISCV_PREFIX=riscv-none-elf-` | without a compiler, `sw/cfu_test/imem_prebuilt.hex` is used |
| Synopsys Fusion Compiler | X-2025.06-SP3 | |
| Synopsys Library Manager | X-2025.06-SP3 | |
| Synopsys VCS / Verdi | X-2025.06-SP2 | |
| SAED 32nm EDK | `SAED32_EDK` (1P9M: `saed32nm_1p9m.tf`, RVT standard cells, `SRAM1RW512x32` + `SRAM1RW1024x8`) | path set in `config/site.tcl`, never committed |
| Server OS | Red Hat Enterprise Linux 8.10 (Ootpa), kernel 4.18.0-553 | training server esidcad3; csh/tcsh login shell |

Verified: full regression on the training server, 22 Dec 2026 (all steps of configuration A, synthesis of B/C/D, VCS), every step without errors. The router leaves about 23 off-grid DRCs (lab manual, Module 8). That run used the SDC as shipped, with `OUTPUT_LOAD 0.05` (the Module 6 exercise). Reference results are in the instructor repository's `golden/`.

Freeze these for the life of a course run. Review NEORV32 once a year, not per release: upstream changes interfaces between patch releases.
