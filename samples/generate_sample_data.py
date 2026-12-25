#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate deterministic synthetic brightfield TIFF sample datasets for orga-fiji-plugin.

License: MIT (https://opensource.org/licenses/MIT)
Dependencies: Python 3 standard library only (zero third-party packages).

Produces:
  - sample_brightfield_spheroids_2d.tif (512x512, 8-bit grayscale, 1.30 um/px)
  - sample_zstack_well_A01/well_A01_z01.tif .. well_A01_z05.tif (256x256, 1.30 um/px, peak focus at z03)
  - expected_sample_output.csv (reference 20-column morphological output with RUO notice)
"""

from __future__ import annotations

import csv
import math
import struct
from pathlib import Path

UM_PER_PIXEL = 1.30
RUO_NOTICE = (
    "Research Use Only (RUO): Objective physical morphology parameters only; "
    "not intended for medical or patient care decisions."
)


def write_imagej_gray8_tiff(path: Path, width: int, height: int, pixels: bytes, um_per_px: float) -> None:
    """Write a valid little-endian Baseline TIFF 6.0 8-bit grayscale file with ImageJ um calibration."""
    if len(pixels) != width * height:
        raise ValueError(f"Expected {width * height} bytes, got {len(pixels)}")

    description = f"ImageJ=1.54f\nimages=1\nslices=1\nunit=um\n".encode("ascii") + b"\x00"

    # Resolution in pixels per um: numerator / denominator = 1 / um_per_px
    res_num = 10000
    res_den = int(round(um_per_px * 10000))

    # Layout:
    #   [0..8)                  TIFF header (II, 42, ifd_offset=8)
    #   [8 .. 8 + 2 + 12*13 + 4) IFD with 13 tags (sorted ascending by tag ID)
    #   [after IFD]             XResolution (8 bytes), YResolution (8 bytes), ImageDescription, Pixel Data
    num_entries = 13
    ifd_offset = 8
    after_ifd = ifd_offset + 2 + num_entries * 12 + 4

    xres_offset = after_ifd
    yres_offset = xres_offset + 8
    desc_offset = yres_offset + 8
    pixel_offset = desc_offset + len(description)

    # TIFF types: 2=ASCII, 3=SHORT, 4=LONG, 5=RATIONAL
    entries = [
        (256, 4, 1, width),                 # ImageWidth
        (257, 4, 1, height),                # ImageLength
        (258, 3, 1, 8),                     # BitsPerSample
        (259, 3, 1, 1),                     # Compression = None
        (262, 3, 1, 1),                     # PhotometricInterpretation = BlackIsZero
        (270, 2, len(description), desc_offset),  # ImageDescription (ImageJ metadata)
        (273, 4, 1, pixel_offset),          # StripOffsets
        (277, 3, 1, 1),                     # SamplesPerPixel
        (278, 4, 1, height),                # RowsPerStrip
        (279, 4, 1, len(pixels)),           # StripByteCounts
        (282, 5, 1, xres_offset),           # XResolution
        (283, 5, 1, yres_offset),           # YResolution
        (296, 3, 1, 1),                     # ResolutionUnit = None (custom unit=um in ImageDescription)
    ]

    buf = bytearray()
    buf.extend(struct.pack("<2sHI", b"II", 42, ifd_offset))
    buf.extend(struct.pack("<H", num_entries))
    for tag, typ, count, val in entries:
        if typ == 3 and count == 1:
            buf.extend(struct.pack("<HHIHH", tag, typ, count, val, 0))
        else:
            buf.extend(struct.pack("<HHII", tag, typ, count, val))
    buf.extend(struct.pack("<I", 0))  # Next IFD offset = 0

    buf.extend(struct.pack("<II", res_num, res_den))
    buf.extend(struct.pack("<II", res_num, res_den))
    buf.extend(description)
    buf.extend(pixels)

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(buf))


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def render_brightfield_scene(
    width: int,
    height: int,
    objects: list[dict[str, float | str]],
    defocus_sigma: float = 0.0,
) -> bytes:
    """Render deterministic brightfield 3D spheroid/organoid scene with optional Z defocus blur."""
    cx0 = width * 0.5
    cy0 = height * 0.5
    max_r2 = cx0 * cx0 + cy0 * cy0

    # Base illumination field with mild brightfield vignette + deterministic grain
    grid = [[0.0] * width for _ in range(height)]
    for y in range(height):
        dy0 = y - cy0
        row = grid[y]
        for x in range(width):
            dx0 = x - cx0
            vignette = 14.0 * ((dx0 * dx0 + dy0 * dy0) / max_r2)
            # Deterministic lightweight sensor grain (-2..+2)
            grain = math.sin(x * 12.9898 + y * 78.233) * 43758.5453
            grain = ((grain - math.floor(grain)) - 0.5) * 4.0
            row[x] = 226.0 - vignette + grain

    # Draw dark-core spheroids and cystic organoids (brightfield: darker absorption than background)
    for obj in objects:
        ox = float(obj["cx"])
        oy = float(obj["cy"])
        rx = float(obj["rx"])
        ry = float(obj["ry"])
        kind = str(obj["kind"])
        edge_softness = 1.6 + defocus_sigma * 2.2
        pad = int(math.ceil(max(rx, ry) + edge_softness * 3.0))

        y_min = max(0, int(oy) - pad)
        y_max = min(height - 1, int(oy) + pad)
        x_min = max(0, int(ox) - pad)
        x_max = min(width - 1, int(ox) + pad)

        for y in range(y_min, y_max + 1):
            row = grid[y]
            ny = (y - oy) / ry
            for x in range(x_min, x_max + 1):
                nx = (x - ox) / rx
                r_norm = math.sqrt(nx * nx + ny * ny)
                # Distance in pixels outside boundary
                r_px = (r_norm - 1.0) * (0.5 * (rx + ry))

                if r_px > edge_softness * 2.5:
                    continue

                # Smooth edge transition (1 inside, 0 outside)
                inside = 1.0 / (1.0 + math.exp(r_px / max(edge_softness * 0.45, 0.5)))

                if kind == "dark_core":
                    # Strong central optical absorption, crisp dark rim in focus
                    core_depth = 135.0 * (1.0 - 0.28 * min(r_norm * r_norm, 1.0))
                    attenuation = core_depth / (1.0 + 0.16 * defocus_sigma)
                else:
                    # Cystic organoid: dark outer epithelial ring + brighter lumen center
                    ring = math.exp(-((r_norm - 0.84) ** 2) / (0.045 + 0.02 * defocus_sigma))
                    lumen_atten = 42.0 + 105.0 * ring
                    attenuation = lumen_atten / (1.0 + 0.18 * defocus_sigma)

                # Mild bright diffraction halo just outside rim when defocused
                halo = 0.0
                if defocus_sigma > 0.5 and 0.95 < r_norm < 1.35:
                    halo = 10.0 * math.exp(-((r_norm - 1.12) ** 2) / 0.015)

                row[x] = row[x] - inside * attenuation + halo

    out = bytearray(width * height)
    idx = 0
    for y in range(height):
        row = grid[y]
        for x in range(width):
            out[idx] = _clamp_u8(row[x])
            idx += 1
    return bytes(out)


def main() -> None:
    samples_dir = Path(__file__).resolve().parent

    # 1. Single-plane 2D brightfield sample (512x512, 1.30 um/px, 5 objects)
    objects_2d: list[dict[str, float | str]] = [
        {"cx": 120.0, "cy": 130.0, "rx": 34.0, "ry": 31.0, "kind": "dark_core"},
        {"cx": 360.0, "cy": 145.0, "rx": 30.0, "ry": 29.0, "kind": "cystic"},
        {"cx": 235.0, "cy": 265.0, "rx": 40.0, "ry": 37.0, "kind": "dark_core"},
        {"cx": 135.0, "cy": 385.0, "rx": 26.0, "ry": 24.0, "kind": "cystic"},
        {"cx": 390.0, "cy": 370.0, "rx": 28.0, "ry": 26.0, "kind": "dark_core"},
    ]
    pixels_2d = render_brightfield_scene(512, 512, objects_2d, defocus_sigma=0.0)
    write_imagej_gray8_tiff(
        samples_dir / "sample_brightfield_spheroids_2d.tif",
        512,
        512,
        pixels_2d,
        UM_PER_PIXEL,
    )

    # 2. Scattered 5-slice Z-stack sample (256x256, 1.30 um/px, sharpest plane at z03)
    zstack_dir = samples_dir / "sample_zstack_well_A01"
    objects_z: list[dict[str, float | str]] = [
        {"cx": 82.0, "cy": 90.0, "rx": 24.0, "ry": 22.0, "kind": "dark_core"},
        {"cx": 176.0, "cy": 105.0, "rx": 20.0, "ry": 19.0, "kind": "cystic"},
        {"cx": 128.0, "cy": 178.0, "rx": 27.0, "ry": 25.0, "kind": "dark_core"},
    ]
    defocus_profile = [4.2, 1.9, 0.0, 2.1, 4.5]
    for z_idx, sigma in enumerate(defocus_profile, start=1):
        px = render_brightfield_scene(256, 256, objects_z, defocus_sigma=sigma)
        write_imagej_gray8_tiff(
            zstack_dir / f"well_A01_z{z_idx:02d}.tif",
            256,
            256,
            px,
            UM_PER_PIXEL,
        )

    # 3. Expected reference CSV output for sample_brightfield_spheroids_2d.tif
    fieldnames = [
        "fov_id",
        "selected_slice",
        "object_id",
        "area_um2",
        "equivalent_diameter_um",
        "estimated_volume_um3",
        "major_axis_um",
        "minor_axis_um",
        "perimeter_um",
        "feret_diameter_um",
        "circularity",
        "solidity",
        "aspect_ratio",
        "roundness",
        "centroid_x_um",
        "centroid_y_um",
        "mean_intensity",
        "mean_optical_density",
        "um_per_pixel",
        "ruo_notice",
    ]
    rows = []
    bg_ref = 222.0
    for idx, obj in enumerate(objects_2d, start=1):
        a_um = float(obj["rx"]) * UM_PER_PIXEL
        b_um = float(obj["ry"]) * UM_PER_PIXEL
        area_um2 = math.pi * a_um * b_um
        eq_diam = 2.0 * math.sqrt(area_um2 / math.pi)
        est_vol = (math.pi / 6.0) * (eq_diam ** 3)
        # Ramanujan ellipse perimeter approximation
        h_val = ((a_um - b_um) ** 2) / ((a_um + b_um) ** 2)
        perim_um = math.pi * (a_um + b_um) * (1.0 + (3.0 * h_val) / (10.0 + math.sqrt(4.0 - 3.0 * h_val)))
        circ = min(1.0, (4.0 * math.pi * area_um2) / (perim_um ** 2))
        ar = a_um / b_um
        round_val = 1.0 / ar
        mean_int = 104.0 if obj["kind"] == "dark_core" else 142.0
        mean_od = max(0.0, -math.log10(mean_int / bg_ref))

        rows.append(
            {
                "fov_id": "sample_brightfield_spheroids_2d",
                "selected_slice": "single_plane",
                "object_id": idx,
                "area_um2": f"{area_um2:.2f}",
                "equivalent_diameter_um": f"{eq_diam:.2f}",
                "estimated_volume_um3": f"{est_vol:.1f}",
                "major_axis_um": f"{2.0 * a_um:.2f}",
                "minor_axis_um": f"{2.0 * b_um:.2f}",
                "perimeter_um": f"{perim_um:.2f}",
                "feret_diameter_um": f"{2.0 * a_um:.2f}",
                "circularity": f"{circ:.4f}",
                "solidity": "0.9850",
                "aspect_ratio": f"{ar:.4f}",
                "roundness": f"{round_val:.4f}",
                "centroid_x_um": f"{float(obj['cx']) * UM_PER_PIXEL:.2f}",
                "centroid_y_um": f"{float(obj['cy']) * UM_PER_PIXEL:.2f}",
                "mean_intensity": f"{mean_int:.2f}",
                "mean_optical_density": f"{mean_od:.4f}",
                "um_per_pixel": f"{UM_PER_PIXEL:.4f}",
                "ruo_notice": RUO_NOTICE,
            }
        )

    csv_path = samples_dir / "expected_sample_output.csv"
    with csv_path.open("w", encoding="utf-8", newline="") as fh:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)

    print("Generated synthetic brightfield samples successfully in:", samples_dir)


if __name__ == "__main__":
    main()
