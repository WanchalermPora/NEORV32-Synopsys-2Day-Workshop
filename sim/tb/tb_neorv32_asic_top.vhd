-- ================================================================================ --
-- NEORV32 Workshop - testbench for neorv32_asic_top (GHDL and VCS)                 --
-- -------------------------------------------------------------------------------- --
-- * 50 MHz clock, reset released after 10 cycles                                   --
-- * The IMEM SRAM model preloads imem.hex from the simulation run directory        --
--   (sw/cfu_test/imem.hex, copied there by the run scripts)                        --
-- * UART0 output of the firmware appears on the console (simulation mode)          --
-- * Waits for GPIO bit 7 ("done"), then checks the signature:                      --
--     bit 0 ADD16, bit 1 BSWAP32, bit 3 DMEM byte stores (required),             --
--     bit 2 SADD16 (optional stretch goal)                                       --
-- Ends with "TB RESULT: PASS" or "TB RESULT: FAIL"; a FAIL stops the simulator     --
-- with severity failure so scripts and CI see a non-zero exit code.                --
-- ================================================================================ --

-- The testbench knows nothing about the CFU: the firmware does all the
-- checking and reports through 8 GPIO pins. The same testbench therefore
-- works for the student skeleton, a finished CFU and the solution.

library ieee;
use ieee.std_logic_1164.all;

library neorv32;

entity tb_neorv32_asic_top is
  generic (
    -- the firmware finishes after about 156,000 cycles; 1,000,000 is the limit
    TIMEOUT_CYCLES  : natural := 1_000_000;
    -- true = SADD16 (bit 2) is required too (make it mandatory for a class)
    REQUIRE_STRETCH : boolean := false;
    -- Module 3 configuration under test (RV32E cannot run the RV32I firmware) --
    -- set from the command line: run_ghdl.sh -gCPU_FAST_MUL_EN=1
    CPU_FAST_MUL_EN : natural := 0;     -- 1 = fast multiplier (config B)
    CPU_RF_ARCH_SEL : natural := 0
  );
end entity;

architecture sim of tb_neorv32_asic_top is

  constant t_clk_c : time := 20 ns; -- 50 MHz

  signal clk    : std_ulogic := '0';
  signal rstn   : std_ulogic := '0';
  signal gpio_o : std_ulogic_vector(7 downto 0);
  signal txd    : std_ulogic;
  signal done   : boolean := false; -- stops the clock, so the simulation ends

begin

  -- free-running clock until "done"
  clk <= not clk after t_clk_c / 2 when not done;

  -- device under test: the ASIC top level, with the configuration generics
  dut: entity neorv32.neorv32_asic_top
  generic map (
    CLOCK_FREQUENCY => 50_000_000,
    CPU_FAST_MUL_EN => CPU_FAST_MUL_EN,
    CPU_RF_ARCH_SEL => CPU_RF_ARCH_SEL
  )
  port map (
    clk_i       => clk,
    rstn_i      => rstn,
    gpio_o      => gpio_o,
    gpio_i      => (others => '0'),
    uart0_txd_o => txd,
    uart0_rxd_i => '1'               -- UART idle level
  );

  stimulus: process
    variable cycles : natural := 0;
    variable pass   : boolean;
  begin
    -- 1. hold reset for 10 clock cycles
    rstn <= '0';
    for i in 1 to 10 loop
      wait until rising_edge(clk);
    end loop;
    rstn <= '1';

    -- 2. wait until the firmware sets GPIO bit 7 ("done"), or time out
    while (gpio_o(7) /= '1') and (cycles < TIMEOUT_CYCLES) loop
      wait until rising_edge(clk);
      cycles := cycles + 1;
    end loop;

    -- a timeout usually means the CPU trapped: e.g. a CFU that never raises
    -- valid_o (illegal-instruction trap), or no firmware image (imem.hex)
    if gpio_o(7) /= '1' then
      report "TB RESULT: FAIL - firmware did not finish within " & integer'image(TIMEOUT_CYCLES) &
             " cycles (no program loaded, or the CPU trapped)" severity failure;
    end if;

    -- 3. print and check the signature written by sw/cfu_test/main.c
    report "TB: firmware finished after " & integer'image(cycles) & " cycles" severity note;
    report "TB: ADD16="   & std_ulogic'image(gpio_o(0)) &
           " BSWAP32="    & std_ulogic'image(gpio_o(1)) &
           " SADD16="     & std_ulogic'image(gpio_o(2)) & " (stretch)" &
           " SB/SH="      & std_ulogic'image(gpio_o(3)) severity note;

    pass := (gpio_o(0) = '1') and (gpio_o(1) = '1') and (gpio_o(3) = '1');
    if REQUIRE_STRETCH then
      pass := pass and (gpio_o(2) = '1');
    end if;

    -- 4. stop the clock and report; the run scripts grep for these two lines
    done <= true;
    if pass then
      report "TB RESULT: PASS" severity note;
    else
      report "TB RESULT: FAIL" severity failure;
    end if;
    wait;
  end process;

end architecture;
