# OrgaQC ImageJ / Fiji Open-Source 2D Quantification Plugin (`orga-fiji-plugin`)

[![License: MIT](https://img.shields.io/badge/License-MIT-0187A9.svg)](./LICENSE)
[![Platform: ImageJ / Fiji](https://img.shields.io/badge/Platform-ImageJ%201.x%20%7C%20Fiji-10B981.svg)](https://fiji.sc/)
[![Zero Dependencies](https://img.shields.io/badge/Dependencies-Zero%20External%20Plugins-22D3EE.svg)](#key-features)

[简体中文文档](./README.zh-CN.md) | [Microscope Export Guide (Revvity / Keyence)](./docs/microscope-export-guide.md) | [CSV Schema & 3D Upgrade Guide](./docs/csv-schema-and-orgaqc-upgrade.md)

A **zero-dependency, MIT-licensed** ImageJ / Fiji macro and Jython script bundle for **local 2D brightfield spheroid, organoid, and stem-cell sphere counting & morphological quantification**.

Designed for life-science researchers who want fast, reproducible, completely offline 2D counting and CSV export on standard brightfield TIFF / PNG / JPG images or scattered Z-stack folders — with zero cloud cost and zero copyleft dependencies.

---

## Key Features

- **100% Native ImageJ / Fiji (Zero External Plugins)**: Runs out of the box on standard ImageJ 1.x or Fiji using built-in image readers and particle analysis APIs. No third-party format importers or network calls required.
- **2D Brightfield & Scattered Z-Stack Support**:
  - Single-plane brightfield TIFF / PNG / JPG (`OrgaQC_2D_Spheroid_Analyze.ijm`)
  - Multi-slice TIFF stacks & scattered Z-stack directories (`OrgaQC_2D_Batch_Folder.ijm` and `scripts/orgaqc_2d_batch_fiji.py`) — automatically evaluates edge-sharpness focus scores to select the sharpest focal plane per FOV/well.
- **Calibrated Quantitative CSV Output**:
  - Automatically reads embedded TIFF physical calibration (`um/px`) or accepts manual objective calibration.
  - Exports **per-object CSV** (`area_um2`, `equivalent_diameter_um`, `estimated_volume_um3`, `major_axis_um`, `minor_axis_um`, `perimeter_um`, `feret_diameter_um`, `circularity`, `solidity`, `aspect_ratio`, `roundness`, `mean_intensity`, `mean_optical_density`) and **FOV summary CSV**.
- **Visual QC Overlays**: Saves numbered contour overlay PNGs (`#FF6B35`) for rapid manual verification.
- **Synthetic Sample Dataset Included**: Test the complete pipeline in 30 seconds using `samples/sample_brightfield_spheroids_2d.tif` and `samples/sample_zstack_well_A01/`.

---

## Quick Start (30 Seconds)

### Option A: Single Image / Multi-Slice TIFF Macro (`OrgaQC_2D_Spheroid_Analyze.ijm`)

1. Download or clone this repository.
2. Open **Fiji** (or classic ImageJ 1.54+).
3. Drag and drop `samples/sample_brightfield_spheroids_2d.tif` into Fiji (optional — the macro also opens a file picker if no image is open).
4. Run **`Plugins > Macros > Run...`** and select `macros/OrgaQC_2D_Spheroid_Analyze.ijm`.
5. Confirm pixel calibration (`1.30 um/px` is auto-detected from the sample TIFF) and click **OK**.
6. Inspect the QC overlay window and output files in `samples/orgaqc_2d_output/`:
   - `sample_brightfield_spheroids_2d_objects.csv`
   - `sample_brightfield_spheroids_2d_summary.csv`
   - `sample_brightfield_spheroids_2d_qc_overlay.png`

### Option B: Batch Folder & Scattered Z-Stack Macro (`OrgaQC_2D_Batch_Folder.ijm`)

1. Run **`Plugins > Macros > Run...`** and select `macros/OrgaQC_2D_Batch_Folder.ijm`.
2. Choose `samples/` (or your own folder containing flat 2D TIFFs or per-well Z-stack subfolders such as `samples/sample_zstack_well_A01/`).
3. Choose an output folder. The macro automatically detects `sample_zstack_well_A01/well_A01_z01.tif`..`z05.tif`, selects the sharpest plane (`well_A01_z03.tif`), segments all FOVs, and writes consolidated `objects_metrics.csv`, `summary_fov_metrics.csv`, and `qc_overlays/`.

### Option C: Fiji Jython Script (GUI or Headless CLI)

Open `scripts/orgaqc_2d_batch_fiji.py` in Fiji's Script Editor (`File > New > Script...`, Language: `Python (Jython)`), or run headlessly from the terminal:

```bash
ImageJ-linux64 --ij2 --headless --console \
  --run scripts/orgaqc_2d_batch_fiji.py \
  "input_dir='./samples',output_dir='./output',fallback_um_per_px=1.30,threshold_method='Otsu'"
```

---

## Microscope Export Quick Reference (Revvity & Keyence)

Because this plugin uses native ImageJ TIFF loading for maximum speed and clean MIT licensing, export brightfield images as standard uncompressed/LZW TIFFs (without burned-in scale bars):

| Microscope System | Software | Recommended Export Format | Key Tip |
| :--- | :--- | :--- | :--- |
| **Revvity** Opera Phenix / Operetta CLS | Harmony | Single-plane TIFF or Z-stack slice TIFFs grouped by well subfolder | Export Brightfield channel only; check `um/px` in `Index.idx.xml` (e.g., 10× Air ≈ `0.60–1.20 um/px`) |
| **Keyence** BZ-X800 / BZ-X810 | BZ-X Analyzer | Uncompressed TIFF (`CH4` Brightfield) or Z-stack slice series (`well_A01_z01.tif`...) | **Disable burned-in scale bar** before TIFF export; enter `um/px` (4× ≈ `1.89`, 10× ≈ `0.75`, 20× ≈ `0.38`) |
| **Olympus / Nikon / Zeiss** | cellSens / NIS-Elements / ZEN | Standard 8-bit or 16-bit Brightfield TIFF | Keep physical calibration metadata or enter `um/px` manually in the dialog |

See the complete step-by-step SOP in [docs/microscope-export-guide.md](./docs/microscope-export-guide.md).

---

## When to Upgrade to OrgaQC · Vision AI (3D Z-Stack, 96/384-Well Plates & 4PL IC50)

This open-source Fiji plugin is intentionally scoped for **single-plane 2D brightfield counting** (clear focal plane, low overlap, zero cloud cost). In real 3D Matrigel / hydrogel cultures, organoids sit across multiple Z depths with out-of-focus halos and touching clusters where single-plane 2D thresholding degrades.

| Capability | `orga-fiji-plugin` (MIT Local 2D) | **OrgaQC · Vision AI** (3D AI Platform) |
| :--- | :---: | :---: |
| Single-plane 2D brightfield spheroid/organoid counting | ✅ Built-in | ✅ Supported |
| Scattered Z-stack handling | Single sharpest slice selection | ✅ Full 3D **EDoF all-in-focus fusion** (12/16-bit, halo suppression) |
| Native `.nd2` / `.czi` / `.lif` / `.ome.tif` parsing | Export to TIFF first | ✅ Direct BSD-3 native ingestion + Folder Watcher |
| Dual-phenotype segmentation (Dark-Core vs Cystic) | 2D intensity threshold | ✅ AI instance segmentation + interactive Web Studio refinement |
| 96 / 384-well plate layout, QC controls & heatmaps | Per-folder CSV only | ✅ Interactive plate matrix, Z-factor & control tolerance bands |
| Time-lapse single-organoid tracking & 4PL IC50 fitting | Manual downstream analysis | ✅ Automated tracking, 4PL IC50 + 95% CI + R² + SCI vector export |
| Deployment | Local Fiji desktop | Cloud SaaS / Private B/S LAN / Offline Docker (OEM) |

- **Explore 3D Z-Stack Interactive Sample Plate (No Login Required)**: [https://vision.orgaqc.com/vision/sample-studio](https://vision.orgaqc.com/vision/sample-studio)
- **OrgaQC Vision AI Platform**: [https://vision.orgaqc.com](https://vision.orgaqc.com)
- **Microscope & Imaging Hardware OEM Offline Docker Integration**: [https://vision.orgaqc.com/vision/oem](https://vision.orgaqc.com/vision/oem)

---

## Repository Layout

```text
orga-fiji-plugin/
├── LICENSE                                    # MIT License
├── README.md                                  # English documentation
├── README.zh-CN.md                            # 简体中文文档
├── macros/
│   ├── OrgaQC_2D_Spheroid_Analyze.ijm         # Single image / multi-slice TIFF macro
│   └── OrgaQC_2D_Batch_Folder.ijm             # Batch folder & scattered Z-stack macro
├── scripts/
│   └── orgaqc_2d_batch_fiji.py                # Zero-dependency Fiji Jython script (GUI / headless)
├── samples/
│   ├── generate_sample_data.py                # Zero-dependency MIT synthetic sample generator
│   ├── sample_brightfield_spheroids_2d.tif    # Calibrated 512x512 2D brightfield sample (1.30 um/px)
│   ├── sample_zstack_well_A01/                # 5-slice scattered Z-stack sample (peak focus: z03)
│   └── expected_sample_output.csv             # Reference 20-column CSV schema output
└── docs/
    ├── microscope-export-guide.md             # Revvity Harmony & Keyence BZ-X800 export SOP
    └── csv-schema-and-orgaqc-upgrade.md       # CSV definitions, formulas & 3D upgrade guide
```

---

## Compliance & Research Use Only (RUO) Notice

> **Research Use Only (RUO)**: All quantitative outputs generated by `orga-fiji-plugin` reflect objective physical morphological parameters only (area, equivalent diameter, circularity, optical density proxy) and are strictly for scientific research use — not intended for medical or patient care decisions.

## License

Released under the [MIT License](./LICENSE). Free for academic and commercial research use.
