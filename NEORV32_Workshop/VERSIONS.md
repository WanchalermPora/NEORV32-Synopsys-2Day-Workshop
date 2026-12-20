# Versions

| Component | Version | Notes |
|---|---|---|
| NEORV32 | **v1.13.9**, commit `f462f142824ee2f31bfaaa174073801bc013a29b` (tagged 6 Dec 2026) | `third_party/neorv32/`, unmodified |
| GHDL | 4.1.0 (Ubuntu 24.04 package) | used to verify RTL, firmware and testbench |
| RISC-V GCC | 13.2.0 (`gcc-riscv64-unknown-elf` + picolibc, Ubuntu 24.04) | firmware build; xPack `riscv-none-elf` also supported |
| Synopsys Fusion Compiler | _fill in after first run_ | |
| Synopsys Library Manager | _fill in after first run_ | |
| Synopsys VCS / Verdi | _fill in after first run_ | |
| SAED 32nm EDK | _fill in after first run_ | must contain `SRAM1RW512x32` and `SRAM1RW1024x8` |
| Server OS | _fill in_ | CentOS 7 is end-of-life (30 Jun 2024); prefer RHEL/Rocky 8 or 9 |

Freeze these for the life of a course run. Review NEORV32 once a year, not per release: upstream changes interfaces between patch releases.
