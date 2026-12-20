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
MARCH ?= rv32imc_zicsr_zifencei
MABI  ?= ilp32

CC      = $(RISCV_PREFIX)gcc
OBJCOPY = $(RISCV_PREFIX)objcopy
OBJDUMP = $(RISCV_PREFIX)objdump
SIZE    = $(RISCV_PREFIX)size

# NEORV32 framework pieces
COM  = $(NEORV32_HOME)/sw/common
LIB  = $(NEORV32_HOME)/sw/lib
LSRC = $(filter-out %/neorv32_newlib.c,$(wildcard $(LIB)/source/*.c))

# Memory map of the ASIC: IMEM 2 KB @ 0x00000000, DMEM 4 KB @ 0x80000000.
# UART0_SIM_MODE makes UART0 print straight to the simulator console.
CFLAGS  = -march=$(MARCH) -mabi=$(MABI) -Os -Wall -Wextra -g
CFLAGS += -ffunction-sections -fdata-sections -mstrict-align -mno-fdiv
CFLAGS += -I$(LIB)/include -DUART0_SIM_MODE
LDFLAGS = -nostartfiles -T $(COM)/neorv32.ld -Wl,--gc-sections
LDFLAGS += -Wl,--defsym,__neorv32_rom_size=2k -Wl,--defsym,__neorv32_ram_size=4k

# picolibc ships a specs file; newlib toolchains do not need one
ifneq ($(shell $(CC) -print-file-name=picolibc.specs 2>/dev/null),picolibc.specs)
SPECS = --specs=picolibc.specs
endif

.PHONY: all clean
all: imem.hex main.asm

build:
	mkdir -p build

build/main.elf: main.c $(LSRC) $(COM)/crt0.S | build
	$(CC) $(CFLAGS) $(SPECS) $(LDFLAGS) $(COM)/crt0.S main.c $(LSRC) -lgcc -o $@
	$(SIZE) $@

main.asm: build/main.elf
	$(OBJDUMP) -d -S $< > $@

imem.hex: build/main.elf
	$(OBJCOPY) -O binary $< build/main.bin
	python3 ../../scripts/sim/bin2hex.py build/main.bin $@ 512

clean:
	rm -rf build main.asm imem.hex
