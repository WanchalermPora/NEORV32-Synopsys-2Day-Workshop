# NEORV32 CPU Core Design & ASIC Implementation: 2-Day Workshop

[![check](https://github.com/WanchalermPora/NEORV32-Synopsys-2Day-Workshop/actions/workflows/check.yml/badge.svg)](https://github.com/WanchalermPora/NEORV32-Synopsys-2Day-Workshop/actions/workflows/check.yml)

Hands-on course material: take the open-source [NEORV32](https://github.com/stnolting/neorv32) RISC-V processor from VHDL to a routed layout on the Synopsys SAED 32nm educational kit with Fusion Compiler, Library Manager, VCS and Verdi.

- **Day 1: RTL to gates.** Design library and elaboration, core anatomy, one-change-at-a-time PPA experiments, and a custom RISC-V instruction verified in simulation.
- **Day 2: Gates to layout.** SRAM macros, timing constraints, floorplan and power network, placement, clock tree, routing, checks and GDS export.

## Quick start

No licences needed for the RTL simulation:

```bash
sudo apt-get install ghdl gcc-riscv64-unknown-elf \
     picolibc-riscv64-unknown-elf tcl make python3
make check          # Tcl syntax, and the unfinished CFU skeleton must FAIL its test
                    # (instructors: with instructor/ cloned, also checks the solution PASSES)
make sim            # simulate YOUR custom function unit (rtl/lab/)
```

On the training server (Synopsys tools and the SAED32 EDK):

```bash
cp config/site_template.tcl config/site.tcl     # then edit the EDK paths
make ndm
make elab synth CONFIG=A
make vcs
make floorplan pnr finish CONFIG=A
```

Everything else is in [`docs/lab_manual.md`](docs/lab_manual.md).

## The design

`rtl/top/neorv32_asic_top.vhd`: a small NEORV32 SoC sized for a two-day flow.

| Block | Implementation |
|---|---|
| CPU | RV32IMC + Zicsr/Zicntr + Xcfu (custom function unit) |
| IMEM | 2 KB, 1× `SRAM1RW512x32`, CPU boots from address 0 |
| DMEM | 4 KB, 4× `SRAM1RW1024x8` (one per byte lane) |
| I/O | 8-bit GPIO, UART0 |
| Clock | 50 MHz |

The SRAM macros replace NEORV32's inferred memories through its swappable-memory design. The upstream sources in `third_party/neorv32/` are **unmodified**; the replacements live in `rtl/asic/` and are selected by `filelists/rtl_asic.f`.

## Repository layout

| Path | Content |
|---|---|
| `config/` | `site_template.tcl`: EDK paths (copy to `site.tcl`, never commit it) |
| `constraints/` | `neorv32_asic_top.sdc` |
| `docs/` | lab manual, lecture slides (PDF, no speaker notes) |
| `filelists/` | `rtl_asic.f`: one RTL list for Fusion Compiler, VCS and GHDL |
| `rtl/top/` | ASIC top level |
| `rtl/asic/` | SAED32 SRAM replacements for IMEM and DMEM |
| `rtl/lab/` | student custom function unit (Module 4) |
| `scripts/fc/` | Fusion Compiler flow, `02_elaborate` … `06_finish_export` |
| `scripts/lm/` | Library Manager: SRAM NDM |
| `scripts/sim/` | VCS and GHDL simulation |
| `sim/` | SRAM simulation models, testbench |
| `sw/cfu_test/` | test firmware (C) |
| `third_party/neorv32/` | NEORV32 v1.13.9 (BSD-3-Clause), unmodified |
| `.github/workflows/` | CI: `make check` on every push |

## Versions

See [`VERSIONS.md`](VERSIONS.md). NEORV32 is pinned to **v1.13.9**.

## Status

The RTL, firmware and testbench are verified in GHDL, and every Tcl script is checked for well-formed syntax. The full Synopsys flow completed on the training server on 22 Dec 2026, every step without errors; the router leaves about 23 off-grid DRCs, which the lab manual (Module 8) explains (see [`VERSIONS.md`](VERSIONS.md)); the reference logs and reports are kept in the private instructor repository.

A public `make check` cannot test a completed lab: the solution is in the instructor repository, so the public check only confirms that the unfinished skeleton fails as it should.

## Licences

- `third_party/neorv32/`: BSD-3-Clause, see `third_party/neorv32/LICENSE`.
- SAED32 EDK files are licensed to your institution and are **not** part of this repository.
- Workshop code (RTL, scripts, constraints, firmware, testbench, Makefile): BSD-3-Clause, see [`LICENSE`](LICENSE).
- Documents and slides (`docs/`, this README, `VERSIONS.md`): CC BY 4.0, see [`LICENSE-docs.md`](LICENSE-docs.md).
