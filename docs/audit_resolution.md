# Audit Resolution

How each finding of the courseware audit (20 Dec 2026) is handled in this repository. "Verified" means checked in GHDL here; "first run" means it must be confirmed on the Synopsys tools (see `instructor_notes.md` §3).

## Lab blockers

| # | Finding | Resolution | Status |
|---|---|---|---|
| B1 | 10-file source list cannot elaborate | `filelists/rtl_asic.f` generated from upstream's `file_list_core.f` (54 files) | Verified |
| B2 | `.vhdl` names don't exist upstream | Real v1.13.9 files vendored unmodified in `third_party/neorv32/` | Verified |
| B3 | CFU entity matches no release | CFU uses the exact v1.13.9 entity; skeleton + solution | Verified |
| B4 | Script name mismatch | One numbered script set; Makefile targets; manual uses the same names | Done |
| B5 | Day 1 needs the SRAM NDM built on Day 2 | NDM built in Module 1 (`make ndm`); path from `site.tcl` | First run |
| B6 | `create_lib` collision; reports overwritten | Library created once; one block and one report folder per config | First run |
| B7 | No way to switch configs | `CONFIG=A|B|C|D` → generics via `elaborate -parameters` | First run |
| B8 | Invalid `compile_fusion -to_stage` | `compile_fusion -to logic_opto`, `-from initial_place -to final_opto`, `clock_opt`, `route_auto`, `route_opt` | First run |
| B9 | No TLU+/MCMM | `ws_setup_scenario`: TLU+ max/min, one mode/corner/scenario | First run |
| B10 | No power network | Ring, mesh, rails, macro connections, PG checks (Module 7) | First run |
| B11 | Wrong macro names; one macro placed | Macros found by attribute, placed by `create_placement -floorplan`, fixed, halos | First run |
| B12 | Empty IMEM, nothing to run | Firmware → `imem.hex` → IMEM SRAM model preload; CPU boots from IMEM | Verified |
| B13 | No testbench; FSDB not set up | VHDL testbench with PASS/FAIL; VCS script with UCLI FSDB dump; identical GHDL flow | Verified (GHDL) / first run (VCS) |
| B14 | Two tech files | One `TECH_TF` for lm_shell and fc_shell | First run |

## Technical accuracy

| Finding | Resolution |
|---|---|
| Config A vs B confounded | A baseline; B, C, D each change one generic |
| FAST_MUL needs M extension | M always enabled in the top level |
| "−35 % register file" | Removed; students measure it (Module 3 table) |
| "DSP"/"Booth" multiplier | Called a single-cycle-array multiplier; no Booth claim |
| SRAM ignores byte enables | DMEM 4× 1024x8 with per-lane WEB; tested by firmware (SB/SH) |
| SRAM1RW1024x32 may not exist | Uses SRAM1RW512x32 and SRAM1RW1024x8; `build_sram_ndm.tcl` checks both exist |
| `bus_resp_t` | Not referenced; manual cites real files |
| CFU decode incomplete | Checks opcode and funct7; unknown → illegal instruction |
| `hdlin_auto_save_templates` explanation | Removed |
| `create_schematic` | Manual uses GUI schematic view |
| `check_lvs` called sign-off | Scripts, manual and notes say what each check is and is not |
| No GDS written | `write_gds` with merged std-cell and SRAM GDS |
| `set_load` unit | Made an explicit Module 6 task |
| Pre-placement SDF | Removed from synthesis export |
| "All corners" | One TT scenario stated; multi-corner listed as extension |
| Invented results on slides | Lecture outline: numbers only from `golden/` |
| CentOS EOL | Noted in `VERSIONS.md` |

## Manual vs deck inconsistencies

All 12 resolved by having one source per item: one file list, one script set, one SDC, one wrapper per memory, and file names used verbatim in the manual. The slide deck is to be rebuilt from `docs/lecture_outline.md`.

## Instructional design

| Finding | Resolution |
|---|---|
| No objectives, prerequisites | Every module: "You will learn", prerequisites in header |
| No verification lab | Module 4 simulates firmware on the CPU in VCS/GHDL |
| Solution printed in student manual | Skeleton with TODOs in `rtl/lab/`; solution in `solutions/` |
| Module 1 ran full synthesis | Module 1 = NDM + elaboration only |
| No checkpoints / recovery | Checkpoint per module; saved blocks per stage; recovery table |
| No troubleshooting / assessment | `instructor_notes.md` §4–6 |
| Server capacity unstated | Formula in `instructor_notes.md` §2 |
| Synopsys branding | Course no longer presented as a Synopsys course; tools named factually |
