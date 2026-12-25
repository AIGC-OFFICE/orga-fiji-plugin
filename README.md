<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/orgaqc-logo-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="./assets/orgaqc-logo.svg" />
  <img alt="OrgaQC" src="./assets/orgaqc-logo.svg" height="52" />
</picture>

# OrgaQC · Fiji 2D Quantification Plugin

**Zero-dependency, offline ImageJ / Fiji plugin for brightfield spheroid, organoid & stem-cell sphere counting and calibrated CSV export.**

[![License: MIT](https://img.shields.io/badge/License-MIT-0187A9?style=flat-square)](./LICENSE)
[![Platform: ImageJ / Fiji](https://img.shields.io/badge/Platform-Fiji%20%7C%20ImageJ%201.x-10B981?style=flat-square)](https://fiji.sc/)
[![Dependencies: None](https://img.shields.io/badge/Plugins%20Required-Zero-008996?style=flat-square)](#2-step-installation-10-seconds)
[![Latest Release](https://img.shields.io/github/v/release/AIGC-OFFICE/orga-fiji-plugin?color=0B1F3A&style=flat-square)](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest)

**English** · [简体中文](./README.zh-CN.md) · [**Download Plugin ZIP**](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC-Fiji-Plugin.zip) · [Try 3D Demo (No Login)](https://vision.orgaqc.com/vision/sample-studio)

</div>

<br />

![OrgaQC Fiji 2D Brightfield Quantification Pipeline](./assets/preview-before-after.png)

---

## 2-Step Installation (10 Seconds)

1. **Download & unzip** [`OrgaQC-Fiji-Plugin.zip`](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC-Fiji-Plugin.zip).
2. **Drop the `OrgaQC/` folder** into your Fiji `plugins/` directory, then **restart Fiji** (or click `Help > Refresh Menus`):
   - **Windows**: `Fiji.app\plugins\OrgaQC\`
   - **macOS**: Right-click `Fiji.app` → *Show Package Contents* → `plugins/OrgaQC/`
   - **Linux**: `Fiji.app/plugins/OrgaQC/`

You now have **`Plugins > OrgaQC`** directly in Fiji's menu bar:
- **`Plugins > OrgaQC > OrgaQC 2D Spheroid Analyze`** — Analyze a single brightfield image or multi-slice TIFF stack.
- **`Plugins > OrgaQC > OrgaQC 2D Batch Folder`** — Batch-process an entire folder or scattered Z-stack well subfolders (auto-selects the sharpest focal plane per FOV).

> **Zero-Install Quick Try**: Don't want to touch `plugins/`? Download [`OrgaQC_2D_Spheroid_Analyze.ijm`](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC_2D_Spheroid_Analyze.ijm), drag it straight onto the Fiji toolbar, and click **Run**. Test in 30 seconds with the bundled [`samples/sample_brightfield_spheroids_2d.tif`](./samples/sample_brightfield_spheroids_2d.tif) (`1.30 µm/px` calibration auto-detected).

---

## What You Get

Running either command produces calibrated physical measurements and visual QC verification files automatically:

- **`*_objects.csv`** *(batch: `objects_metrics.csv`)* — 20-column per-object morphology table (`area_um2`, `equivalent_diameter_um`, `estimated_volume_um3`, `circularity`, `solidity`, `feret_diameter_um`, `mean_optical_density`, and more).
- **`*_summary.csv`** *(batch: `summary_fov_metrics.csv`)* — Per-FOV count, mean diameter, total area, focus sharpness score, and selected focal plane.
- **`*_qc_overlay.png`** *(batch: `qc_overlays/*_qc_overlay.png`)* — Brightfield image overlaid with numbered `#FF6B35` contours for rapid visual sign-off.

| `object_id` | `area_um2` (µm²) | `equivalent_diameter_um` (µm) | `estimated_volume_um3` (µm³) | `circularity` | `mean_optical_density` |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `#1` | `5595.99` | `84.41` | `314,905.0` | `0.9968` | `0.3293` |
| `#2` | `4619.08` | `76.69` | `236,155.2` | `0.9996` | `0.1941` |
| `#3` | `7857.75` | `100.02` | `523,975.8` | `0.9977` | `0.3293` |
| `#4` | `3313.00` | `64.95` | `143,448.3` | `0.9976` | `0.1941` |
| `#5` | `3865.16` | `70.15` | `180,765.6` | `0.9979` | `0.3293` |

> Full 20-column formulas & thresholding troubleshooting: [CSV Schema & Upgrade Guide](./docs/csv-schema-and-orgaqc-upgrade.md).

### Microscope Export Tips (Revvity · Keyence · Olympus / Nikon / Zeiss)

Because `orga-fiji-plugin` relies strictly on native ImageJ readers (zero third-party format plugins, 100% MIT), export brightfield channels as standard 8-bit or 16-bit TIFFs **without burned-in scale bars**:

- **Revvity** (Opera Phenix / Operetta CLS — Harmony): Export Brightfield TIFFs per well subfolder or `_zNN` series; read `µm/px` from `Index.idx.xml`.
- **Keyence** (BZ-X800 / BZ-X810 — BZ-X Analyzer): Export `CH4` Brightfield TIFF with **Scale Bar toggled OFF** (`4× ≈ 1.89`, `10× ≈ 0.75`, `20× ≈ 0.38 µm/px`).
- **Olympus / Nikon / Zeiss**: Export grayscale Brightfield TIFF preserving calibration metadata or enter `µm/px` once in the dialog.

Step-by-step screenshots & folder layouts: [Microscope Export SOP](./docs/microscope-export-guide.md).

---

## Moving Beyond Single-Plane 2D? → OrgaQC · Vision AI

`orga-fiji-plugin` is built to stay lightweight and free for **clean, single-plane 2D brightfield counting**. When your workflow moves to **3D Matrigel Z-stacks, overlapping clusters, 96/384-well drug screening, or multi-day kinetics**, continue seamlessly on **OrgaQC · Vision AI**:

| Capability | `orga-fiji-plugin` (MIT Local 2D) | **OrgaQC · Vision AI** (3D AI Platform) |
| :--- | :---: | :---: |
| Single-plane 2D brightfield counting & CSV | ✅ Built-in | ✅ Supported |
| Multi-depth 3D Z-stack handling | Picks single sharpest slice | ✅ Full **3D EDoF all-in-focus fusion** (12/16-bit, halo suppression) |
| Native `.nd2` / `.czi` / `.lif` / `.ome.tif` ingestion | Export to TIFF first | ✅ Direct native ingestion + Folder Watcher |
| Dense clusters & Dual-Phenotype (Dark-Core vs Cystic) | 2D intensity threshold | ✅ AI instance segmentation + interactive Web Studio refinement |
| 96 / 384-well plates, time-lapse tracking & 4PL IC50 | Per-folder CSV only | ✅ Plate heatmaps, Z-factor, single-organoid tracking, 4PL IC50 & SCI vectors |

- **Explore 3D Interactive Sample Plate (No Login Required)**: [https://vision.orgaqc.com/vision/sample-studio](https://vision.orgaqc.com/vision/sample-studio)
- **OrgaQC · Vision AI Platform**: [https://vision.orgaqc.com](https://vision.orgaqc.com)
- **Microscope & Imaging Hardware OEM Offline Docker**: [https://vision.orgaqc.com/vision/oem](https://vision.orgaqc.com/vision/oem)

---

<details>
<summary><strong>Advanced Usage — Headless Fiji CLI, Repository Layout & Brand Palette</strong></summary>

### Headless Batch CLI (Fiji Jython)

Run [`scripts/orgaqc_2d_batch_fiji.py`](./scripts/orgaqc_2d_batch_fiji.py) from the command line without opening the GUI:

```bash
ImageJ-linux64 --ij2 --headless --console \
  --run scripts/orgaqc_2d_batch_fiji.py \
  "input_dir='./samples',output_dir='./output',fallback_um_per_px=1.30,threshold_method='Otsu'"
```

### Repository Layout

```text
orga-fiji-plugin/
├── assets/
│   ├── orgaqc-logo.svg                       # Official OrgaQC daylight vector mark
│   ├── orgaqc-logo-dark.svg                  # Official OrgaQC darkroom vector mark
│   └── preview-before-after.png              # 2D quantification pipeline visual preview
├── macros/
│   ├── OrgaQC_2D_Spheroid_Analyze.ijm        # Single-image / multi-slice TIFF macro
│   └── OrgaQC_2D_Batch_Folder.ijm            # Batch folder & scattered Z-stack macro
├── scripts/
│   └── orgaqc_2d_batch_fiji.py               # Zero-dependency Fiji Jython script (GUI / headless)
├── samples/
│   ├── generate_sample_data.py               # Deterministic MIT synthetic sample generator
│   ├── sample_brightfield_spheroids_2d.tif   # Calibrated 512x512 2D brightfield sample (1.30 um/px)
│   ├── sample_zstack_well_A01/               # 5-slice scattered Z-stack sample (peak focus: z03)
│   └── expected_sample_output.csv            # Reference 20-column CSV output
└── docs/
    ├── microscope-export-guide.md            # Revvity Harmony & Keyence BZ-X800 export SOP
    └── csv-schema-and-orgaqc-upgrade.md      # CSV definitions, formulas & 3D upgrade guide
```

### Brand & Scientific Visualization Palette

Following the official `OrgaQC` visual specification, UI brand accents (`#0187A9` Primary · `#0B1F3A` Navy · `#22D3EE` Optical Cyan · `#10B981` QC Emerald) are strictly decoupled from brightfield segmentation overlays (`#FF6B35` Contour Orange) for maximum greyscale contrast and color-vision accessibility.

</details>

---

> **Research Use Only (RUO)**: All quantitative outputs generated by `orga-fiji-plugin` reflect objective physical morphological parameters only (area, equivalent diameter, circularity, optical density proxy) and are strictly for scientific research use — not intended for medical or patient care decisions.

Released under the [MIT License](./LICENSE). Free for academic and commercial research use.
