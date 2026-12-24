# =============================================================================
# NEORV32 Workshop - site configuration (TEMPLATE)
# -----------------------------------------------------------------------------
# Copy to config/site.tcl and edit the paths for your server:
#     cp config/site_template.tcl config/site.tcl
# config/site.tcl is in .gitignore: the SAED32 EDK is licensed to your
# institution through the Synopsys University Program and must not be
# committed or redistributed. Every path below points INTO your EDK install.
#
# File names differ between SAED32 EDK releases. Check each path with
#     ls <path>
# before the first run; scripts/fc/00_common.tcl stops with a clear message
# if one is missing.
#
# Who reads which variable:
#   lm_shell (make ndm)        TECH_TF, SRAM_LEF, SRAM_DB_TT, SRAM_NDM
#   fc_shell (every fc step)   HOST_CORES, TECH_TF, TLUP_*, STD_NDM, SRAM_NDM
#   fc_shell (make finish)     STD_GDS, SRAM_GDS, GDS_LAYER_MAP, FILLER_CELLS
# STD_DB_TT, STD_LEF and TIE_CELLS are not used by the flow; they are here for
# reference and for extension exercises.
#
# Values that work on the training server (esidcad3, EDK at /home/pdk/SAED32_EDK,
# checked in the clean run of 22 Dec 2026), relative to SAED32_ROOT:
#   TECH_TF        tech/tf/saed32nm_1p9m.tf
#   TLUP_MAX/MIN   tech/starrc/max/*.tluplus, tech/starrc/min/*.tluplus
#   TLUP_MAP       tech/starrc/saed32nm_tf_itf_tluplus.map
#   STD_NDM        lib/stdcell_rvt/ndm/saed32rvt_base_frame_timing.ndm
#   STD_GDS        the file saed32nm_rvt_oa.gds (find $SAED32_ROOT -name saed32nm_rvt_oa.gds)
#   SRAM_GDS       a list: lib/sram/gds/SRAM1RW512x32.gds lib/sram/gds/SRAM1RW1024x8.gds
#   GDS_LAYER_MAP  tech/map/saed32nm_1p9m_gdsout_mw.map
# =============================================================================

# ---- host ------------------------------------------------------------------
set HOST_CORES 2                       ;# per student, see instructor notes

# ---- SAED32 EDK root ---------------------------------------------------------
set SAED32_ROOT "/path/to/SAED32_EDK"

# ---- technology ----------------------------------------------------------------
# Technology file (1 poly, 9 metal). One file for BOTH lm_shell and fc_shell.
# It defines the layers, their names (M1..M9, MRDL), units and design rules.
set TECH_TF      "$SAED32_ROOT/tech/milkyway/saed32nm_1p9m_mw.tf"
# TLU+ parasitic models and the layer map that goes with them
#   Cmax = worst-case (largest) wire capacitance, used for setup
#   Cmin = best-case (smallest) wire capacitance, used for hold
#   the map translates the TLU+ layer names to the tech-file layer names
set TLUP_MAX     "$SAED32_ROOT/tech/star_rcxt/saed32nm_1p9m_Cmax.tluplus"
set TLUP_MIN     "$SAED32_ROOT/tech/star_rcxt/saed32nm_1p9m_Cmin.tluplus"
set TLUP_MAP     "$SAED32_ROOT/tech/star_rcxt/saed32nm_tf_itf_tluplus.map"

# ---- standard cells (RVT, typical corner) ---------------------------------------
# NDM of the RVT standard cells (frame + timing). Recent EDK releases ship it
# under lib/stdcell_rvt/ndm/; older ones need it built with Library Manager.
# RVT = regular threshold voltage (the middle of the three SAED32 flavours).
set STD_NDM      "$SAED32_ROOT/lib/stdcell_rvt/ndm/saed32rvt_c.ndm"
# full layouts of every standard cell, merged into the final GDS (Module 8)
set STD_GDS      "$SAED32_ROOT/lib/stdcell_rvt/gds/saed32nm_rvt.gds"
set STD_DB_TT    "$SAED32_ROOT/lib/stdcell_rvt/db_nldm/saed32rvt_tt1p05v25c.db"
set STD_LEF      "$SAED32_ROOT/lib/stdcell_rvt/lef/saed32nm_rvt_1p9m.lef"

# ---- SRAM macros -------------------------------------------------------------------
# The design uses SRAM1RW512x32 (IMEM) and SRAM1RW1024x8 (DMEM). Confirm both
# names exist in these files:   grep -c "SRAM1RW512x32\|SRAM1RW1024x8" <file>
# LEF = physical view, .db = timing view (TT, 1.05 V, 25 C); make ndm turns
# them into SRAM_NDM
set SRAM_LEF     "$SAED32_ROOT/lib/sram/lef/saed32sram.lef"
set SRAM_DB_TT   "$SAED32_ROOT/lib/sram/db_nldm/saed32sram_tt1p05v25c.db"
# One file, or a Tcl list of files if your EDK has one GDS per macro:
#   set SRAM_GDS [list "$SAED32_ROOT/lib/sram/gds/SRAM1RW512x32.gds" "$SAED32_ROOT/lib/sram/gds/SRAM1RW1024x8.gds"]
set SRAM_GDS     "$SAED32_ROOT/lib/sram/gds/saed32sram.gds"
# Built by Module 1 (scripts/lm/build_sram_ndm.tcl) - normally leave as is
set SRAM_NDM     "./work/ndm/saed32_sram.ndm"

# ---- physical-design cell names -----------------------------------------------------
# filler cells, widest first (used by create_stdcell_fillers in Module 8)
set FILLER_CELLS {SHFILL128_RVT SHFILL64_RVT SHFILL3_RVT SHFILL2_RVT SHFILL1_RVT}
set TIE_CELLS    {TIEH_RVT TIEL_RVT}

# ---- GDS export -------------------------------------------------------------------
# maps each tech-file layer to its GDS layer number (used by write_gds)
set GDS_LAYER_MAP "$SAED32_ROOT/tech/milkyway/saed32nm_1p9m_gdsout_mw.map"
