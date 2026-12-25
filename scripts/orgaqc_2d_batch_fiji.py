# -*- coding: utf-8 -*-
# ==============================================================================
# OrgaQC 2D Brightfield Spheroid / Organoid Batch Script for Fiji (Jython)
# License: MIT (https://opensource.org/licenses/MIT)
# Repository: orga-fiji-plugin (Standalone Open-Source Local Synergy Tool)
#
# Usage inside Fiji:
#   1. Open Fiji -> File -> New -> Script...
#   2. Language -> Python (Jython)
#   3. Open this file and click Run (supports GUI dialog via #@ parameters
#      as well as Fiji --headless CLI execution).
#
# Zero external dependencies: uses ONLY native ImageJ / Fiji `ij.*` APIs
# (no third-party format plugins, no network calls).
#
# Research Use Only (RUO):
#   Objective physical morphological measurements only; not intended for
#   medical or patient care decisions.
# ==============================================================================

#@ File (label="Input folder (2D images or scattered Z-stack subfolders)", style="directory") input_dir
#@ File (label="Output folder for CSV & QC overlays", style="directory") output_dir
#@ Float (label="Fallback pixel size if uncalibrated (um/px)", value=1.30, stepSize=0.05) fallback_um_per_px
#@ Boolean (label="Force fallback pixel size on all images", value=false) force_um_per_px
#@ String (label="Auto-threshold method", choices={"Otsu", "Triangle", "Default", "Huang", "Yen", "MinError"}, value="Otsu") threshold_method
#@ Integer (label="Background rolling ball radius (px)", value=60, min=0, max=500) rolling_ball_px
#@ Float (label="Gaussian blur sigma (px)", value=1.5, stepSize=0.25) blur_sigma
#@ Float (label="Min object area (um^2)", value=500.0, stepSize=50.0) min_area_um2
#@ Float (label="Max object area (um^2)", value=2000000.0, stepSize=10000.0) max_area_um2
#@ Float (label="Min circularity (0-1)", value=0.25, stepSize=0.05) min_circularity
#@ Boolean (label="Apply watershed split for touching spheroids", value=true) use_watershed
#@ Boolean (label="Exclude objects touching border", value=true) exclude_edges
#@ Boolean (label="Save QC overlay PNGs", value=true) save_overlays

from __future__ import division, print_function

import csv
import math
import os
import re
import sys

from java.awt import Color, Font

from ij import IJ, ImagePlus, Prefs
from ij.measure import Calibration, Measurements, ResultsTable
from ij.plugin.filter import ParticleAnalyzer
from ij.plugin.frame import RoiManager

RUO_NOTICE = (
    "Research Use Only (RUO): Objective physical morphology parameters only; "
    "not intended for medical or patient care decisions."
)

SUPPORTED_EXTENSIONS = (".tif", ".tiff", ".png", ".jpg", ".jpeg")
Z_SLICE_RE = re.compile(r"[_-]z\d+$", re.IGNORECASE)


def is_supported_image(filename):
    low = filename.lower()
    if low.endswith("_qc_overlay.png"):
        return False
    return low.endswith(SUPPORTED_EXTENSIONS)


def strip_extension(filename):
    root, _ = os.path.splitext(filename)
    return root


def extract_z_group_key(filename):
    base = strip_extension(filename)
    return Z_SLICE_RE.sub("", base)


def resolve_um_per_px(imp, fallback, force_fallback):
    if force_fallback:
        return float(fallback)
    cal = imp.getCalibration()
    if cal is not None and cal.pixelWidth > 0:
        unit = (cal.getUnit() or "").strip().lower()
        if unit in ("um", "micron", "microns", u"\u00b5m", u"\u03bcm"):
            return float(cal.pixelWidth)
        if unit == "mm":
            return float(cal.pixelWidth) * 1000.0
        if unit == "nm":
            return float(cal.pixelWidth) / 1000.0
    return float(fallback)


def compute_focus_score(imp):
    dup = imp.duplicate()
    if dup.getBitDepth() == 24:
        IJ.run(dup, "8-bit", "")
    IJ.run(dup, "Find Edges", "")
    stats = dup.getProcessor().getStatistics()
    dup.close()
    return float(stats.stdDev)


def estimate_background_p90(imp):
    hist = imp.getProcessor().getHistogram()
    total = sum(hist)
    if total <= 0:
        return 220.0
    target = total * 0.90
    acc = 0
    for idx, count in enumerate(hist):
        acc += count
        if acc >= target:
            return float(max(idx, 1))
    return 220.0


def to_8bit_grayscale(imp):
    if imp.getBitDepth() == 24:
        IJ.run(imp, "8-bit", "")
    elif imp.getBitDepth() in (16, 32):
        IJ.run(imp, "Enhance Contrast", "saturated=0.1")
        IJ.run(imp, "8-bit", "")
    return imp


def select_best_plane_from_files(file_paths):
    if len(file_paths) == 1:
        imp = IJ.openImage(file_paths[0])
        if imp is None:
            raise RuntimeError("Failed to open image: %s" % file_paths[0])
        n_slices = imp.getStackSize()
        if n_slices > 1:
            best_idx = 1
            best_score = -1.0
            for idx in range(1, n_slices + 1):
                imp.setSlice(idx)
                plane = ImagePlus("slice_%03d" % idx, imp.getProcessor().duplicate())
                score = compute_focus_score(plane)
                plane.close()
                if score > best_score:
                    best_score = score
                    best_idx = idx
            imp.setSlice(best_idx)
            selected = ImagePlus("work_raw", imp.getProcessor().duplicate())
            selected.setCalibration(imp.getCalibration().copy())
            imp.close()
            slice_label = "%s#slice_%03d" % (os.path.basename(file_paths[0]), best_idx)
            return selected, "tiff_zstack", n_slices, slice_label, best_score
        score = compute_focus_score(imp)
        return imp, "single_2d", 1, os.path.basename(file_paths[0]), score

    best_path = file_paths[0]
    best_score = -1.0
    for path in file_paths:
        imp = IJ.openImage(path)
        if imp is None:
            continue
        score = compute_focus_score(imp)
        imp.close()
        if score > best_score:
            best_score = score
            best_path = path
    best_imp = IJ.openImage(best_path)
    if best_imp is None:
        raise RuntimeError("Failed to open selected best-focus image: %s" % best_path)
    return (
        best_imp,
        "scattered_zstack",
        len(file_paths),
        os.path.basename(best_path),
        best_score,
    )


def analyze_fov(fov_id, file_paths, cfg, overlay_dir):
    raw_imp, source_type, slice_count, selected_slice, focus_score = select_best_plane_from_files(
        file_paths
    )
    um_per_px = resolve_um_per_px(
        raw_imp, cfg["fallback_um_per_px"], cfg["force_um_per_px"]
    )
    to_8bit_grayscale(raw_imp)

    cal = Calibration()
    cal.pixelWidth = um_per_px
    cal.pixelHeight = um_per_px
    cal.setUnit("um")
    raw_imp.setCalibration(cal)
    bg_intensity = estimate_background_p90(raw_imp)

    mask_imp = raw_imp.duplicate()
    if cfg["rolling_ball_px"] > 0:
        IJ.run(mask_imp, "Subtract Background...", "rolling=%d light" % cfg["rolling_ball_px"])
    if cfg["blur_sigma"] > 0:
        IJ.run(mask_imp, "Gaussian Blur...", "sigma=%.3f" % cfg["blur_sigma"])

    prev_black_bg = Prefs.blackBackground
    Prefs.blackBackground = True
    try:
        IJ.setAutoThreshold(mask_imp, cfg["threshold_method"])
        IJ.run(mask_imp, "Convert to Mask", "")
        IJ.run(mask_imp, "Fill Holes", "")
        IJ.run(mask_imp, "Open", "")
        if cfg["use_watershed"]:
            IJ.run(mask_imp, "Watershed", "")
    finally:
        Prefs.blackBackground = prev_black_bg

    rt = ResultsTable()
    rm = RoiManager(False)
    ParticleAnalyzer.setRoiManager(rm)

    options = ParticleAnalyzer.SHOW_NONE | ParticleAnalyzer.ADD_TO_MANAGER
    if cfg["exclude_edges"]:
        options |= ParticleAnalyzer.EXCLUDE_EDGE_PARTICLES

    measurements = (
        Measurements.AREA
        | Measurements.MEAN
        | Measurements.STD_DEV
        | Measurements.CENTROID
        | Measurements.PERIMETER
        | Measurements.ELLIPSE
        | Measurements.SHAPE_DESCRIPTORS
        | Measurements.FERET
    )

    min_px = float(cfg["min_area_um2"]) / (um_per_px * um_per_px)
    max_px = float(cfg["max_area_um2"]) / (um_per_px * um_per_px)

    pa = ParticleAnalyzer(
        options,
        measurements,
        rt,
        min_px,
        max_px,
        float(cfg["min_circularity"]),
        1.0,
    )
    pa.analyze(mask_imp)

    rois = rm.getRoisAsArray()
    obj_rows = []
    total_area = 0.0
    total_vol = 0.0
    sum_eq_diam = 0.0
    sum_circ = 0.0

    for idx, roi in enumerate(rois):
        raw_imp.setRoi(roi)
        stats = raw_imp.getStatistics(measurements)
        area_um2 = float(stats.area)
        eq_diam_um = 2.0 * math.sqrt(area_um2 / math.pi) if area_um2 > 0 else 0.0
        est_vol_um3 = (math.pi / 6.0) * (eq_diam_um ** 3)
        major_um = float(rt.getValue("Major", idx)) if idx < rt.size() else eq_diam_um
        minor_um = float(rt.getValue("Minor", idx)) if idx < rt.size() else eq_diam_um
        perim_um = float(rt.getValue("Perim.", idx)) if idx < rt.size() else 0.0
        feret_um = float(rt.getValue("Feret", idx)) if idx < rt.size() else eq_diam_um
        circ = float(rt.getValue("Circ.", idx)) if idx < rt.size() else 0.0
        solidity = float(rt.getValue("Solidity", idx)) if idx < rt.size() else 0.0
        ar = float(rt.getValue("AR", idx)) if idx < rt.size() else 1.0
        round_val = float(rt.getValue("Round", idx)) if idx < rt.size() else 0.0
        cx_um = float(stats.xCentroid)
        cy_um = float(stats.yCentroid)
        mean_int = float(stats.mean)
        mean_od = max(0.0, -math.log10(max(mean_int, 1.0) / bg_intensity))

        total_area += area_um2
        total_vol += est_vol_um3
        sum_eq_diam += eq_diam_um
        sum_circ += circ

        obj_rows.append(
            {
                "fov_id": fov_id,
                "selected_slice": selected_slice,
                "object_id": idx + 1,
                "area_um2": round(area_um2, 2),
                "equivalent_diameter_um": round(eq_diam_um, 2),
                "estimated_volume_um3": round(est_vol_um3, 1),
                "major_axis_um": round(major_um, 2),
                "minor_axis_um": round(minor_um, 2),
                "perimeter_um": round(perim_um, 2),
                "feret_diameter_um": round(feret_um, 2),
                "circularity": round(circ, 4),
                "solidity": round(solidity, 4),
                "aspect_ratio": round(ar, 4),
                "roundness": round(round_val, 4),
                "centroid_x_um": round(cx_um, 2),
                "centroid_y_um": round(cy_um, 2),
                "mean_intensity": round(mean_int, 2),
                "mean_optical_density": round(mean_od, 4),
                "um_per_pixel": round(um_per_px, 4),
                "ruo_notice": RUO_NOTICE,
            }
        )

    raw_imp.deleteRoi()
    n_obj = len(obj_rows)
    summary_row = {
        "fov_id": fov_id,
        "source_type": source_type,
        "slice_count": slice_count,
        "selected_slice": selected_slice,
        "focus_score": round(focus_score, 3),
        "object_count": n_obj,
        "total_area_um2": round(total_area, 2),
        "mean_area_um2": round(total_area / n_obj, 2) if n_obj > 0 else 0.0,
        "mean_equivalent_diameter_um": round(sum_eq_diam / n_obj, 2) if n_obj > 0 else 0.0,
        "total_estimated_volume_um3": round(total_vol, 1),
        "mean_circularity": round(sum_circ / n_obj, 4) if n_obj > 0 else 0.0,
        "um_per_pixel": round(um_per_px, 4),
        "threshold_method": cfg["threshold_method"],
        "ruo_notice": RUO_NOTICE,
    }

    if cfg["save_overlays"] and overlay_dir:
        qc_imp = raw_imp.duplicate()
        IJ.run(qc_imp, "RGB Color", "")
        ip = qc_imp.getProcessor()
        ip.setColor(Color(255, 107, 53))
        ip.setLineWidth(2)
        ip.setFont(Font("SansSerif", Font.BOLD, 12))
        for idx, roi in enumerate(rois):
            ip.draw(roi)
            cx_px = int(round(obj_rows[idx]["centroid_x_um"] / um_per_px))
            cy_px = int(round(obj_rows[idx]["centroid_y_um"] / um_per_px))
            ip.drawString(str(idx + 1), max(0, cx_px - 4), max(12, cy_px + 4))
        IJ.saveAs(qc_imp, "PNG", os.path.join(overlay_dir, "%s_qc_overlay.png" % fov_id))
        qc_imp.close()

    mask_imp.close()
    raw_imp.close()
    rm.close()
    return summary_row, obj_rows


def discover_fov_groups(in_path):
    groups = []
    entries = sorted(os.listdir(in_path))
    top_images = []

    for name in entries:
        full = os.path.join(in_path, name)
        if os.path.isdir(full):
            sub_imgs = [
                os.path.join(full, fn)
                for fn in sorted(os.listdir(full))
                if os.path.isfile(os.path.join(full, fn)) and is_supported_image(fn)
            ]
            if sub_imgs:
                groups.append((name, sub_imgs))
        elif os.path.isfile(full) and is_supported_image(name):
            top_images.append(name)

    if top_images:
        z_hits = sum(1 for fn in top_images if Z_SLICE_RE.search(strip_extension(fn)))
        if z_hits >= 2:
            bucket = {}
            order = []
            for fn in top_images:
                key = extract_z_group_key(fn)
                if key not in bucket:
                    bucket[key] = []
                    order.append(key)
                bucket[key].append(os.path.join(in_path, fn))
            for key in order:
                groups.append((key, bucket[key]))
        else:
            for fn in top_images:
                groups.append((strip_extension(fn), [os.path.join(in_path, fn)]))
    return groups


def write_csv(filepath, fieldnames, rows):
    if sys.version_info[0] < 3:
        fh = open(filepath, "wb")
    else:
        fh = open(filepath, "w", encoding="utf-8", newline="")
    try:
        writer = csv.DictWriter(fh, fieldnames=fieldnames)
        writer.writeheader()
        for row in rows:
            writer.writerow(row)
    finally:
        fh.close()


def run_batch():
    in_path = input_dir.getAbsolutePath()
    out_path = output_dir.getAbsolutePath()
    if not os.path.exists(out_path):
        os.makedirs(out_path)
    overlay_dir = os.path.join(out_path, "qc_overlays")
    if save_overlays and not os.path.exists(overlay_dir):
        os.makedirs(overlay_dir)

    cfg = {
        "fallback_um_per_px": float(fallback_um_per_px),
        "force_um_per_px": bool(force_um_per_px),
        "threshold_method": str(threshold_method),
        "rolling_ball_px": int(rolling_ball_px),
        "blur_sigma": float(blur_sigma),
        "min_area_um2": float(min_area_um2),
        "max_area_um2": float(max_area_um2),
        "min_circularity": float(min_circularity),
        "use_watershed": bool(use_watershed),
        "exclude_edges": bool(exclude_edges),
        "save_overlays": bool(save_overlays),
    }

    if cfg["fallback_um_per_px"] <= 0:
        raise ValueError("Invalid parameter: fallback_um_per_px must be > 0.")

    groups = discover_fov_groups(in_path)
    summary_rows = []
    object_rows = []

    for fov_id, paths in groups:
        s_row, o_rows = analyze_fov(fov_id, paths, cfg, overlay_dir)
        summary_rows.append(s_row)
        object_rows.extend(o_rows)

    obj_fields = [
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
    sum_fields = [
        "fov_id",
        "source_type",
        "slice_count",
        "selected_slice",
        "focus_score",
        "object_count",
        "total_area_um2",
        "mean_area_um2",
        "mean_equivalent_diameter_um",
        "total_estimated_volume_um3",
        "mean_circularity",
        "um_per_pixel",
        "threshold_method",
        "ruo_notice",
    ]

    write_csv(os.path.join(out_path, "objects_metrics.csv"), obj_fields, object_rows)
    write_csv(os.path.join(out_path, "summary_fov_metrics.csv"), sum_fields, summary_rows)

    print("============================================================")
    print("[OrgaQC 2D Fiji Jython] Processed %d FOV(s), %d object(s)." % (len(summary_rows), len(object_rows)))
    print("  Objects CSV : %s" % os.path.join(out_path, "objects_metrics.csv"))
    print("  Summary CSV : %s" % os.path.join(out_path, "summary_fov_metrics.csv"))
    print("  Upgrade for 3D Matrigel Z-stacks, 96/384-well plates & 4PL IC50: https://vision.orgaqc.com")
    print("  %s" % RUO_NOTICE)
    print("============================================================")


if __name__ in ("__main__", "__builtin__"):
    run_batch()
