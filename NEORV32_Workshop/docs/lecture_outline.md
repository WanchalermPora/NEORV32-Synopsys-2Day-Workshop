# Lecture Outline and Speaker Notes

Source for the slide deck: about 40 teaching slides plus lab-intro slides. Build the deck from this outline. Every number on a slide must come from `golden/` (reports of the reference run), labelled with the configuration and tool version. Do not use numbers from memory or from older decks.

Deck rules: body text 18 pt minimum, code 14 pt minimum; a light theme for projectors; speaker notes on every slide; one idea per slide.

## Day 1

**0. Opening (3 slides)**
1. Title, dates, venue, instructors.
2. What you will have by Friday 17:00: a routed layout of a RISC-V SoC that runs your own instruction. Show the GDS screenshot from `golden/`.
3. Map of the two days: RTL → gates → layout, eight modules.

**M1. Design libraries and elaboration (5 slides)**
1. The Synopsys data model: technology file, reference libraries (NDM), design library (`.nlib`), blocks.
2. Views of a cell: timing (`.db`), physical (LEF), layout (GDS), simulation model.
3. VHDL libraries: why all of NEORV32 goes into `neorv32`; compile order from `filelists/rtl_asic.f`.
4. Swappable memories: component instantiation lets `rtl/asic/` replace IMEM/DMEM without editing NEORV32.
5. Lab intro + checkpoint: `SRAM macros found: 5`.

*Notes:* stress one file list for every tool; that is how scripts stop drifting apart.

**M2. Core anatomy (6 slides)**
1. NEORV32 block diagram (from the NEORV32 datasheet; credit it).
2. Front end: fetch engine `S_RESTART → S_REQUEST → S_PENDING`, prefetch buffer, issue engine.
3. RVC expansion: 16-bit instruction in, 32-bit instruction out, and why halves are buffered.
4. Execute engine states; what causes a front-end restart.
5. Register file styles (`CPU_RF_ARCH_SEL` 0–3) and what each becomes in standard cells.
6. Lab intro: find three paths in the schematic.

**M3. PPA experiments (6 slides)**
1. Area, timing, power: what each report measures, and where to look.
2. The experimental method: one change per run against A.
3. Serial vs single-cycle-array multiplier: 32 cycles vs a few, at what area.
4. RV32I vs RV32E; flip-flop vs latch register file (time borrowing).
5. Results table **from golden/**, with the config and tool version on the slide.
6. Lab intro: fill in the table with your own numbers.

**M4. Custom function unit (6 slides)**
1. RISC-V custom opcodes; R-type fields; `.insn r` in GCC.
2. The CFU contract in v1.13.9: `start_i`, `inst_i`, `valid_o`; same-cycle results; timeout → illegal instruction.
3. ADD16 and BSWAP32: datapath drawing.
4. Verification: C reference model in firmware, GPIO signature, testbench PASS/FAIL.
5. Reading the waveform in Verdi: one ADD16 from issue to write-back.
6. Lab intro + the 3.6× speed-up the reference run measured (from `golden/`).

## Day 2

**M5. Hard macros (4 slides)**
1. What a hard macro is to each tool (sim model, `.db`, LEF, GDS).
2. SAED32 SRAM pins: CE as a clock, active-low CSB/WEB/OEB.
3. Byte lanes: why DMEM is 4× 1024x8; why IMEM refuses byte writes.
4. Lab intro.

**M6. Timing constraints (5 slides)**
1. Clock, uncertainty, ideal transition vs propagated clock.
2. I/O budgets: input/output delay, driving cell, load (and its unit).
3. Reset and asynchronous inputs: false paths vs synchronisers.
4. `check_timing`: what "unconstrained" means.
5. Lab intro.

**M7. Floorplan and power (5 slides)**
1. Utilisation, aspect ratio, core offset.
2. Macro placement and keep-out halos.
3. Power network: ring, mesh, rails, macro pins; why M8/M9.
4. PG checks.
5. Lab intro.

**M8. Place, CTS, route, checks (6 slides)**
1. Placement and optimisation stages.
2. Clock tree synthesis: skew, latency, clock pins of macros.
3. Global → track → detail routing; post-route optimisation.
4. What `check_routes` / `check_lvs` prove, and what sign-off (IC Validator, PrimeTime) adds.
5. What is still missing before tape-out (IO ring, sign-off DRC/LVS, antenna, fill, multi-corner STA, ESD).
6. Final layout from `golden/`; wrap-up and next steps.
