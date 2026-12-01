"""Writes animated GIFs with only the standard library, for looking at sprite sheets.

A frame is a list of rows of (r, g, b) tuples; all frames share one palette, so they
may use at most 256 colors between them.
"""

import struct

MIN_CODE = 8                # LZW starts at 8 bit codes: one for each palette entry


def _lzw(indices):
    """The LZW-compressed pixel indices, as bytes."""
    clear, end = 1 << MIN_CODE, (1 << MIN_CODE) + 1
    out, bits, count = bytearray(), 0, 0
    size = MIN_CODE + 1

    def emit(code):
        nonlocal bits, count
        bits |= code << count
        count += size
        while count >= 8:
            out.append(bits & 255)
            bits >>= 8
            count -= 8

    table, next_code = {}, end + 1
    emit(clear)
    prefix = indices[0]
    for k in indices[1:]:
        key = (prefix, k)
        if key in table:
            prefix = table[key]
            continue
        emit(prefix)
        table[key] = next_code
        next_code += 1
        # the reader is one entry behind, so it widens its codes one code later
        if next_code > (1 << size) and size < 12:
            size += 1
        if next_code == 4096:           # full: start again
            emit(clear)
            table, next_code, size = {}, end + 1, MIN_CODE + 1
        prefix = k
    emit(prefix)
    emit(end)
    if count:
        out.append(bits & 255)
    return bytes(out)


def _unlzw(data, length):
    """Decompresses `_lzw`'s output, to check it."""
    clear, end = 1 << MIN_CODE, (1 << MIN_CODE) + 1
    pos, bits, count, size = 0, 0, 0, MIN_CODE + 1
    table = None
    out, previous = [], None
    while len(out) < length:
        while count < size:
            bits |= data[pos] << count
            pos += 1
            count += 8
        code = bits & ((1 << size) - 1)
        bits >>= size
        count -= size
        if code == clear:
            table = {i: [i] for i in range(clear)}
            size, previous = MIN_CODE + 1, None
            continue
        if code == end:
            break
        if previous is None:
            entry = table[code]
        else:
            entry = table[code] if code in table else table[previous] + [table[previous][0]]
            table[len(table) + 2] = table[previous] + [entry[0]]
            if len(table) + 2 == (1 << size) and size < 12:
                size += 1
        out.extend(entry)
        previous = code
    return out


def write(path, frames, delays, check=False):
    """`delays` in hundredths of a second, one per frame. Loops forever."""
    height, width = len(frames[0]), len(frames[0][0])
    colors = sorted({p for frame in frames for row in frame for p in row})
    assert len(colors) <= 256, "%d colors; at most 256" % len(colors)
    index = {c: i for i, c in enumerate(colors)}
    table = b"".join(bytes(c) for c in colors) + b"\0\0\0" * (256 - len(colors))

    with open(path, "wb") as f:
        f.write(b"GIF89a" + struct.pack("<HHBBB", width, height, 0xF7, 0, 0) + table)
        f.write(b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00")         # loop forever
        for frame, delay in zip(frames, delays):
            indices = [index[p] for row in frame for p in row]
            data = _lzw(indices)
            if check:
                assert _unlzw(data, len(indices)) == indices, "LZW round trip failed"
            f.write(b"\x21\xf9\x04\x00" + struct.pack("<H", delay) + b"\x00\x00")
            f.write(b"\x2c" + struct.pack("<HHHHB", 0, 0, width, height, 0))
            f.write(bytes([MIN_CODE]))
            for i in range(0, len(data), 255):
                block = data[i:i + 255]
                f.write(bytes([len(block)]) + block)
            f.write(b"\x00")
        f.write(b"\x3b")
