#!/usr/bin/env python3
"""Generate the Chiku Toolbox app icon (1024x1024 PNG) at build time.

The icon is drawn from simple shapes with the Python standard library only,
so no binary asset needs to live in the repository and no third-party
packages are required on macOS or CI.

Design (original): a purple gradient rounded square with a white wrench —
a ring head plus a diagonal handle — echoing a toolbox motif.
"""

import math
import os
import struct
import sys
import zlib

SIZE = 1024

# Rounded-square tile geometry (macOS-style inset).
TILE_INSET = 64.0
TILE_RADIUS = 200.0

# Gradient stops (top -> bottom), purple.
TOP = (0x5B, 0x4B, 0xDB)
BOTTOM = (0x7B, 0x4F, 0xC9)

# Wrench geometry.
RING_CENTER = (512.0, 440.0)
RING_OUTER = 190.0
RING_INNER = 122.0
# Handle: a rotated rectangle running down-right from the ring.
HANDLE_CENTER = (620.0, 640.0)
HANDLE_LENGTH = 360.0  # along the diagonal
HANDLE_WIDTH = 150.0
HANDLE_ANGLE = math.radians(45.0)  # direction of the handle's long axis


def clamp01(v):
    return 0.0 if v < 0.0 else 1.0 if v > 1.0 else v


def coverage(signed_distance):
    """Anti-aliased coverage from a signed distance (negative = inside)."""
    return clamp01(0.5 - signed_distance)


def rounded_rect_sd(x, y):
    half = SIZE / 2.0 - TILE_INSET
    qx = abs(x - SIZE / 2.0) - (half - TILE_RADIUS)
    qy = abs(y - SIZE / 2.0) - (half - TILE_RADIUS)
    ax = max(qx, 0.0)
    ay = max(qy, 0.0)
    return math.hypot(ax, ay) + min(max(qx, qy), 0.0) - TILE_RADIUS


def wrench_sd(x, y):
    # Ring (annulus).
    d_center = math.hypot(x - RING_CENTER[0], y - RING_CENTER[1])
    ring = abs(d_center - (RING_OUTER + RING_INNER) / 2.0) - (
        RING_OUTER - RING_INNER
    ) / 2.0
    # Handle (rotated rectangle).
    dx = x - HANDLE_CENTER[0]
    dy = y - HANDLE_CENTER[1]
    cos_a = math.cos(HANDLE_ANGLE)
    sin_a = math.sin(HANDLE_ANGLE)
    along = dx * cos_a + dy * sin_a
    across = -dx * sin_a + dy * cos_a
    qx = abs(along) - HANDLE_LENGTH / 2.0
    qy = abs(across) - HANDLE_WIDTH / 2.0
    handle = math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0)
    return min(ring, handle)


def render():
    rows = []
    for py in range(SIZE):
        y = py + 0.5
        t = py / (SIZE - 1)
        bg = tuple(round(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
        row = bytearray()
        row.append(0)  # PNG filter type: none
        for px in range(SIZE):
            x = px + 0.5
            tile_cov = coverage(rounded_rect_sd(x, y))
            if tile_cov <= 0.0:
                row += b"\x00\x00\x00\x00"
                continue
            wrench_cov = coverage(wrench_sd(x, y))
            r = round(bg[0] + (255 - bg[0]) * wrench_cov)
            g = round(bg[1] + (255 - bg[1]) * wrench_cov)
            b = round(bg[2] + (255 - bg[2]) * wrench_cov)
            row += bytes((r, g, b, round(255 * tile_cov)))
        rows.append(bytes(row))
    return b"".join(rows)


def png_chunk(tag, data):
    chunk = struct.pack(">I", len(data)) + tag + data
    chunk += struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    return chunk


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "Assets",
        "AppIcon.png",
    )
    os.makedirs(os.path.dirname(out), exist_ok=True)
    ihdr = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0)  # RGBA
    png = (
        b"\x89PNG\r\n\x1a\n"
        + png_chunk(b"IHDR", ihdr)
        + png_chunk(b"IDAT", zlib.compress(render(), 9))
        + png_chunk(b"IEND", b"")
    )
    with open(out, "wb") as fh:
        fh.write(png)
    print(f"Wrote {out} ({len(png)} bytes)")


if __name__ == "__main__":
    main()
