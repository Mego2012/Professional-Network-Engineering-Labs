#!/usr/bin/env python3
"""Security+ lab 01-09: least-significant-bit steganography in a 24-bit BMP (standard library only).

  stego_lsb.py cover <out.bmp>                 create a synthetic 256x128 gradient cover image
  stego_lsb.py hide <in.bmp> <out.bmp> <text>  hide UTF-8 text (length-prefixed) in the blue-channel LSBs
  stego_lsb.py reveal <in.bmp>                 extract the hidden text
  stego_lsb.py lsbstats <in.bmp>               share of 1-bits in blue LSBs per 1/8 of the image (detection aid)

Steganography hides the EXISTENCE of data; it is obfuscation, not encryption - encrypt before hiding.
"""
from __future__ import annotations

import struct
import sys

W, H = 256, 128


def write_bmp(path: str, px: bytearray, w: int = W, h: int = H) -> None:
    row = (w * 3 + 3) & ~3
    size = 54 + row * h
    hdr = b"BM" + struct.pack("<IHHI", size, 0, 0, 54) + struct.pack("<IiiHHIIiiII", 40, w, h, 1, 24, 0, row * h,
                                                                     2835, 2835, 0, 0)
    with open(path, "wb") as fh:
        fh.write(hdr)
        for y in range(h):
            line = px[y * w * 3:(y + 1) * w * 3]
            fh.write(line + b"\0" * (row - w * 3))


def read_bmp(path: str) -> tuple[bytearray, int, int]:
    data = open(path, "rb").read()
    off, = struct.unpack_from("<I", data, 10)
    w, h = struct.unpack_from("<ii", data, 18)
    row = (w * 3 + 3) & ~3
    px = bytearray()
    for y in range(h):
        px += data[off + y * row: off + y * row + w * 3]
    return px, w, h


def cover(path: str) -> None:
    px = bytearray()
    for y in range(H):
        for x in range(W):
            px += bytes(((x + y) % 256, (x * 2) % 256, (y * 2 + (x * 7 + y * 13) % 5) % 256))   # B, G, R
    write_bmp(path, px)


def hide(src: str, dst: str, text: str) -> None:
    px, w, h = read_bmp(src)
    payload = struct.pack(">I", len(text.encode())) + text.encode()
    bits = [(b >> (7 - i)) & 1 for b in payload for i in range(8)]
    if len(bits) > w * h:
        sys.exit("message too long for this cover")
    for i, bit in enumerate(bits):
        px[i * 3] = (px[i * 3] & 0xFE) | bit       # blue channel of pixel i
    write_bmp(dst, px, w, h)
    print(f"hid {len(payload)} bytes in {len(bits)} pixels ({100 * len(bits) / (w * h):.1f}% of the image)")


def reveal(src: str) -> None:
    px, w, h = read_bmp(src)

    def byte(n: int) -> int:
        return sum((px[(n * 8 + i) * 3] & 1) << (7 - i) for i in range(8))
    length = struct.unpack(">I", bytes(byte(n) for n in range(4)))[0]
    if length > (w * h) // 8:
        print("no plausible payload")
        return
    print(bytes(byte(n) for n in range(4, 4 + length)).decode(errors="replace"))


def lsbstats(src: str) -> None:
    px, w, h = read_bmp(src)
    n = w * h
    part = n // 8
    print(" ".join(f"{sum(px[i * 3] & 1 for i in range(k * part, (k + 1) * part)) / part:.2f}" for k in range(8)))


def main(argv: list[str]) -> int:
    if argv[:1] == ["cover"] and len(argv) == 2:
        cover(argv[1])
    elif argv[:1] == ["hide"] and len(argv) == 4:
        hide(*argv[1:])
    elif argv[:1] == ["reveal"] and len(argv) == 2:
        reveal(argv[1])
    elif argv[:1] == ["lsbstats"] and len(argv) == 2:
        lsbstats(argv[1])
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
