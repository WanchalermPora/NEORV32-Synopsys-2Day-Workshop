# Instructor Notes

Not for students. Keep this file and `solutions/` out of the student release (`scripts/make_student_release.sh`).

## 1. Status of this package

| Part | Status |
|---|---|
| RTL (`rtl/`, NEORV32 v1.13.9) | **Verified**: analyses, elaborates and synthesises (GHDL synth) for configurations A, B, C, D, with 5 SRAM black boxes |
| SRAM wrappers + firmware + testbench | **Verified** in GHDL 4.1: firmware boots from the IMEM macro, all CFU tests and DMEM byte-store tests pass; configurations A, B, D run the firmware |
| Student skeleton | **Verified** to fail the test until TODO 1/2 are done |
| Tcl scripts | Structure-checked with tclsh only. **Not yet run in Fusion Compiler / Library Manager.** |
| VCS/Verdi script | **Not yet run.** Uses the same files as the verified GHDL flow |
| SAED32 paths and macro names | **Not yet checked** against your EDK release |

Do the first-run checklist (section 3) on the training server before the course, and commit the logs and reports to `golden/`.

## 2. Timetable and time budget

| Slot | Day 1 | Day 2 |
|---|---|---|
| 09:00–10:30 | M1 Workspace, NDM, elaboration (30 min talk / 60 min lab) | M5 SRAM macros (30 / 60) |
| 10:45–12:15 | M2 Core anatomy (40 / 50) | M6 SDC (30 / 60) |
| 12:15–13:15 | Lunch | Lunch |
| 13:15–15:00 | M3 PPA trade-offs (25 / 80) | M7 Floorplan + power (30 / 75) |
| 15:15–17:00 | M4 CFU + simulation (25 / 80) | M8 Place, CTS, route, checks (25 / 80) |

Measure runtimes in the first run and adjust. M3 runs 4 elaborations + 4 syntheses; M8 runs placement, CTS, routing and export in one sitting. If either exceeds 50 min at 2 cores, start the runs before the talk.

**Class size.** Each student uses 2 cores (`HOST_CORES` in `config/site.tcl`) and one licence of each tool while a job runs. Maximum class = min(total cores ÷ 2, Fusion Compiler licences, VCS licences). Write the number on the flyer.

## 3. First-run checklist (before the course)

Run as a normal student account, from a fresh clone:

```bash
cp config/site_template.tcl config/site.tcl && vi config/site.tcl
make check          # GHDL: must pass on the server too, if GHDL is installed
make ndm
make elab CONFIG=A && make synth CONFIG=A
for c in B C D; do make elab CONFIG=$c && make synth CONFIG=$c; done
make ppa
make vcs CFU=solution
make floorplan CONFIG=A && make pnr CONFIG=A && make finish CONFIG=A
```

Commands whose options vary between tool releases. Confirm each in the first run (`man <command>` in fc_shell):

| Script | Command / option to confirm |
|---|---|
| `lm/build_sram_ndm.tcl` | `create_workspace -flow normal -technology`, `read_lef`, `read_db`, `commit_workspace -output` |
| `fc/02_elaborate.tcl` | `analyze -library neorv32`, `elaborate -library neorv32 -parameters "CPU_FAST_MUL_EN=true"` (VHDL generic override syntax), `hdlin_vhdl_std 2008` |
| `fc/00_common.tcl` | `read_parasitic_tech -layermap`, `set_parasitic_parameters -corners` |
| `fc/04_floorplan_power.tcl` | `create_placement -floorplan`, `create_keepout_margin -type hard`, PG pattern syntax, macro PG pin names on the SAED32 SRAMs |
| `fc/06_finish_export.tcl` | `write_gds -merge_files`, layer map file name, filler cell names |
| `sim/run_vcs.sh` | `vhdlan -vhdl08 -work neorv32`, FSDB dumping via UCLI (`fsdbDumpvars`) needs Verdi set up in the environment |
| `config/site.tcl` | every path, TLU+ file names, `SRAM1RW512x32` and `SRAM1RW1024x8` present in the EDK |

Fix anything that fails, re-run, and commit the logs (`logs/`) and reports (`reports/`) of the clean run to `golden/` with the tool versions in `VERSIONS.md`. Slide numbers then come from `golden/`, not from memory.

## 4. Checkpoints for students who fall behind

Every module starts from a saved block. After the first run, copy `work/neorv32_asic_top.nlib` to a read-only shared location, e.g. `/shared/neorv32_ws/golden.nlib`. A student who is stuck copies it into `work/` and continues:

| Starting module | Needs block |
|---|---|
| M2, M3 (configs B–D) | `neorv32_asic_top_A/elaborated` |
| M4 re-synthesis | `neorv32_asic_top_A/elaborated` (with their CFU: re-run `make elab`) |
| M5, M6 | `neorv32_asic_top_A/synthesized` |
| M7 | `neorv32_asic_top_A/synthesized` |
| M8 | `neorv32_asic_top_A/floorplan`, or `/placed`, `/cts` |

Do not commit `.nlib` databases to Git: they contain licensed library data.

## 5. Module notes and answers

**M1**: Common failures: wrong `site.tcl` path (the scripts stop with the variable name); SRAM macro missing in an older EDK (`build_sram_ndm.tcl` checks both names). Answer to Q1: NEORV32 instantiates IMEM/DMEM/register file/CFU as *components*, so whichever entity of that name is analysed is used.

**M2**: Fetch FSM is in `neorv32_cpu_frontend.vhd` (`S_RESTART/S_REQUEST/S_PENDING`); it restarts on a branch/jump/trap redirect from the execute engine. Prefetch buffer holds 16-bit halves so compressed instructions can straddle word boundaries. Register file: 32 × 32 = 1024 bits (x0 hard-wired, so 31 × 32 for RV32I); RV32E 15 × 32.

**M3**: One change per configuration is the point. Students should see B largest (array multiplier), C smaller register file, D smaller register file area with latches. At 50 MHz all close easily; the 5 ns exercise exposes the real critical paths. Numbers vary with tool version: always quote `golden/`.

**M4**: Skeleton passes BSWAP32 and the SB/SH test and fails ADD16. A common bug is one 32-bit add (carry crosses bit 16): vectors 2 and 3 catch it. SADD16 is optional; `REQUIRE_STRETCH=true` on the testbench makes it mandatory.

**M5**: SRAM CE is a clock pin: CTS balances it with the flip-flop clock pins. The program would be loaded on silicon by a boot ROM + bootloader, the on-chip debugger (JTAG), or by fusing IMEM as ROM. All are out of scope here.

**M6**: The capacitance unit question is deliberate. The SDC states 0.05 assuming pF.

**M7/M8**: Be precise with students: `check_routes` and `check_lvs` in Fusion Compiler are not sign-off. Sign-off DRC/LVS uses IC Validator on the merged GDS; antenna, density/fill, ESD/IO ring, seal ring and multi-corner sign-off STA are also missing before tape-out.

## 6. Assessment

- Lab sign-off: instructor checks each module's checkpoint (tick sheet).
- Module 3 table and Module 4 `TB RESULT: PASS` log are handed in.
- Optional 10-question quiz at the end of each day (questions are in each module).

## 7. Extensions

- Multi-corner: add SS/FF libraries and scenarios in `ws_setup_scenario`.
- Gate-level simulation: VCS with `outputs/*_syn.v` or the routed netlist + SDF, the SAED32 standard-cell Verilog models, and the EDK's SRAM Verilog models in place of `sim/models/`.
- Sign-off: IC Validator DRC/LVS on `outputs/*.gds`, PrimeTime STA with `outputs/*.spef`.
