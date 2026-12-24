// ================================================================================ //
// NEORV32 Workshop - Module 4 CFU test firmware                                     //
// -------------------------------------------------------------------------------- //
// Runs the workshop's custom instructions on the CFU and compares every result     //
// with a plain-C reference. Results go to:                                         //
//   * UART0 (simulation mode: printed straight to the simulator console)           //
//   * GPIO[7:0] signature, checked by the testbench:                               //
//       bit 7 = done, bit 0 = ADD16 pass, bit 1 = BSWAP32 pass,                     //
//       bit 2 = SADD16 pass (optional stretch goal),                               //
//       bit 3 = DMEM byte/half-word store test pass (SRAM byte lanes)              //
// Built with the NEORV32 v1.13.9 software framework (third_party/neorv32/sw).      //
// ================================================================================ //

// Students only read this file; it is the same for every lab and configuration.
// Build:  make fw   (or let make sim / make vcs do it; without a RISC-V compiler
// the committed image sw/cfu_test/imem_prebuilt.hex is used instead)

// NEORV32 driver library: UART, GPIO, CSR access and the RISCV_INSTR_R_TYPE
// intrinsic used below
#include <neorv32.h>

// ---- custom instructions: R-type, opcode custom-0, funct7 = 0 ----------------------
// RISCV_INSTR_R_TYPE(opcode, funct3, funct7, rs1, rs2) makes the compiler emit
// exactly one instruction, ".insn r opcode, funct3, funct7, rd, rs1, rs2", and
// returns rd. No compiler change is needed for a new instruction.
// The funct3 values must match the constants in rtl/lab/neorv32_cpu_alu_cfu.vhd.
#define cfu_add16(a, b)  RISCV_INSTR_R_TYPE(RISCV_OPCODE_CUSTOM0, 0b000, 0b0000000, a, b)
#define cfu_bswap(a)     RISCV_INSTR_R_TYPE(RISCV_OPCODE_CUSTOM0, 0b001, 0b0000000, a, 0)
#define cfu_sadd16(a, b) RISCV_INSTR_R_TYPE(RISCV_OPCODE_CUSTOM0, 0b010, 0b0000000, a, b)

// ---- plain-C reference models ----------------------------------------------------------
// What the hardware must compute, written the slow way in C. Every CFU result
// is compared with these.

// ADD16: add the upper halves and the lower halves separately; "& 0xFFFF"
// throws away each half's carry
static uint32_t ref_add16(uint32_t a, uint32_t b) {
  uint32_t hi = ((a >> 16) + (b >> 16)) & 0xFFFFu;
  uint32_t lo = ((a & 0xFFFFu) + (b & 0xFFFFu)) & 0xFFFFu;
  return (hi << 16) | lo;
}

// BSWAP32: move each byte to the opposite end of the word
static uint32_t ref_bswap(uint32_t a) {
  return (a >> 24) | ((a >> 8) & 0x0000FF00u) | ((a << 8) & 0x00FF0000u) | (a << 24);
}

// clamp a signed sum to the 16-bit range, return it as 16 bits
static uint32_t sat16(int32_t s) {
  if (s > 32767)  { s = 32767; }
  if (s < -32768) { s = -32768; }
  return (uint32_t)s & 0xFFFFu;
}

// SADD16: treat each half as a signed 16-bit number (the int16_t casts),
// add in 32 bits so nothing overflows, then clamp
static uint32_t ref_sadd16(uint32_t a, uint32_t b) {
  int32_t hi = (int32_t)(int16_t)(a >> 16) + (int32_t)(int16_t)(b >> 16);
  int32_t lo = (int32_t)(int16_t)(a & 0xFFFFu) + (int32_t)(int16_t)(b & 0xFFFFu);
  return (sat16(hi) << 16) | sat16(lo);
}

// ---- tiny console helpers (keep the image small: IMEM is only 2 KB) ------------------
// printf would not fit in 2 KB, so numbers are printed with this 8-digit hex
// printer instead.
static void put_hex(uint32_t v) {
  static const char hex[] = "0123456789ABCDEF";
  char buf[11];
  buf[0] = '0'; buf[1] = 'x';
  for (int i = 0; i < 8; i++) {
    buf[2 + i] = hex[(v >> (28 - 4 * i)) & 0xFu];
  }
  buf[10] = 0;
  neorv32_uart0_puts(buf);
}

// print one result line ("  PASS ADD16   a=... b=... got=...") and return
// 1 if got == exp, else 0
static int check(const char *name, uint32_t a, uint32_t b, uint32_t got, uint32_t exp) {
  int ok = (got == exp);
  neorv32_uart0_puts(ok ? "  PASS " : "  FAIL ");
  neorv32_uart0_puts(name);
  neorv32_uart0_puts(" a=");   put_hex(a);
  neorv32_uart0_puts(" b=");   put_hex(b);
  neorv32_uart0_puts(" got="); put_hex(got);
  if (!ok) {
    neorv32_uart0_puts(" expected="); put_hex(exp);
  }
  neorv32_uart0_puts("\n");
  return ok;
}

// ---- test vectors ------------------------------------------------------------------------
// Chosen to catch the usual mistakes (numbered from 1, as printed on the console):
//   1: small numbers, no carries
//   2: 0x0000FFFF + 0x00000001  lower half wraps; its carry must NOT reach the
//      upper half
//   3: 0xFFFF0000 + 0x00010000  upper half wraps
//   4: ordinary mixed values
//   5: 0x7FFF8000 + 0x00018000  lower carry again; signed overflow in both halves
//   6: mixed signs: SADD16 saturates high in one half and low in the other
// Vectors 2 and 5 are the ones that catch a single 32-bit add.
static const uint32_t vec_a[] = {0x00010002u, 0x0000FFFFu, 0xFFFF0000u, 0x12345678u, 0x7FFF8000u, 0x80017FFEu};
static const uint32_t vec_b[] = {0x00030004u, 0x00000001u, 0x00010000u, 0x11111111u, 0x00018000u, 0xFFFE0003u};
#define NUM_VEC (sizeof(vec_a) / sizeof(vec_a[0]))

int main(void) {

  uint32_t sig = 0;   // the GPIO signature, built bit by bit below
  int ok;

  // GPIO all off; UART0 at 19200 baud (in simulation mode the baud rate does
  // not matter: characters go straight to the simulator console)
  neorv32_gpio_port_set(0);
  neorv32_uart0_setup(19200, 0, 0);
  neorv32_uart0_puts("\nNEORV32 workshop - CFU test\n");

  // ADD16 (mandatory) --
  // "ok &=" stays 1 only if every vector passes
  ok = 1;
  for (unsigned i = 0; i < NUM_VEC; i++) {
    ok &= check("ADD16  ", vec_a[i], vec_b[i], cfu_add16(vec_a[i], vec_b[i]), ref_add16(vec_a[i], vec_b[i]));
  }
  if (ok) { sig |= 1u << 0; }

  // BSWAP32 (mandatory, worked example) --
  ok = 1;
  for (unsigned i = 0; i < NUM_VEC; i++) {
    ok &= check("BSWAP32", vec_a[i], 0, cfu_bswap(vec_a[i]), ref_bswap(vec_a[i]));
  }
  if (ok) { sig |= 1u << 1; }

  // SADD16 (optional stretch goal) --
  ok = 1;
  for (unsigned i = 0; i < NUM_VEC; i++) {
    ok &= check("SADD16 ", vec_a[i], vec_b[i], cfu_sadd16(vec_a[i], vec_b[i]), ref_sadd16(vec_a[i], vec_b[i]));
  }
  if (ok) { sig |= 1u << 2; }

  // DMEM byte lanes: SB/SH must only change the addressed bytes (4x SRAM1RW1024x8) --
  // volatile: the compiler must really do each store and load, in this order,
  // instead of working out the answer itself. mem_word is in DMEM (0x8000....).
  static volatile uint32_t mem_word;
  volatile uint8_t  *b8  = (volatile uint8_t *)&mem_word;
  volatile uint16_t *h16 = (volatile uint16_t *)&mem_word;
  mem_word = 0x11223344u;
  b8[0] = 0xAAu;            // -> 0x112233AA
  b8[3] = 0xBBu;            // -> 0xBB2233AA
  h16[0] = 0xCCDDu;         // -> 0xBB22CCDD
  if (check("SB/SH  ", 0x11223344u, 0, mem_word, 0xBB22CCDDu)) { sig |= 1u << 3; }

  // speed-up: 64 ADD16 in hardware vs. in software --
  // CSR_CYCLE counts clock cycles. "acc" chains each result into the next
  // operation, so the compiler cannot skip any of them; the final value is
  // printed as a check.
  // (Golden run: hardware 0x064A = 1,610 cycles, software 0x168B = 5,771.)
  uint32_t acc = 0, t0, t_hw, t_sw;
  t0 = neorv32_cpu_csr_read(CSR_CYCLE);
  for (unsigned i = 0; i < 64; i++) { acc = cfu_add16(acc, vec_b[i & 3]); }
  t_hw = neorv32_cpu_csr_read(CSR_CYCLE) - t0;
  t0 = neorv32_cpu_csr_read(CSR_CYCLE);
  for (unsigned i = 0; i < 64; i++) { acc = ref_add16(acc, vec_b[i & 3]); }
  t_sw = neorv32_cpu_csr_read(CSR_CYCLE) - t0;
  neorv32_uart0_puts("64x ADD16 cycles: hardware="); put_hex(t_hw);
  neorv32_uart0_puts(" software="); put_hex(t_sw);
  neorv32_uart0_puts(" (check value "); put_hex(acc); neorv32_uart0_puts(")\n");

  // 0xB = bits 0, 1 and 3: the three required tests
  neorv32_uart0_puts(((sig & 0xBu) == 0xBu) ? "RESULT: PASS (ADD16, BSWAP32, SB/SH)" : "RESULT: FAIL");
  neorv32_uart0_puts((sig & 4u) ? ", stretch SADD16: PASS\n" : ", stretch SADD16: not done\n");

  // bit 7 = "done": the testbench waits for it, then reads bits 0 to 3
  neorv32_gpio_port_set(0x80u | sig); // signature for the testbench
  // nothing left to do: stop here (the testbench ends the simulation)
  while (1) { }
  return 0;
}
