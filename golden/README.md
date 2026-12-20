# Golden reference results

Results of the reference runs. Slides and answers quote these, never numbers from memory.

| Path | Content | Status |
|---|---|---|
| `sim/ghdl_solution_configA.log` | GHDL 4.1.0, solution CFU, configuration A: firmware console + `TB RESULT: PASS` | present |
| `logs/`, `reports/` | Fusion Compiler / Library Manager / VCS logs and reports of the first clean run | **add after first run** |

After the first clean run on the training server (see `docs/instructor_notes.md` §3):

```bash
mkdir -p golden/logs golden/reports
cp logs/*.log golden/logs/
cp -r reports/config_* golden/reports/
```

and record the tool versions in `VERSIONS.md`. Do not copy `work/` (`.nlib` databases contain licensed library data).
