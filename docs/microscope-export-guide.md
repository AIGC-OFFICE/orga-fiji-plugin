# Microscope Brightfield Export SOP (Revvity / Keyence / Standard Systems)
# 常见显微镜明场导图与散片 Z-stack 操作指南

> Applies to: `orga-fiji-plugin` (MIT, native ImageJ / Fiji TIFF workflow — zero third-party importer plugins required).
> 适用范围：`orga-fiji-plugin`（MIT 协议，基于 ImageJ / Fiji 原生 TIFF 读取，无需安装额外第三方格式插件）。

---

## 1. Universal Export Checklist / 通用导图三项自查

Before exporting images from your microscope software into `orga-fiji-plugin`:

1. **Brightfield Channel Only (仅导出明场通道)**
   Export grayscale or brightfield transmitted-light images (`Brightfield` / `Trans` / `Phase` / `CH4`). Avoid merging fluorescence overlays onto the brightfield channel.
2. **Disable Burned-in Annotations (关闭画面叠印比例尺与文字)**
   Turn **OFF** burned-in scale bars, well labels, or timestamps on the exported pixel canvas — otherwise high-contrast text/bars can be segmented as false objects.
3. **Record Physical Pixel Size (`um/px`, 记录物镜物理标尺)**
   Keep TIFF spatial calibration tags when supported, or write down your exact `um/pixel` value (depends on objective magnification + camera pixel pitch + binning) to enter in the macro dialog.

---

## 2. Revvity (formerly PerkinElmer) — Opera Phenix / Operetta CLS (Harmony)

### Step-by-Step Export / 操作步骤

1. Open your plate measurement in **Harmony** (`Evaluation` or `Data Management` workspace).
2. Right-click the target measurement -> select **`Export Data...`** -> choose **`Export Images`**.
3. Configure export options:
   - **Image Format**: `TIFF` (8-bit or 16-bit uncompressed / LZW grayscale).
   - **Channels**: Select only the **Brightfield** channel (e.g., `Brightfield` or `Digital Phase Contrast`).
   - **Planes (Z-stack)**:
     - If analyzing a single focal plane: export the chosen center plane (`Plane p03`).
     - If exporting a scattered Z-stack: export all planes (`p01..p0N`) and organize per well or keep the Harmony filename pattern.
   - **Overlays**: Uncheck all segmentation overlays and scale bars.
4. Check physical pixel calibration:
   - Open the exported `Index.idx.xml` file in any text editor and locate `<ImageResolutionX Unit="m">` (in meters/pixel).
   - Multiply by `1,000,000` to obtain `um/px` (example: `5.98e-7 m` = `0.598 um/px` at 20×, or `1.196 um/px` at 10× 2×2 binning).

### Organizing Revvity Scattered Z-Stack Files for `OrgaQC_2D_Batch_Folder.ijm`

Harmony typically exports scattered files such as `r01c01f01p01-ch1sk1fk1fl1.tiff` .. `p05`. Choose either layout:

**Layout A (Recommended — One Subfolder per Well/FOV):**
```text
plate_export/
├── r01c01_A01/
│   ├── r01c01f01p01-ch1sk1fk1fl1.tiff
│   ├── r01c01f01p02-ch1sk1fk1fl1.tiff
│   └── r01c01f01p03-ch1sk1fk1fl1.tiff
└── r01c02_A02/
    ├── r01c02f01p01-ch1sk1fk1fl1.tiff
    └── r01c02f01p02-ch1sk1fk1fl1.tiff
```

**Layout B (Flat Folder with `_zNN` Suffix):**
```text
plate_export/
├── well_A01_z01.tif
├── well_A01_z02.tif
├── well_A01_z03.tif
├── well_A02_z01.tif
└── well_A02_z02.tif
```

When you point `OrgaQC_2D_Batch_Folder.ijm` (mode: `Auto-Detect`) or `scripts/orgaqc_2d_batch_fiji.py` at `plate_export/`, it automatically scores focus sharpness across all planes in each well group and runs 2D segmentation on the sharpest plane.

---

## 3. Keyence — BZ-X800 / BZ-X810 (BZ-X Analyzer)

### Step-by-Step Export / 操作步骤

1. Open the captured project or multi-point plate folder in **BZ-X Analyzer**.
2. Select the **Brightfield channel** (typically `CH4` in standard 4-channel Keyence setups).
3. **Disable Scale Bar Overlay**:
   - In the Viewer toolbar, toggle **OFF** `Scale Bar` and any measurement annotations before saving.
4. Export TIFF images:
   - **Single-plane 2D**: `File > Save Image As...` -> choose **TIFF (`.tif`)** (uncompressed, original bit depth).
   - **Z-stack Series (散片 Z-stack 序列)**:
     - If you already captured a Z-stack (`Z-Stack` tab), either export **individual Z slices** into a per-well subfolder (`well_A01/well_A01_z01.tif`, `well_A01_z02.tif`, ...) OR save the **Full Focus** stitched 2D brightfield TIFF directly as a single-plane image.
5. Reference pixel calibration (`um/px`, verify against your exact camera binning & PlanApo objective in BZ-X Analyzer `Image Info`):
   - `4×` Objective (1×1 binning): ~`1.89 um/px`
   - `10×` Objective (1×1 binning): ~`0.75 um/px`
   - `20×` Objective (1×1 binning): ~`0.38 um/px`
   - *(If using 2×2 binning or stitched overview, multiply the `um/px` value accordingly or read the exact calibrated width from BZ-X Analyzer's Info panel.)*

---

## 4. Olympus (cellSens) / Nikon (NIS-Elements) / Zeiss (ZEN)

- **For 2D local counting in Fiji**: Export the brightfield plane as **8-bit or 16-bit grayscale TIFF** (`File > Export > TIFF`) with scale bars disabled, then run `OrgaQC_2D_Spheroid_Analyze.ijm` or `OrgaQC_2D_Batch_Folder.ijm`.
- **Need native `.nd2` / `.czi` / `.lif` / `.ome.tif` multi-layer 3D Z-stacks without manual TIFF export?**
  Upload directly to **OrgaQC · Vision AI** ([https://vision.orgaqc.com](https://vision.orgaqc.com)) or connect your microscope workstation export folder via **Folder Watcher** for automated 3D EDoF fusion, 96/384-well plate mapping, and 4PL IC50 fitting.

---

## Research Use Only (RUO) Notice

> **Research Use Only (RUO)** — 本指南与配套脚本输出的结果仅反映样本的客观物理形态学测量参数，仅供科学研究使用（RUO），不构成任何临床诊断或治疗依据。
