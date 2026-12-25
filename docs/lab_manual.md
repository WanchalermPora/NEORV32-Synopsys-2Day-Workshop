# Student Lab Manual: NEORV32 CPU Core Design & ASIC Implementation

**2-day hands-on workshop** · Synopsys Fusion Compiler, Library Manager, VCS, Verdi · SAED 32nm EDK · NEORV32 v1.13.9

| | |
|---|---|
| Design | `neorv32_asic_top`: RV32IMC CPU + custom function unit, 2 KB IMEM (1× SRAM1RW512x32), 4 KB DMEM (4× SRAM1RW1024x8), 8-bit GPIO, UART |
| Clock | 50 MHz (20 ns) |
| Prerequisites | Basic VHDL or Verilog, Linux shell, what a flip-flop and a timing path are |
| Run everything from | the repository root (`NEORV32-Synopsys-2Day-Workshop/`) |

Each module lists **what you will learn**, **what to run**, **what you should see** (the checkpoint) and **questions** to answer in your notebook. If a step fails and you cannot fix it in 10 minutes, ask an assistant, then use the catch-up line for the next module (see **Catching up** at the end): every module starts from blocks that earlier steps saved, and the whole flow rebuilds in a few minutes.

---

## Day 1: RTL to gates

### Module 1: Workspace, SRAM library and elaboration (09:00–10:30)

**You will learn** how a VHDL design becomes a Fusion Compiler design library, and why hard SRAM macros need their own reference library.

1. Configure the site paths (once per account):
   ```bash
   cp config/site_template.tcl config/site.tcl
   # edit the paths with the instructor's values; check each with ls
   ```
2. Build the SRAM reference library from the EDK's LEF (layout) and .db (timing) views:
   ```bash
   make ndm
   ```
3. Create the design library and elaborate configuration A:
   ```bash
   make elab CONFIG=A
   ```

**Checkpoint**
- `logs/ndm.log` ends with `[OK] work/ndm/saed32_sram.ndm written` and lists both macros as found.
- `logs/elab_A.log` reports `SRAM macros found: 5` with one `SRAM1RW512x32` and four `SRAM1RW1024x8`, and ends with `[OK] elaborated`.
- `reports/config_A/elab_link.rpt` has no unresolved references.

**Questions**
1. Open `filelists/rtl_asic.f`. Which three upstream files were replaced, and by what? Why can NEORV32 swap its memories without editing `neorv32_top.vhd`? (Hint: look at how `neorv32_top` instantiates `neorv32_imem`.)
2. Every file is analysed into the library `neorv32`. What error would you get if it went into `WORK`?
3. The IMEM wrapper refuses byte writes (`rsp_err_o`). Why is that acceptable for instruction memory but not for data memory?

---

### Module 2: Core anatomy: fetch, decode, register file (10:45–12:15)

**You will learn** to connect RTL to the elaborated netlist, and how NEORV32's front end keeps the CPU fed.

```bash
fc_shell -gui
# in the fc_shell console:
open_lib work/neorv32_asic_top.nlib
open_block neorv32_asic_top_A/elaborated
# Schematic: select a cell in the Hierarchy browser, right-click > Schematic View
```

Read alongside the schematic:
- `third_party/neorv32/rtl/core/neorv32_cpu_frontend.vhd`: the **fetch engine** state machine (`S_RESTART`, `S_REQUEST`, `S_PENDING`), the two-entry **prefetch buffer**, and the **issue engine** that expands 16-bit compressed (RVC) instructions.
- `neorv32_cpu_control.vhd`: the **execute engine** (`S_DISPATCH`, `S_EXECUTE`, `S_ALU_WAIT`, `S_MEM_REQ`, …).
- `neorv32_cpu_regfile.vhd`: four implementation styles selected by `CPU_RF_ARCH_SEL`.

**Checkpoint**: you can show the instructor the hierarchical path of (a) the CFU instance, (b) the register file, and (c) the fetch state register.

**Questions**
1. When does the fetch engine go back to `S_RESTART`, and what event in the execute engine causes it?
2. Why does the prefetch buffer store 16-bit halves rather than 32-bit words?
3. With `CPU_RF_ARCH_SEL = 0`, how many flip-flops does the register file need for RV32I? For RV32E?

---

### Module 3: Execution unit and PPA trade-offs (13:15–15:00)

**You will learn** to run controlled experiments: change **one** thing, measure area, timing and power, and explain the difference.

| Config | Change against A | Generic |
|---|---|---|
| A | baseline: serial multiplier, flip-flop register file, RV32I | none |
| B | single-cycle-array multiplier | `CPU_FAST_MUL_EN=1` |
| C | 16-register RV32E | `RISCV_ISA_E=1` |
| D | latch-based register file | `CPU_RF_ARCH_SEL=3` |

```bash
make synth CONFIG=A
make elab CONFIG=B && make synth CONFIG=B
make elab CONFIG=C && make synth CONFIG=C
make elab CONFIG=D && make synth CONFIG=D
make ppa
```

**Checkpoint**: `reports/config_{A,B,C,D}/synthesis/` all exist. Fill in this table from `make ppa` (your numbers, not the instructor's):

| Config | Logic area (comb. + seq., µm²) | Worst reg→reg path | Slack (ns) | Total power |
|---|---|---|---|---|
| A | | | | |
| B | | | | |
| C | | | | |
| D | | | | |

Synthesis flattens most of the hierarchy (only the CPU keeps its own line in `area.rpt`), so compare logic area rather than looking for the register file or multiplier by name. The five SRAMs are the same in every configuration.

**Questions**
1. B: by how much did area grow, and where is the new critical path? Is it worth it at 50 MHz? At what clock would it start to matter?
2. C: RV32E halves the architectural registers. Did the register file area halve? Why might the total not drop by the same proportion?
3. D: the latch register file is smaller. What does static timing analysis have to do differently for latches (time borrowing)?
4. All configurations meet 50 MHz easily. Re-run A with `CLK_PERIOD` at 5 ns in the SDC: which path fails first?

---

### Module 4: Your own instruction: the custom function unit (15:15–17:00)

**You will learn** how a RISC-V custom instruction travels from C code to hardware, and how to prove it works.

The CFU receives every instruction with opcode `custom-0`. You implement:

| funct3 | Name | Result |
|---|---|---|
| `001` | BSWAP32 | `rs1` with its four bytes reversed (**done**: worked example) |
| `000` | ADD16 | `{rs1[31:16]+rs2[31:16], rs1[15:0]+rs2[15:0]}`, carries never cross bit 16 |
| `010` | SADD16 | like ADD16, signed and saturating (optional stretch goal) |

1. Read the worked example and the TODOs in `rtl/lab/neorv32_cpu_alu_cfu.vhd`. Do not change the entity.
2. Read how software calls it: `sw/cfu_test/main.c` (`cfu_add16()` emits an `.insn r` instruction).
3. Simulate. The firmware compares every CFU result with a C reference model:
   ```bash
   make vcs              # VCS + Verdi on the training server
   make sim              # or GHDL: identical files, free, works on your laptop
   ```
4. Open the waveform (`make vcs` then `verdi -ssf sim_vcs/wave.fsdb &`) and find one `ADD16`: `start_i`, `inst_i`, `rs1_i`, `rs2_i`, `result_o`, `valid_o` in `tb_neorv32_asic_top/dut/neorv32_inst/core_complex_gen(0)/core_complex_inst/cpu_inst/cpu_alu_inst/cpu_alu_cfu_enabled/cpu_alu_cfu_inst`.
5. Re-synthesise configuration A with your CFU (`make elab synth CONFIG=A`) and compare the logic area with your Module 3 run of A: the difference is what ADD16 cost.

**Checkpoint**: the console shows `RESULT: PASS (ADD16, BSWAP32, SB/SH)` and `TB RESULT: PASS`. Before you change anything, the skeleton prints `RESULT: FAIL`. That is expected.

**Questions**
1. Your CFU answers in the same cycle as `start_i`. Where does the CPU register the result? What does that do to the critical path?
2. What happens, cycle by cycle, if software issues `custom-0` with funct3 = `111`?
3. The firmware prints hardware vs software cycle counts for 64 ADD16 operations. Explain the ratio.

---

## Day 2: Gates to layout

### Module 5: SRAM macros in the design (09:00–10:30)

**You will learn** what a hard macro is to each tool: a behavioural model in simulation, a `.db` timing model in synthesis, a LEF abstract in place and route, a GDS layout at the end.

1. Compare the three views of `SRAM1RW1024x8`: `sim/models/saed32_sram_models.vhd`, the EDK `.lib`/`.db`, and the LEF (`MACRO SRAM1RW1024x8` section: size, pins, obstructions).
2. Read `rtl/asic/neorv32_dmem_saed32.vhd` and trace one byte store (`SB`) through to a single `WEB(i)`.
3. In fc_shell, report the macro timing arcs:
   ```tcl
   open_lib work/neorv32_asic_top.nlib
   open_block neorv32_asic_top_A/synthesized
   report_lib_cells -verbose [get_lib_cells */SRAM1RW1024x8]
   report_timing -to [get_pins -hier */A[0] -filter "full_name=~*sram*"] -max_paths 1
   ```

**Checkpoint**: you can state the macro size in µm, its clock-to-output delay, and its address setup time from the reports.

**Questions**
1. Why are all four DMEM macros clocked from `clk_i` directly, and what does CTS have to do about it?
2. The simulation model reads `imem.hex` at time 0. How would a real chip get its program into IMEM?

---

### Module 6: Timing constraints (10:45–12:15)

**You will learn** to read and complete an SDC, and to prove nothing is left unconstrained.

1. Read `constraints/neorv32_asic_top.sdc` line by line.
2. Find the library's capacitance unit. `OUTPUT_LOAD 0.05` in the SDC was written assuming the unit is pF (0.05 pF = 50 fF). Work out what 0.05 really means in this library:
   ```tcl
   open_lib work/neorv32_asic_top.nlib
   open_block neorv32_asic_top_A/synthesized
   report_units
   check_timing
   report_timing -from [all_inputs] -max_paths 3
   report_timing -to [all_outputs] -max_paths 3
   ```
3. If the load is not 50 fF, fix it. Change `set OUTPUT_LOAD` in `constraints/neorv32_asic_top.sdc` so it means 50 fF (later syntheses then use it), and apply it in this session: `source constraints/neorv32_asic_top.sdc` again (or `set_load <value> [all_outputs]`). Run `report_timing -to [all_outputs] -max_paths 3` again and compare the slack with step 2. Do not save the block.

**Checkpoint**: `check_timing` reports no unclocked registers and no unconstrained data inputs or outputs. The only warnings left are the 6 caused by the reset false path (5 × TCK-001 on the reset synchroniser's `RSTB` pins, 1 × TCK-012 on `rstn_i`). You can state the library's capacitance unit, your `OUTPUT_LOAD` now means 50 fF, and you can say how much the output-path slack changed after the fix.

**Questions**
1. Why is `clk_i` excluded from the input delay and driving cell?
2. `rstn_i` is a false path. Why is that safe here? (Read `neorv32_sys.vhd`.)
3. `set_clock_transition` is ignored after CTS. Why?

---

### Module 7: Floorplan and power network (13:15–15:00)

**You will learn** to size a die, place macros, and build a power grid that every cell and macro connects to.

```bash
make floorplan CONFIG=A
fc_shell -gui   # open_lib work/neorv32_asic_top.nlib ; open_block neorv32_asic_top_A/floorplan
```

**Checkpoint**
- `reports/config_A/floorplan/pg_connectivity.rpt`: no floating standard cells or macros.
- `reports/config_A/floorplan/pg_drc.rpt`: no violations.
- In the GUI: five fixed macros with keep-out halos, a power ring on M5/M6 and vertical M6 straps. No M1 rails yet: Module 8 adds them after placement.

**Questions**
1. The script uses 50 % utilisation. What happens to routing if you set 80 %? Try it on a copy.
2. Why do the macros connect to the mesh on M5/M6 rather than M1?
3. The power ring and straps are on M5/M6, yet signals may use M1–M7 (`set_ignored_layers`). How do signal wires get past the M6 straps, and why are the rails left until after placement?

---

### Module 8: Placement, clock tree, routing and checks (15:15–17:00)

**You will learn** the back-end steps, what each check proves, and what it does not.

```bash
make pnr CONFIG=A       # placed -> cts -> routed checkpoints
make finish CONFIG=A    # fillers, checks, Verilog/SPEF/SDF/GDS
```

**Checkpoint**
- `reports/config_A/routed/timing_setup.rpt` and `timing_hold.rpt`: no negative slack.
- `reports/config_A/cts/clock_qor.rpt`: note skew and latency.
- `reports/config_A/final/check_routes.rpt`: no opens or shorts. About 23 "off-grid" DRCs remain, all on M3 and below, and that is expected here: they are router track-grid reports at standard-cell pins that extra repair passes do not remove. A sign-off DRC run (IC Validator) would decide whether any matter.
- `reports/config_A/final/design_mismatch.rpt`: the same one library mismatch you have seen since Module 1. `finish` writes the GDS anyway (`-allow_design_mismatch`), because it does not change the layout.
- `reports/config_A/final/check_lvs.rpt`: no opens or shorts.
- `outputs/neorv32_asic_top_A.gds` exists. Open it in the GUI or a GDS viewer.

**Questions**
1. Compare setup WNS after synthesis, placement, CTS and routing. Which step changed it most, and why?
2. `check_lvs` here is a connectivity check inside Fusion Compiler. What would sign-off LVS with IC Validator check that this does not?
3. What is still missing before this GDS could go to a foundry? List at least four items.

---

## Catching up

Each lab needs only the steps before it. If you fall behind, or your earlier results are missing, run the line for the lab you want to start, then carry on with that lab as normal:

| To start | Run | Takes |
|---|---|---|
| Module 1 | fix `config/site.tcl`, then `make ndm elab CONFIG=A` | 10 s |
| Module 2 | `make ndm elab CONFIG=A` | 10 s |
| Module 3 | `make ndm elab synth CONFIG=A`, then `make elab synth CONFIG=B` (and `C`, `D`), then `make ppa` | 4 min |
| Module 4 | nothing: the simulation starts from `rtl/lab/neorv32_cpu_alu_cfu.vhd` | — |
| Modules 5 and 6 | `make ndm elab synth CONFIG=A` | 1 min |
| Module 7 | `make ndm elab synth floorplan CONFIG=A` | 1 min |
| Module 8 | `make ndm elab synth floorplan CONFIG=A`, then `make pnr finish CONFIG=A` | 5 min |

Times are for a quiet server; with the whole class running they can double. If one of these lines itself fails, your setup is broken (usually `config/site.tcl` or an edited script): check `git status` and ask an assistant. After catching up, still read the reports of the step you skipped.

## Reference

| Path | What it is |
|---|---|
| `rtl/top/neorv32_asic_top.vhd` | ASIC top level and its configuration generics |
| `rtl/asic/` | SAED32 SRAM replacements for NEORV32's IMEM and DMEM |
| `rtl/lab/neorv32_cpu_alu_cfu.vhd` | your CFU (Module 4) |
| `filelists/rtl_asic.f` | the one RTL file list used by every tool |
| `constraints/neorv32_asic_top.sdc` | timing constraints |
| `scripts/fc/`, `scripts/lm/` | Fusion Compiler / Library Manager flow |
| `scripts/sim/` | VCS and GHDL simulation |
| `sw/cfu_test/` | test firmware |
| `third_party/neorv32/` | NEORV32 v1.13.9, unmodified |
