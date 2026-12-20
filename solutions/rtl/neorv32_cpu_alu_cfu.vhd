-- ================================================================================ --
-- NEORV32 Workshop - Module 4 CFU - INSTRUCTOR SOLUTION                            --
-- -------------------------------------------------------------------------------- --
-- Replaces third_party/neorv32/rtl/core/neorv32_cpu_alu_cfu.vhd (NEORV32 v1.13.9). --
-- Entity and timing contract are unchanged from upstream:                          --
--   * start_i is high for exactly one cycle when a CFU instruction issues          --
--   * inst_i, rs1_i, rs2_i are valid in that cycle                                 --
--   * valid_o high for one cycle when result_o is valid; may be the SAME cycle     --
--     (purely combinational operation)                                             --
--   * never asserting valid_o -> CPU timeout -> illegal-instruction exception      --
--                                                                                  --
-- Workshop instructions (all R-type, opcode custom-0 = 0001011, funct7 = 0000000): --
--   funct3 = 000  ADD16   rd = {rs1[31:16]+rs2[31:16], rs1[15:0]+rs2[15:0]} (wrap) --
--   funct3 = 001  BSWAP32 rd = rs1 with its four bytes reversed                    --
--   funct3 = 010  SADD16  like ADD16, signed, saturating to [-32768, 32767]        --
--                         (optional stretch goal)                                  --
-- Anything else: no valid_o -> illegal instruction.                                --
-- ================================================================================ --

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

  constant opcode_custom0_c : std_ulogic_vector(6 downto 0) := "0001011";
  constant f3_add16_c       : std_ulogic_vector(2 downto 0) := "000";
  constant f3_bswap_c       : std_ulogic_vector(2 downto 0) := "001";
  constant f3_sadd16_c      : std_ulogic_vector(2 downto 0) := "010";

  -- instruction fields --
  signal opcode : std_ulogic_vector(6 downto 0);
  signal funct3 : std_ulogic_vector(2 downto 0);
  signal funct7 : std_ulogic_vector(6 downto 0);
  signal is_ws  : std_ulogic; -- "workshop" encoding: custom-0 and funct7 = 0

  -- datapath --
  signal add16_res  : std_ulogic_vector(31 downto 0);
  signal bswap_res  : std_ulogic_vector(31 downto 0);
  signal sadd16_res : std_ulogic_vector(31 downto 0);

  -- signed saturating 16-bit add --
  function sat_add16_f(a, b : std_ulogic_vector(15 downto 0)) return std_ulogic_vector is
    variable s : signed(16 downto 0);
  begin
    s := resize(signed(a), 17) + resize(signed(b), 17);
    if s > 32767 then
      return x"7FFF";
    elsif s < -32768 then
      return x"8000";
    else
      return std_ulogic_vector(s(15 downto 0));
    end if;
  end function;

begin

  -- Instruction decode ---------------------------------------------------------------------
  opcode <= inst_i(6 downto 0);
  funct3 <= inst_i(14 downto 12);
  funct7 <= inst_i(31 downto 25);
  is_ws  <= '1' when (opcode = opcode_custom0_c) and (funct7 = "0000000") else '0';

  -- Datapath (purely combinational) ---------------------------------------------------------
  add16_res(31 downto 16) <= std_ulogic_vector(unsigned(rs1_i(31 downto 16)) + unsigned(rs2_i(31 downto 16)));
  add16_res(15 downto 0)  <= std_ulogic_vector(unsigned(rs1_i(15 downto 0))  + unsigned(rs2_i(15 downto 0)));

  bswap_res <= rs1_i(7 downto 0) & rs1_i(15 downto 8) & rs1_i(23 downto 16) & rs1_i(31 downto 24);

  sadd16_res(31 downto 16) <= sat_add16_f(rs1_i(31 downto 16), rs2_i(31 downto 16));
  sadd16_res(15 downto 0)  <= sat_add16_f(rs1_i(15 downto 0),  rs2_i(15 downto 0));

  -- Result select ---------------------------------------------------------------------------
  result_select: process(is_ws, funct3, start_i, add16_res, bswap_res, sadd16_res)
  begin
    result_o <= (others => '0');
    valid_o  <= '0';
    if (is_ws = '1') then
      case funct3 is
        when f3_add16_c  => result_o <= add16_res;  valid_o <= start_i;
        when f3_bswap_c  => result_o <= bswap_res;  valid_o <= start_i;
        when f3_sadd16_c => result_o <= sadd16_res; valid_o <= start_i;
        when others      => null; -- not implemented -> illegal instruction
      end case;
    end if;
  end process;

  -- stateless CFU: no persistent context --
  status_o <= "00";

end architecture;
