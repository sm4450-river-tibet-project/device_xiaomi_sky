#!/usr/bin/env python3
"""Pack .dtbo files into a dtbo.img (Android boot image v0.1 / libufdt format)."""
import struct, sys

MAGIC, HDR_SIZE, ENTRY_SIZE, PAGE = 0xD7B7AB1E, 32, 32, 4096

def main(out, inputs):
    blobs = [open(p, "rb").read() for p in inputs]
    entries_off = HDR_SIZE
    data_off = entries_off + ENTRY_SIZE * len(blobs)
    total = data_off + sum(len(b) for b in blobs)

    buf = bytearray()
    buf += struct.pack(">8I", MAGIC, total, HDR_SIZE, ENTRY_SIZE,
                       len(blobs), entries_off, PAGE, 0)
    off = data_off
    for b in blobs:
        buf += struct.pack(">8I", len(b), off, 0, 0, 0, 0, 0, 0)
        off += len(b)
    for b in blobs:
        buf += b
    assert len(buf) == total, (len(buf), total)

    with open(out, "wb") as f:
        f.write(buf)
    print(f"   dtbo.img: {len(blobs)} entries, {total:,} bytes")

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
