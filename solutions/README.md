# Solutions (instructors only)

- `rtl/neorv32_cpu_alu_cfu.vhd`: complete Module 4 CFU (ADD16, BSWAP32, SADD16).

Simulate it with `make sim-solution` (GHDL) or `make vcs CFU=solution`.

This folder, `docs/instructor_notes.md` and `golden/` are left out of the student release:

```bash
scripts/make_student_release.sh      # -> dist/NEORV32_Workshop_student.zip
```

If the GitHub repository is public, students can see this folder: keep the instructor repository private and publish the student release separately.
