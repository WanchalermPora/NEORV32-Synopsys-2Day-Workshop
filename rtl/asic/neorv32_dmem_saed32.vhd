-- ================================================================================ --
-- NEORV32 Workshop - DMEM replacement for ASIC: 4x SAED32 SRAM1RW1024x8 (4 KB)     --
-- -------------------------------------------------------------------------------- --
-- Drop-in replacement for third_party/neorv32/rtl/core/neorv32_dmem.vhd.           --
-- One byte-wide macro per byte lane gives true byte enables, so SB/SH/SW stores    --
-- only change the addressed bytes.                                                 --
--                                                                                  --
-- * Synchronous read, 1 cycle latency (same as upstream DMEM with OUTREG=false).   --
-- * Read data is gated to zero when not acknowledged (NEORV32's bus ORs replies).  --
-- ================================================================================ --

-- Byte lanes (Module 5): a 32-bit word at address 4n is spread over the macros
--   lane 3 (bits 31..24) | lane 2 (23..16) | lane 1 (15..8) | lane 0 (7..0)
--   sram_inst(3)         | sram_inst(2)    | sram_inst(1)   | sram_inst(0)
-- all four at the same word address n. A store byte to address 4n+3 writes
-- only lane 3; the other three lanes do a read that nobody uses.

library ieee;
use ieee.std_logic_1164.all;

-- Same entity name, generics and ports as upstream neorv32_dmem (component swap)
entity neorv32_dmem is
  generic (
    AWIDTH : natural; -- memory address width (byte-addressing)
    OUTREG : boolean  -- add output register stage
  );
  port (
    clk_i      : in  std_ulogic;
    req_addr_i : in  std_ulogic_vector(31 downto 0);
    req_data_i : in  std_ulogic_vector(31 downto 0);
    req_ben_i  : in  std_ulogic_vector(3 downto 0);
    req_stb_i  : in  std_ulogic;
    req_rw_i   : in  std_ulogic; -- 0 = read, 1 = write
    rsp_data_o : out std_ulogic_vector(31 downto 0);
    rsp_ack_o  : out std_ulogic;
    rsp_err_o  : out std_ulogic
  );
end entity;

architecture neorv32_dmem_saed32_rtl of neorv32_dmem is

  -- SAED32 single-port SRAM, 1024 words x 8 bit (pins as in the SAED32 EDK) --
  -- CE = clock, CSB/WEB/OEB active low, A = word address, I/O = data
  component SRAM1RW1024x8
    port (
      A   : in  std_ulogic_vector(9 downto 0);
      CE  : in  std_ulogic;
      WEB : in  std_ulogic;
      OEB : in  std_ulogic;
      CSB : in  std_ulogic;
      I   : in  std_ulogic_vector(7 downto 0);
      O   : out std_ulogic_vector(7 downto 0)
    );
  end component;

  signal csb    : std_ulogic;                     -- shared chip select
  signal web    : std_ulogic_vector(3 downto 0);  -- one write enable per lane
  signal sram_q : std_ulogic_vector(31 downto 0); -- the four lanes' read data
  signal rdack  : std_ulogic;
  signal wrack  : std_ulogic;

begin

  -- 4096 bytes = 2^12 -> AWIDTH 12; checked at elaboration
  assert AWIDTH = 12 report "[neorv32_dmem_saed32] DMEM_SIZE must be 4096 bytes (4x SRAM1RW1024x8)." severity failure;
  assert not OUTREG report "[neorv32_dmem_saed32] OUTREG is not supported; keep DMEM_OUTREG_EN = false." severity failure;

  -- every access selects all four lanes
  csb <= not req_stb_i;

  byte_lanes:
  for i in 0 to 3 generate
    -- write only the enabled byte lanes; other lanes see a harmless read --
    -- web(i) = '0' (write) only for a write request with byte enable i set
    web(i) <= not (req_stb_i and req_rw_i and req_ben_i(i));

    sram_inst: SRAM1RW1024x8
    port map (
      A   => req_addr_i(11 downto 2), -- byte address -> word address
      CE  => clk_i,                   -- clock pin: all four are clock sinks for CTS
      WEB => web(i),
      OEB => '0',
      CSB => csb,
      I   => req_data_i(i*8+7 downto i*8), -- lane i stores byte i of the word
      O   => sram_q(i*8+7 downto i*8)
    );
  end generate;

  -- bus handshake: 1 cycle latency --
  bus_handshake: process(clk_i)
  begin
    if rising_edge(clk_i) then
      rdack <= req_stb_i and (not req_rw_i);
      wrack <= req_stb_i and req_rw_i;
    end if;
  end process;

  rsp_data_o <= sram_q when (rdack = '1') else (others => '0');
  rsp_ack_o  <= rdack or wrack;
  -- every access is legal: byte, half-word and word stores all work
  rsp_err_o  <= '0';

end architecture;
