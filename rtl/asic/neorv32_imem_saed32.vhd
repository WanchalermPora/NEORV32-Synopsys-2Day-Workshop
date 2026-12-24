-- ================================================================================ --
-- NEORV32 Workshop - IMEM replacement for ASIC: 1x SAED32 SRAM1RW512x32 (2 KB)     --
-- -------------------------------------------------------------------------------- --
-- Drop-in replacement for third_party/neorv32/rtl/core/neorv32_imem.vhd.           --
-- NEORV32 instantiates neorv32_imem as a *component*, so analysing this file       --
-- instead of the upstream one swaps the inferred RAM for a hard SRAM macro.        --
--                                                                                  --
-- * Synchronous read, 1 cycle latency (same as upstream IMEM with OUTREG=false).   --
-- * The macro has no byte enables: only full 32-bit writes are allowed. A          --
--   byte/half-word write is refused with a bus error (rsp_err_o) and not executed. --
-- * Read data is gated to zero when not acknowledged: NEORV32's bus ORs the        --
--   responses of all devices, so an idle device must drive zero.                   --
-- * INITROM=true (pre-initialised ROM) is not supported: on silicon the program    --
--   is written by a loader; in simulation the SRAM model is preloaded from a file. --
-- ================================================================================ --

-- What each tool sees for SRAM1RW512x32 (Module 5):
--   GHDL / VCS        the behavioural model in sim/models/saed32_sram_models.vhd
--   Fusion Compiler   a black box, linked to the macro in work/ndm/saed32_sram.ndm
-- This file is the same for both; only the component's binding differs.

library ieee;
use ieee.std_logic_1164.all;

-- Same entity name, generics and ports as upstream neorv32_imem: that is what
-- lets this file replace it (see filelists/rtl_asic.f).
entity neorv32_imem is
  generic (
    AWIDTH  : natural; -- memory address width (byte-addressing)
    INITROM : boolean; -- implement IMEM as pre-initialized read-only memory?
    OUTREG  : boolean  -- add output register stage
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

-- Bus signals from NEORV32 (one access at a time):
--   req_stb_i  '1' for one cycle = a new request
--   req_rw_i   '0' read, '1' write
--   req_ben_i  byte enables, one bit per byte of the 32-bit word
--   req_addr_i byte address; req_data_i write data
-- and back to NEORV32:
--   rsp_ack_o  '1' for one cycle = done; rsp_data_o valid for a read
--   rsp_err_o  '1' for one cycle = refused (bus error)

architecture neorv32_imem_saed32_rtl of neorv32_imem is

  -- SAED32 single-port SRAM, 512 words x 32 bit. Pins as in the SAED32 EDK:
  -- CE = clock (rising edge), CSB = chip select (low), WEB = write enable (low),
  -- OEB = output enable (low), A = word address, I = write data, O = read data.
  component SRAM1RW512x32
    port (
      A   : in  std_ulogic_vector(8 downto 0);
      CE  : in  std_ulogic;
      WEB : in  std_ulogic;
      OEB : in  std_ulogic;
      CSB : in  std_ulogic;
      I   : in  std_ulogic_vector(31 downto 0);
      O   : out std_ulogic_vector(31 downto 0)
    );
  end component;

  signal full_word : std_ulogic;              -- all four byte enables set
  signal csb, web  : std_ulogic;              -- active-low macro controls
  signal sram_q    : std_ulogic_vector(31 downto 0); -- macro read data
  signal rdack     : std_ulogic;              -- a read finishes this cycle
  signal wrack     : std_ulogic;              -- a full-word write finishes
  signal wrerr     : std_ulogic;              -- a partial write was refused

begin

  -- Configuration checks: a wrong generic in rtl/top/neorv32_asic_top.vhd
  -- stops elaboration here with a clear message (2048 bytes = 2^11 -> AWIDTH 11).
  assert AWIDTH = 11 report "[neorv32_imem_saed32] IMEM_SIZE must be 2048 bytes (one SRAM1RW512x32)." severity failure;
  assert not INITROM report "[neorv32_imem_saed32] INITROM is not supported; use BOOT_MODE_SELECT = 1." severity failure;
  assert not OUTREG report "[neorv32_imem_saed32] OUTREG is not supported; keep IMEM_OUTREG_EN = false." severity failure;

  full_word <= '1' when (req_ben_i = "1111") else '0';

  -- active-low macro controls; partial writes are not executed --
  -- select the macro for every read, and for writes only if all 4 bytes are
  -- written (a byte write would overwrite the other 3 bytes of the word)
  csb <= '0' when (req_stb_i = '1') and ((req_rw_i = '0') or (full_word = '1')) else '1';
  web <= '0' when (req_stb_i = '1') and (req_rw_i = '1') and (full_word = '1') else '1';

  sram_inst: SRAM1RW512x32
  port map (
    A   => req_addr_i(10 downto 2), -- byte address -> word address
    CE  => clk_i,                   -- the macro's clock pin (a clock sink for CTS)
    WEB => web,
    OEB => '0',                     -- output always on; gated below instead
    CSB => csb,
    I   => req_data_i,
    O   => sram_q                   -- valid one cycle after the request
  );

  -- bus handshake: 1 cycle latency --
  -- Registered one clock after the request, which is exactly when the macro's
  -- read data appears on O.
  bus_handshake: process(clk_i)
  begin
    if rising_edge(clk_i) then
      rdack <= req_stb_i and (not req_rw_i);
      wrack <= req_stb_i and req_rw_i and full_word;
      wrerr <= req_stb_i and req_rw_i and (not full_word);
    end if;
  end process;

  -- idle -> drive zero, because NEORV32 ORs the read data of all devices
  rsp_data_o <= sram_q when (rdack = '1') else (others => '0');
  rsp_ack_o  <= rdack or wrack;
  rsp_err_o  <= wrerr;

end architecture;
