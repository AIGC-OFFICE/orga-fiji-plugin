# CSV Output Schema, Formulas & 3D Upgrade Path
# CSV 输出字段规范、几何计算公式与 OrgaQC 3D 升级指南

## 1. Per-Object Metrics CSV (`objects_metrics.csv` / `*_objects.csv`)

Every segmented spheroid / organoid produces one row with physical units calibrated in micrometers (`μm`):

| Column | Type | Unit | Formula / Definition |
| :--- | :---: | :---: | :--- |
| `fov_id` | string | — | Image basename or scattered Z-stack subfolder / group ID |
| `selected_slice` | string | — | `single_plane`, TIFF slice index (`slice_003`), or winning scattered Z-stack filename (`well_A01_z03.tif`) |
| `object_id` | int | — | 1-based object index matching the number drawn on `*_qc_overlay.png` |
| `area_um2` | float | $\mu\text{m}^2$ | Calibrated 2D projected cross-sectional area $A$ |
| `equivalent_diameter_um` | float | $\mu\text{m}$ | Equivalent circular diameter $d_{\text{eq}} = 2 \sqrt{A / \pi}$ |
| `estimated_volume_um3` | float | $\mu\text{m}^3$ | 2D spherical approximation $V = \frac{\pi}{6} d_{\text{eq}}^3$ |
| `major_axis_um` | float | $\mu\text{m}$ | Primary axis length of best-fit ellipse |
| `minor_axis_um` | float | $\mu\text{m}$ | Secondary axis length of best-fit ellipse |
| `perimeter_um` | float | $\mu\text{m}$ | Calibrated contour perimeter $P$ |
| `feret_diameter_um` | float | $\mu\text{m}$ | Maximum caliper diameter across the object contour |
| `circularity` | float | 0–1 | $4\pi A / P^2$ (`1.0` = ideal circle) |
| `solidity` | float | 0–1 | Ratio of object area to its convex hull area |
| `aspect_ratio` | float | $\ge 1$ | $\text{Major} / \text{Minor}$ |
| `roundness` | float | 0–1 | $4A / (\pi \cdot \text{Major}^2)$ |
| `centroid_x_um` | float | $\mu\text{m}$ | Centroid X coordinate in calibrated physical space |
| `centroid_y_um` | float | $\mu\text{m}$ | Centroid Y coordinate in calibrated physical space |
| `mean_intensity` | float | 0–255 | Mean grayscale pixel intensity sampled from the unmodified raw 2D plane |
| `mean_optical_density` | float | OD | Relative brightfield optical density proxy: $\max(0, -\log_{10}(\max(I_{\text{mean}}, 1) / I_{\text{bg,p90}}))$ |
| `um_per_pixel` | float | $\mu\text{m/px}$ | Applied physical calibration scale |
| `ruo_notice` | string | — | Mandatory Research Use Only (RUO) compliance statement |

---

## 2. FOV Summary CSV (`summary_fov_metrics.csv` / `*_summary.csv`)

| Column | Type | Definition |
| :--- | :---: | :--- |
| `fov_id` | string | Image or well Z-stack identifier |
| `source_type` | string | `single_2d`, `tiff_zstack`, or `scattered_zstack` |
| `slice_count` | int | Total Z planes inspected for this FOV |
| `selected_slice` | string | Selected sharpest focal plane (or `min_intensity_proj`) |
| `focus_score` | float | Sobel edge standard deviation sharpness proxy on selected plane |
| `object_count` | int | Total detected spheroids / organoids after area & circularity filters |
| `total_area_um2` | float | Sum of `area_um2` across all detected objects in the FOV |
| `mean_area_um2` | float | Mean `area_um2` per object |
| `mean_equivalent_diameter_um` | float | Mean `equivalent_diameter_um` per object |
| `total_estimated_volume_um3` | float | Sum of spherical volume estimates in the FOV |
| `mean_circularity` | float | Mean circularity across detected objects |
| `um_per_pixel` | float | Applied physical scale (`um/px`) |
| `threshold_method` | string | ImageJ auto-threshold method used (`Otsu`, `Triangle`, etc.) |
| `ruo_notice` | string | Mandatory Research Use Only (RUO) compliance statement |

---

## 3. Troubleshooting 2D Thresholding Parameters

- **Cystic organoids with very bright centers**: The macros automatically apply `Fill Holes`, which closes bright lumens surrounded by an intact dark epithelial ring. If the outer ring breaks at `Otsu`, switch threshold method to **`Triangle`** or **`Huang`**, or decrease `Gaussian blur sigma` to `1.0`.
- **Uneven brightfield illumination (vignetting)**: Keep `Background rolling ball` between `50` and `100 px` (larger than your largest spheroid radius in pixels).
- **Small Matrigel debris counted as objects**: Increase `Min object area (um^2)` (e.g., from `500` to `1500 um^2`, corresponding to `~44 um` diameter) and `Min circularity` to `0.35`.
- **Over-splitting elongated / budding organoids**: Uncheck `Apply watershed split for touching spheroids`.

---

## 4. Known Boundaries of 2D Local Thresholding vs OrgaQC · Vision AI

Traditional 2D brightfield thresholding is ideal for **single-layer ULA plates or well-focused 2D spheroids**, but faces physical limits in complex 3D Matrigel / hydrogel assays:

1. **Multi-depth Z-stacks**: Organoids suspended at different heights inside a 3D Matrigel dome are never all in focus on a single Z slice. Selecting one best-focus plane misses out-of-focus organoids above and below.
   - **OrgaQC · Vision AI Solution**: Multi-layer **3D EDoF (Extended Depth of Field)** fusion combines all Z planes into one sharp 12/16-bit composite while suppressing diffraction halos.
2. **Dense overlapping clusters & dark-core vs cystic phenotyping**: Intensity thresholding merges crowded domes and cannot reliably separate necrotic dark-core vs healthy cystic phenotypes.
   - **OrgaQC · Vision AI Solution**: Label-free AI instance segmentation + **interactive Web Studio** (`OpenSeadragon + Konva`) with contour flicker comparison, manual split/merge/draw refinement, and immutable dual-value (AI baseline + human revision) audit trails.
3. **96 / 384-well drug screening & time-lapse kinetics**:
   - **OrgaQC · Vision AI Solution**: Visual plate layout editor, automated positive/negative control tolerance checks, cross-day single-organoid tracking, **4PL IC50 dose-response fitting** (IC50, R², 95% CI), and publication-grade **SCI vector charts**.

- Interactive 3D Z-Stack Sample Plate (read-only, no login): [https://vision.orgaqc.com/vision/sample-studio](https://vision.orgaqc.com/vision/sample-studio)
- OrgaQC · Vision AI Platform: [https://vision.orgaqc.com](https://vision.orgaqc.com)
- Microscope & Instrument OEM Offline Docker Integration: [https://vision.orgaqc.com/vision/oem](https://vision.orgaqc.com/vision/oem)

---

> **Research Use Only (RUO)** — 本结果仅反映样本的客观物理形态学测量参数，仅供科学研究使用（RUO），不构成任何临床诊断或治疗依据。
