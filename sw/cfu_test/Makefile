# =============================================================================
# NEORV32 Workshop - CFU test firmware
# -----------------------------------------------------------------------------
#   make          build build/main.elf, main.asm (listing) and imem.hex
#   make clean    remove build output
#
# Uses the NEORV32 v1.13.9 start-up code, linker script and driver library from
# third_party/neorv32/sw, but not its newlib syscall shim, so it links with
# either newlib (xPack riscv-none-elf) or picolibc (Ubuntu gcc-riscv64-unknown-elf).
#
#   make RISCV_PREFIX=riscv-none-elf-      # xPack toolchain
# =============================================================================

NEORV32_HOME ?= ../../third_party/neorv32
RISCV_PREFIX ?= riscv64-unknown-elf-

# ISA must match rtl/top/neorv32_asic_top.vhd: RV32IMC + Zicsr + Zicntr
# (the CFU instructions need no -march flag: .insn encodes them directly)
MARCH ?= rv32imc_zicsr_zifencei
MABI  ?= ilp32

CC      = $(RISCV_PREFIX)gcc
OBJCOPY = $(RISCV_PREFIX)objcopy
OBJDUMP = $(RISCV_PREFIX)objdump
SIZE    = $(RISCV_PREFIX)size

# NEORV32 framework pieces
#   COM: start-up code crt0.S and the linker script neorv32.ld
#   LIB: the driver library (UART, GPIO, CSR helpers), compiled in as source
COM  = $(NEORV32_HOME)/sw/common
LIB  = $(NEORV32_HOME)/sw/lib
LSRC = $(filter-out %/neorv32_newlib.c,$(wildcard $(LIB)/source/*.c))

# Memory map of the ASIC: IMEM 2 KB @ 0x00000000, DMEM 4 KB @ 0x80000000.
# UART0_SIM_MODE makes UART0 print straight to the simulator console.
# -Os: optimise for size (the image must fit in 2 KB); -mstrict-align: no
# unaligned loads/stores; -ffunction-sections + --gc-sections: drop every
# unused function of the driver library
CFLAGS  = -march=$(MARCH) -mabi=$(MABI) -Os -Wall -Wextra -g
CFLAGS += -ffunction-sections -fdata-sections -mstrict-align -mno-fdiv
CFLAGS += -I$(LIB)/include -DUART0_SIM_MODE
LDFLAGS = -nostartfiles -T $(COM)/neorv32.ld -Wl,--gc-sections
# tell the linker script the real memory sizes: 2 KB IMEM ("rom"), 4 KB DMEM
LDFLAGS += -Wl,--defsym,__neorv32_rom_size=2k -Wl,--defsym,__neorv32_ram_size=4k

# picolibc ships a specs file; newlib toolchains do not need one
ifneq ($(shell $(CC) -print-file-name=picolibc.specs 2>/dev/null),picolibc.specs)
SPECS = --specs=picolibc.specs
endif

.PHONY: all clean
all: imem.hex main.asm

build:
	mkdir -p build

# compile and link in one step; size prints the image size (text = code)
build/main.elf: main.c $(LSRC) $(COM)/crt0.S | build
	$(CC) $(CFLAGS) $(SPECS) $(LDFLAGS) $(COM)/crt0.S main.c $(LSRC) -lgcc -o $@
	$(SIZE) $@

# disassembly with C source interleaved: find the .insn lines of the CFU
main.asm: build/main.elf
	$(OBJDUMP) -d -S $< > $@

# raw binary -> one 32-bit hex word per line, padded to 512 words: the format
# the IMEM simulation model reads (sim/models/saed32_sram_models.vhd)
imem.hex: build/main.elf
	$(OBJCOPY) -O binary $< build/main.bin
	python3 ../../scripts/sim/bin2hex.py build/main.bin $@ 512

clean:
	rm -rf build main.asm imem.hex
