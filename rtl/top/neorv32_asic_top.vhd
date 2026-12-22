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

library ieee;
use ieee.std_logic_1164.all;

library neorv32;
use neorv32.neorv32_package.all;

entity neorv32_asic_top is
  generic (
    CLOCK_FREQUENCY : natural              := 50_000_000; -- must match the SDC clock
    -- on/off switches are 0/1 integers, not booleans: synthesis tools set
    -- top-level generics from the command line, and integers work everywhere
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

  signal gpio_out : std_ulogic_vector(31 downto 0);
  signal gpio_in  : std_ulogic_vector(31 downto 0);

begin

  gpio_in <= x"000000" & gpio_i;

  neorv32_inst: neorv32_top
  generic map (
    CLOCK_FREQUENCY   => CLOCK_FREQUENCY,
    BOOT_MODE_SELECT  => 1,           -- boot from BOOT_ADDR_CUSTOM ...
    BOOT_ADDR_CUSTOM  => x"00000000", -- ... = start of IMEM (no boot ROM)
    RISCV_ISA_C       => true,
    RISCV_ISA_E       => (RISCV_ISA_E = 1),
    RISCV_ISA_M       => true,
    RISCV_ISA_Zicntr  => true,
    RISCV_ISA_Xcfu    => true,
    CPU_FAST_MUL_EN   => (CPU_FAST_MUL_EN = 1),
    CPU_RF_ARCH_SEL   => CPU_RF_ARCH_SEL,
    IMEM_EN           => true,
    IMEM_BASE         => x"00000000",
    IMEM_SIZE         => 2*1024,
    DMEM_EN           => true,
    DMEM_BASE         => x"80000000",
    DMEM_SIZE         => 4*1024,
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
