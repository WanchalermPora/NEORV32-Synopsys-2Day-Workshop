# Vendored NEORV32

- Upstream: https://github.com/stnolting/neorv32
- Version: **v1.13.9**, commit `f462f142824ee2f31bfaaa174073801bc013a29b`
- Licence: BSD-3-Clause (`LICENSE`, must stay with these files)

Contents, copied unmodified:

| Path | From upstream |
|---|---|
| `rtl/core/` | `rtl/core/` (all files) |
| `rtl/file_list_core.f` | `rtl/file_list_core.f` |
| `sw/common/` | crt0, linker script, build rules |
| `sw/lib/` | driver library |
| `sw/image_gen/` | image generator source |

**Do not edit these files.** Workshop changes live in `rtl/asic/`, `rtl/lab/` and `rtl/top/`, and are selected by `filelists/rtl_asic.f`.

## Updating to a newer release

```bash
git clone --depth 1 --branch vX.Y.Z https://github.com/stnolting/neorv32 /tmp/neorv32
rm -rf third_party/neorv32/rtl third_party/neorv32/sw
mkdir -p third_party/neorv32/rtl third_party/neorv32/sw
cp -r /tmp/neorv32/rtl/core /tmp/neorv32/rtl/file_list_core.f third_party/neorv32/rtl/
cp -r /tmp/neorv32/sw/common /tmp/neorv32/sw/lib /tmp/neorv32/sw/image_gen third_party/neorv32/sw/
cp /tmp/neorv32/LICENSE third_party/neorv32/
scripts/gen_filelist.sh
make check
```

Then check that the IMEM/DMEM/CFU entities in `rtl/asic/` and `rtl/lab/` still match the new upstream ones, and update `VERSIONS.md`.
