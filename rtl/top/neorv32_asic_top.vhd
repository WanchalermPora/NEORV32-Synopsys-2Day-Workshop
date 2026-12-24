-- ================================================================================ --
-- NEORV32 Workshop - ASIC top level                                                --
-- -------------------------------------------------------------------------------- --
-- A small NEORV32 SoC for the SAED32 flow:                                         --
--   * CPU: RV32IMC + Zicsr/Zicntr + Xcfu (custom function unit = Module 4 lab)     --
--   * IMEM 2 KB (1x SRAM1RW512x32) at 0x00000000, CPU boots straight from it       --
--   * DMEM 4 KB (4x SRAM1RW1024x8) at 0x80000000                                   --
--   * 8-bit GPIO (test signature) and UART0 (console)                              --
-- The SRAM macros enter through rtl/asic/neorv32_[id]mem_saed32.vhd, which replace --
-- the upstream IMEM/DMEM files (see filelists/rtl_asic.f).                         --
--                                                                                  --
-- Module 3 changes ONE of the generics below per run, against configuration A.    --
-- ================================================================================ --

-- Hierarchy (instance names as they appear in Fusion Compiler and Verdi):
--   neorv32_asic_top                       this file
--     neorv32_inst                         upstream NEORV32 SoC (neorv32_top.vhd)
--       core_complex_inst_0/cpu_inst       the CPU (Module 2)
--         cpu_regfile_inst                 register file (Module 3, configs C and D)
--         cpu_alu_inst/.../cpu_alu_cfu_inst  the CFU (Module 4)
--       imem_inst/sram_inst                1x SRAM1RW512x32 (Module 5)
--       dmem_inst/sram_inst_0 .. _3        4x SRAM1RW1024x8 (Module 5)
--       gpio_inst, uart0_inst, ...         peripherals

library ieee;
use ieee.std_logic_1164.all;

-- all NEORV32 files are analysed into VHDL library "neorv32"
library neorv32;
use neorv32.neorv32_package.all;

entity neorv32_asic_top is
  generic (
    CLOCK_FREQUENCY : natural              := 50_000_000; -- must match the SDC clock
    -- on/off switches are 0/1 integers, not booleans: synthesis tools set
    -- top-level generics from the command line, and integers work everywhere
    -- (scripts/fc/00_common.tcl sets them per configuration A/B/C/D)
    RISCV_ISA_E     : natural range 0 to 1 := 0;          -- Config C: 1 = 16-register RV32E
    CPU_FAST_MUL_EN : natural range 0 to 1 := 0;          -- Config B: 1 = single-cycle-array multiplier
    CPU_RF_ARCH_SEL : natural range 0 to 3 := 0           -- Config D: 3 = latch-based register file
  );
  port (
    clk_i       : in  std_ulogic;                    -- system clock
    rstn_i      : in  std_ulogic;                    -- async reset, low-active
    gpio_o      : out std_ulogic_vector(7 downto 0); -- test signature / LEDs
    gpio_i      : in  std_ulogic_vector(7 downto 0); -- general inputs
    uart0_txd_o : out std_ulogic;                    -- console TX
    uart0_rxd_i : in  std_ulogic                     -- console RX
  );
end entity;

architecture neorv32_asic_top_rtl of neorv32_asic_top is

  -- NEORV32's GPIO ports are 32 bits wide; the chip uses only the lowest 8
  signal gpio_out : std_ulogic_vector(31 downto 0);
  signal gpio_in  : std_ulogic_vector(31 downto 0);

begin

  gpio_in <= x"000000" & gpio_i;

  -- Every generic not listed here keeps its default in neorv32_top.vhd. The
  -- feature enables default to false, so caches, timers, the debugger and the
  -- other peripherals are left out: a small SoC.
  neorv32_inst: neorv32_top
  generic map (
    CLOCK_FREQUENCY   => CLOCK_FREQUENCY,
    BOOT_MODE_SELECT  => 1,           -- boot from BOOT_ADDR_CUSTOM ...
    BOOT_ADDR_CUSTOM  => x"00000000", -- ... = start of IMEM (no boot ROM)
    RISCV_ISA_C       => true,        -- compressed instructions: the firmware needs them to fit in 2 KB
    RISCV_ISA_E       => (RISCV_ISA_E = 1),      -- integer 0/1 -> boolean
    RISCV_ISA_M       => true,        -- multiply/divide
    RISCV_ISA_Zicntr  => true,        -- cycle counter (firmware timing test)
    RISCV_ISA_Xcfu    => true,        -- the custom function unit of Module 4
    CPU_FAST_MUL_EN   => (CPU_FAST_MUL_EN = 1),  -- integer 0/1 -> boolean
    CPU_RF_ARCH_SEL   => CPU_RF_ARCH_SEL,
    IMEM_EN           => true,
    IMEM_BASE         => x"00000000",
    IMEM_SIZE         => 2*1024,      -- must match the wrapper: one SRAM1RW512x32
    DMEM_EN           => true,
    DMEM_BASE         => x"80000000",
    DMEM_SIZE         => 4*1024,      -- must match the wrapper: four SRAM1RW1024x8
    IO_GPIO_NUM       => 8,
    IO_UART0_EN       => true
  )
  port map (
    clk_i       => clk_i,
    rstn_i      => rstn_i,
    gpio_o      => gpio_out,
    gpio_i      => gpio_in,
    uart0_txd_o => uart0_txd_o,
    uart0_rxd_i => uart0_rxd_i
  );

  gpio_o <= gpio_out(7 downto 0);

end architecture;
