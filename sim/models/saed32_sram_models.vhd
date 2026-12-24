-- ================================================================================ --
-- Behavioural SIMULATION models of the two SAED32 SRAM macros used by the workshop --
-- -------------------------------------------------------------------------------- --
-- FOR RTL SIMULATION ONLY (GHDL and VCS). Never analyse this file in Fusion        --
-- Compiler: there the macros come from saed32_sram.ndm.                            --
--                                                                                  --
-- Modelled behaviour (cycle level, no timing):                                     --
--   rising edge of CE with CSB='0':  WEB='0' -> write I to mem(A)                  --
--                                    WEB='1' -> O <= mem(A)                        --
--   O holds its value otherwise; OEB='1' drives O to 'Z'.                          --
-- For gate-level simulation use the Verilog models shipped with the SAED32 EDK.    --
--                                                                                  --
-- SRAM1RW512x32 (the IMEM) is preloaded at time 0 from the file named by INIT_FILE --
-- (default "imem.hex": one 32-bit hex word per line, word 0 first), if it exists.  --
-- ================================================================================ --

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity SRAM1RW512x32 is
  generic (
    INIT_FILE : string := "imem.hex"
  );
  port (
    A   : in  std_ulogic_vector(8 downto 0);
    CE  : in  std_ulogic;
    WEB : in  std_ulogic;
    OEB : in  std_ulogic;
    CSB : in  std_ulogic;
    I   : in  std_ulogic_vector(31 downto 0);
    O   : out std_ulogic_vector(31 downto 0)
  );
end entity;

architecture behav of SRAM1RW512x32 is

  type mem_t is array (0 to 511) of std_ulogic_vector(31 downto 0);

  -- Reads the firmware image: one 32-bit hex word per line (hread), word 0
  -- first, at most 512 words. "impure" because it reads a file. Called once,
  -- to give the memory its initial value. The run scripts copy imem.hex into
  -- the folder the simulator runs in (sim_ghdl/ or sim_vcs/).
  impure function load_f(name : string) return mem_t is
    file     f      : text;
    variable status : file_open_status;
    variable l      : line;
    variable w      : std_ulogic_vector(31 downto 0);
    variable m      : mem_t := (others => (others => '0'));
    variable n      : natural := 0;
  begin
    file_open(status, f, name, read_mode);
    if status /= open_ok then
      report "[SRAM1RW512x32] no init file '" & name & "' - memory starts as all zero" severity warning;
      return m;
    end if;
    while (not endfile(f)) and (n < 512) loop
      readline(f, l);
      if l'length > 0 then
        hread(l, w);
        m(n) := w;
        n := n + 1;
      end if;
    end loop;
    file_close(f);
    report "[SRAM1RW512x32] loaded " & integer'image(n) & " words from '" & name & "'" severity note;
    return m;
  end function;

  -- the memory array, filled from imem.hex when the simulation starts
  signal mem : mem_t := load_f(INIT_FILE);
  -- read data register: like the real macro, O changes only on a CE edge
  signal q   : std_ulogic_vector(31 downto 0) := (others => '0');

begin

  -- one access per rising CE edge: write if WEB = '0', else read
  -- (no timing: data is ready right after the edge, so the wrapper's 1-cycle
  --  acknowledge matches it)
  process(CE)
  begin
    if rising_edge(CE) then
      if CSB = '0' then
        if WEB = '0' then
          mem(to_integer(unsigned(A))) <= I;
        else
          q <= mem(to_integer(unsigned(A)));
        end if;
      end if;
    end if;
  end process;

  O <= q when OEB = '0' else (others => 'Z');

end architecture;

-- -------------------------------------------------------------------------------- --

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity SRAM1RW1024x8 is
  port (
    A   : in  std_ulogic_vector(9 downto 0);
    CE  : in  std_ulogic;
    WEB : in  std_ulogic;
    OEB : in  std_ulogic;
    CSB : in  std_ulogic;
    I   : in  std_ulogic_vector(7 downto 0);
    O   : out std_ulogic_vector(7 downto 0)
  );
end entity;

architecture behav of SRAM1RW1024x8 is

  -- the DMEM lanes start as all zero (the firmware's start-up code clears and
  -- initialises its data itself)
  type mem_t is array (0 to 1023) of std_ulogic_vector(7 downto 0);
  signal mem : mem_t := (others => (others => '0'));
  signal q   : std_ulogic_vector(7 downto 0) := (others => '0');

begin

  process(CE)
  begin
    if rising_edge(CE) then
      if CSB = '0' then
        if WEB = '0' then
          mem(to_integer(unsigned(A))) <= I;
        else
          q <= mem(to_integer(unsigned(A)));
        end if;
      end if;
    end if;
  end process;

  O <= q when OEB = '0' else (others => 'Z');

end architecture;
