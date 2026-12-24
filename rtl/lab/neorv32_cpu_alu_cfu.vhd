-- ================================================================================ --
-- NEORV32 Workshop - Module 4 CFU - STUDENT FILE                                   --
-- -------------------------------------------------------------------------------- --
-- This file replaces third_party/neorv32/rtl/core/neorv32_cpu_alu_cfu.vhd.         --
-- Do NOT change the entity: the CPU instantiates it exactly as declared below.     --
--                                                                                  --
-- Contract (NEORV32 v1.13.9):                                                      --
--   * start_i is high for exactly one cycle when a CFU instruction issues          --
--   * inst_i, rs1_i, rs2_i are valid in that cycle                                 --
--   * raise valid_o for one cycle when result_o is valid - this may be the SAME    --
--     cycle as start_i if the operation is purely combinational                    --
--   * if valid_o never rises, the CPU times out and raises an illegal-instruction  --
--     exception                                                                    --
--                                                                                  --
-- Your instructions (all R-type, opcode custom-0 = 0001011, funct7 = 0000000):     --
--   funct3 = 001  BSWAP32 rd = rs1 with its four bytes reversed    (DONE: example) --
--   funct3 = 000  ADD16   rd = {rs1[31:16]+rs2[31:16], rs1[15:0]+rs2[15:0]}        --
--                         two independent 16-bit adds, carries do NOT cross bit 16 --
--                                                                  (TODO 1 and 2)  --
--   funct3 = 010  SADD16  like ADD16 but signed and saturating to [-32768, 32767]  --
--                                                     (TODO 3, optional stretch)   --
--                                                                                  --
-- Check your work:  make sim      (firmware sw/cfu_test prints PASS/FAIL per test) --
--                   make vcs      (the same test in VCS; waveforms for Verdi)      --
-- ================================================================================ --

-- How a CFU instruction travels (read this once before you start):
--   1. C code:  cfu_add16(a, b)  in sw/cfu_test/main.c
--   2. GCC emits one instruction:  .insn r 0x0b, 0, 0, rd, rs1, rs2
--      (opcode 0x0b = custom-0, funct3 = 0, funct7 = 0)
--   3. The CPU decodes custom-0, reads rs1 and rs2 from the register file, and
--      starts this unit: start_i = '1' for one cycle.
--   4. This unit answers with result_o and valid_o = '1'.
--   5. The CPU writes result_o into register rd and goes on.
--   If valid_o never rises, the CPU gives up after 512 cycles (an "execution
--   monitor" in neorv32_cpu_control.vhd) and raises an illegal-instruction trap.

-- ieee.numeric_std gives the types unsigned and signed, and "+" on them
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity neorv32_cpu_alu_cfu is
  port (
    -- global control --
    clk_i    : in  std_ulogic;                     -- global clock, rising edge
    rstn_i   : in  std_ulogic;                     -- global reset, low-active, async
    status_o : out std_ulogic_vector(1 downto 0);  -- CFU context status
    -- request --
    start_i  : in  std_ulogic;                     -- start trigger, single-shot
    inst_i   : in  std_ulogic_vector(31 downto 0); -- full instruction word
    rs1_i    : in  std_ulogic_vector(31 downto 0); -- register source operand 1
    rs2_i    : in  std_ulogic_vector(31 downto 0); -- register source operand 2
    rs3_i    : in  std_ulogic_vector(31 downto 0); -- register source operand 3
    -- response --
    result_o : out std_ulogic_vector(31 downto 0); -- operation result
    valid_o  : out std_ulogic                      -- operation done; result valid
  );
end entity;

architecture neorv32_cpu_alu_cfu_rtl of neorv32_cpu_alu_cfu is

  -- Encoding of the workshop instructions. In an R-type instruction word:
  --   bits  6..0  opcode   (custom-0 = 0001011)
  --   bits 14..12 funct3   (selects ADD16 / BSWAP32 / SADD16)
  --   bits 31..25 funct7   (0000000 for all workshop instructions)
  -- (rd, rs1 and rs2 are in the other bits; the CPU has already read the
  --  registers, so this unit only sees their values on rs1_i and rs2_i.)
  constant opcode_custom0_c : std_ulogic_vector(6 downto 0) := "0001011";
  constant f3_add16_c       : std_ulogic_vector(2 downto 0) := "000";
  constant f3_bswap_c       : std_ulogic_vector(2 downto 0) := "001";
  constant f3_sadd16_c      : std_ulogic_vector(2 downto 0) := "010";

  -- instruction fields (decoded for you) --
  signal opcode : std_ulogic_vector(6 downto 0);
  signal funct3 : std_ulogic_vector(2 downto 0);
  signal funct7 : std_ulogic_vector(6 downto 0);
  signal is_ws  : std_ulogic; -- '1' = custom-0 opcode and funct7 = 0

  -- datapath --
  -- One result signal per instruction. All three are computed all the time
  -- (they are just logic); the result_select process below picks one.
  signal add16_res  : std_ulogic_vector(31 downto 0);
  signal bswap_res  : std_ulogic_vector(31 downto 0);
  signal sadd16_res : std_ulogic_vector(31 downto 0);

begin

  -- Instruction decode ---------------------------------------------------------------------
  -- Slices of the instruction word; no logic, only wires.
  opcode <= inst_i(6 downto 0);
  funct3 <= inst_i(14 downto 12);
  funct7 <= inst_i(31 downto 25);
  -- is_ws = "this is one of the workshop instructions"
  is_ws  <= '1' when (opcode = opcode_custom0_c) and (funct7 = "0000000") else '0';

  -- Worked example: BSWAP32 ----------------------------------------------------------------
  -- Reverse the four bytes: byte 0 goes to the top, byte 3 to the bottom.
  -- "&" joins vectors left (most significant) to right, so this reads as
  --   result = byte0 & byte1 & byte2 & byte3
  -- Example: rs1 = 0x12345678  ->  result = 0x78563412
  -- It is only rewiring: synthesis turns it into no gates at all.
  bswap_res <= rs1_i(7 downto 0) & rs1_i(15 downto 8) & rs1_i(23 downto 16) & rs1_i(31 downto 24);

  -- TODO 1: ADD16 datapath -----------------------------------------------------------------
  -- Replace the line below with two independent 16-bit additions:
  --   upper half: rs1_i(31 downto 16) + rs2_i(31 downto 16)
  --   lower half: rs1_i(15 downto 0)  + rs2_i(15 downto 0)
  -- Hint: convert with unsigned(...), add, convert back with std_ulogic_vector(...).
  -- Hint: you may assign the two halves separately, e.g.
  --         add16_res(31 downto 16) <= ...;
  --         add16_res(15 downto 0)  <= ...;
  -- Check: 0x0000FFFF + 0x00000001 must give 0x00000000 (the lower half wraps,
  --        and its carry is thrown away - it must NOT reach bit 16).
  add16_res <= (others => '0');

  -- TODO 3 (optional stretch): SADD16 datapath -----------------------------------------------
  -- Signed, saturating version of ADD16. Hint: add in 17 bits with resize(signed(...), 17),
  -- then clamp each half to x"7FFF" / x"8000". Leave as zero if you skip the stretch goal.
  -- Why 17 bits: the sum of two 16-bit signed numbers needs one bit more, so an
  -- overflow can be seen (and clamped) before it wraps round.
  -- Check: 0x7FFF + 0x0001 must give 0x7FFF (not 0x8000).
  sadd16_res <= (others => '0');

  -- Result select ---------------------------------------------------------------------------
  -- Combinational process: every signal it reads is in the sensitivity list.
  -- Defaults first (result 0, not valid), then the case statement overrides
  -- them for the instructions this unit knows.
  result_select: process(is_ws, funct3, start_i, add16_res, bswap_res, sadd16_res)
  begin
    result_o <= (others => '0');
    valid_o  <= '0';
    if (is_ws = '1') then
      case funct3 is
        when f3_bswap_c => -- worked example: combinational, done in the same cycle
          result_o <= bswap_res;
          -- valid in the same cycle the instruction starts (no extra latency)
          valid_o  <= start_i;
        when f3_add16_c => -- TODO 2: is this branch complete once TODO 1 is done?
          result_o <= add16_res;
          valid_o  <= start_i;
        when f3_sadd16_c => -- TODO 3 (optional)
          result_o <= sadd16_res;
          valid_o  <= start_i;
        when others => -- not implemented -> valid_o stays '0' -> illegal instruction
          null;
      end case;
    end if;
  end process;

  -- stateless CFU: no persistent context --
  -- (a CFU with internal registers would report "dirty" here, so an operating
  --  system knows to save them on a task switch)
  status_o <= "00";

end architecture;
