#!/usr/bin/env python3
"""Convert a raw little-endian binary into one 32-bit hex word per line.

usage: bin2hex.py <in.bin> <out.hex> <max_words>
Pads the image with zero words up to <max_words>; fails if the image is larger.
"""
import sys

def main() -> int:
    if len(sys.argv) != 4:
        print(__doc__)
        return 2
    src, dst, max_words = sys.argv[1], sys.argv[2], int(sys.argv[3])
    data = open(src, "rb").read()
    data += b"\x00" * (-len(data) % 4)
    words = [int.from_bytes(data[i:i + 4], "little") for i in range(0, len(data), 4)]
    if len(words) > max_words:
        print(f"bin2hex: image is {len(words)*4} bytes, IMEM holds {max_words*4} bytes", file=sys.stderr)
        return 1
    words += [0] * (max_words - len(words))
    with open(dst, "w") as f:
        f.write("".join(f"{w:08X}\n" for w in words))
    print(f"bin2hex: {len(data)} bytes of code -> {dst} ({max_words} words)")
    return 0

if __name__ == "__main__":
    sys.exit(main())
