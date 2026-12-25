<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./assets/orgaqc-logo-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="./assets/orgaqc-logo.svg" />
  <img alt="OrgaQC" src="./assets/orgaqc-logo.svg" height="52" />
</picture>

# OrgaQC · Fiji 2D 明场定量插件

**零插件依赖、纯离线、MIT 开源的 ImageJ / Fiji 插件：一键自动计数 2D 明场肿瘤球、类器官与干细胞球，输出物理标尺校准 CSV 与 `#FF6B35` 编号质控轮廓图。**

[![License: MIT](https://img.shields.io/badge/License-MIT-0187A9?style=flat-square)](./LICENSE)
[![Platform: ImageJ / Fiji](https://img.shields.io/badge/Platform-Fiji%20%7C%20ImageJ%201.x-10B981?style=flat-square)](https://fiji.sc/)
[![Dependencies: Zero](https://img.shields.io/badge/第三方插件依赖-零依赖-008996?style=flat-square)](#2-步极速安装10-秒完成)
[![Latest Release](https://img.shields.io/github/v/release/AIGC-OFFICE/orga-fiji-plugin?color=0B1F3A&style=flat-square)](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest)

[English](./README.md) · **简体中文** · [**下载即用插件包 ZIP**](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC-Fiji-Plugin.zip) · [免登录体验 3D 示例板](https://vision.orgaqc.com/vision/sample-studio)

</div>

<br />

![OrgaQC Fiji 2D 明场定量流程图](./assets/preview-before-after.png)

---

## 2 步极速安装（10 秒完成）

1. **下载并解压** [`OrgaQC-Fiji-Plugin.zip`](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC-Fiji-Plugin.zip)。
2. **将 `OrgaQC/` 整个文件夹** 拖入 Fiji 的 `plugins/` 目录，随后**重启 Fiji**（或在顶部菜单点击 `Help > Refresh Menus`）：
   - **Windows**：`Fiji.app\plugins\OrgaQC\`
   - **macOS**：右键 `Fiji.app` → *显示包内容* → `plugins/OrgaQC/`
   - **Linux**：`Fiji.app/plugins/OrgaQC/`

完成后，顶部菜单栏会自动出现 **`Plugins > OrgaQC`**，直接点击运行：
- **`Plugins > OrgaQC > OrgaQC 2D Spheroid Analyze`** — 单张 2D 明场图或多帧 TIFF Z-stack 定量分析。
- **`Plugins > OrgaQC > OrgaQC 2D Batch Folder`** — 整夹批处理与散片 Z-stack 子目录自动择优（按视野自动选出最清晰焦面）。

> **免安装秒试**：不想动 `plugins/` 目录？直接下载单个脚本 [`OrgaQC_2D_Spheroid_Analyze.ijm`](https://github.com/AIGC-OFFICE/orga-fiji-plugin/releases/latest/download/OrgaQC_2D_Spheroid_Analyze.ijm)，拖进 Fiji 工具栏点 **Run** 即可。使用随包附带的 [`samples/sample_brightfield_spheroids_2d.tif`](./samples/sample_brightfield_spheroids_2d.tif)（自动识别 `1.30 µm/px` 内嵌标尺）30 秒跑通全流程。

---

## 自动输出文件一览

运行后自动在输出目录生成三类可直接用于统计分析与目视复核的文件：

- **`*_objects.csv`**（批处理为 `objects_metrics.csv`）— 20 列单目标形态学明细表（面积、等效直径、球体估算体积、圆度、实心度、Feret 直径、平均灰度、光学密度近似值等）。
- **`*_summary.csv`**（批处理为 `summary_fov_metrics.csv`）— 视野汇总表（目标总数、平均等效直径、总面积、清晰度评分与所选焦面）。
- **`*_qc_overlay.png`**（批处理位于 `qc_overlays/`）— 原图叠加 `#FF6B35` 轮廓与目标编号，方便快速核查分割质量。

| `object_id` | `area_um2` (µm²) | `equivalent_diameter_um` (µm) | `estimated_volume_um3` (µm³) | `circularity` | `mean_optical_density` |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `#1` | `5595.99` | `84.41` | `314,905.0` | `0.9968` | `0.3293` |
| `#2` | `4619.08` | `76.69` | `236,155.2` | `0.9996` | `0.1941` |
| `#3` | `7857.75` | `100.02` | `523,975.8` | `0.9977` | `0.3293` |
| `#4` | `3313.00` | `64.95` | `143,448.3` | `0.9976` | `0.1941` |
| `#5` | `3865.16` | `70.15` | `180,765.6` | `0.9979` | `0.3293` |

> 完整 20 列几何公式与阈值调参排错详见：[CSV 字段说明与 3D 升级指南](./docs/csv-schema-and-orgaqc-upgrade.md)。

### 常见显微镜导图要点（Revvity · Keyence · Olympus / Nikon / Zeiss）

本插件仅调用 ImageJ 原生能力（零第三方格式插件、纯 MIT 洁净协议），导出明场图请保存为标准 8-bit / 16-bit TIFF，且**务必关闭画面叠印比例尺**：

- **Revvity**（Opera Phenix / Operetta CLS — Harmony）：仅勾选 Brightfield 通道导出单焦面或按孔分夹 Z-stack TIFF；物镜 `µm/px` 可从 `Index.idx.xml` 查得。
- **Keyence**（BZ-X800 / BZ-X810 — BZ-X Analyzer）：导出 `CH4` 明场 TIFF 前关闭 **Scale Bar 叠印**（参考标尺：`4× ≈ 1.89`、`10× ≈ 0.75`、`20× ≈ 0.38 µm/px`）。
- **Olympus / Nikon / Zeiss**：导出灰度明场 TIFF，保留物理标尺元数据或在弹窗中手动录入 `µm/px`。

完整导图步骤与散片目录规范详见：[显微镜导图操作指南](./docs/microscope-export-guide.md)。

---

## 从 2D 本地计数升级至 OrgaQC · Vision AI（3D Z-stack / 96 孔板 / 4PL IC50）

本开源 Fiji 插件专为 **单层清晰 2D 明场图的零成本本地快速计数** 设计。当实验进入 **3D 基质胶穹顶多层 Z-stack、密集粘连类器官、96/384 孔板高通量药敏或连续多天时序追踪** 时，推荐平滑衔接 **OrgaQC · Vision AI**：

| 核心能力 | `orga-fiji-plugin`（MIT 本地 2D） | **OrgaQC · Vision AI**（3D AI 定量平台） |
| :--- | :---: | :---: |
| 单层清晰 2D 明场肿瘤球 / 类器官计数与 CSV | ✅ 开箱即用 | ✅ 全面支持 |
| 多层 3D Z-stack 处理 | 择优提取单层最清晰焦面 | ✅ 全栈 **3D EDoF 全焦融合**（12/16-bit，消除离焦光晕） |
| 显微镜私有格式（`.nd2` / `.czi` / `.lif` / `.ome.tif`） | 需先导出为标准 TIFF | ✅ 原生直读 + Folder Watcher 无侵入监听采集 |
| 密集粘连与双表型识别（实心暗核 vs 囊状） | 传统灰度阈值 + 分水岭 | ✅ 无标记 AI 实例分割 + Web 暗室 Studio 人工精修双值封存 |
| 96 / 384 孔板矩阵、跨天追踪与 4PL IC50 | 按文件夹输出 CSV | ✅ 孔板热力图、Z-factor、单类器官追踪、4PL IC50 及 SCI 矢量图 |

- **免登录在线体验 3D Z-stack 示例板（只读 Studio）**：[https://vision.orgaqc.com/vision/sample-studio](https://vision.orgaqc.com/vision/sample-studio)
- **访问 OrgaQC · Vision AI 科研平台**：[https://vision.orgaqc.com](https://vision.orgaqc.com)
- **显微镜 / 成像仪器厂商离线 Docker 白标合作**：[https://vision.orgaqc.com/vision/oem](https://vision.orgaqc.com/vision/oem)

---

<details>
<summary><strong>进阶用法 — 命令行无头批处理、目录结构与品牌视觉规范</strong></summary>

### 命令行无头批处理（Fiji Jython）

无需打开图形界面，可直接通过 Fiji 命令行调用 [`scripts/orgaqc_2d_batch_fiji.py`](./scripts/orgaqc_2d_batch_fiji.py)：

```bash
ImageJ-win64.exe --ij2 --headless --console ^
  --run scripts/orgaqc_2d_batch_fiji.py ^
  "input_dir='./samples',output_dir='./output',fallback_um_per_px=1.30,threshold_method='Otsu'"
```

### 仓库目录结构

```text
orga-fiji-plugin/
├── assets/
│   ├── orgaqc-logo.svg                       # OrgaQC 官方亮色矢量主标
│   ├── orgaqc-logo-dark.svg                  # OrgaQC 官方暗室适配矢量主标
│   └── preview-before-after.png              # 2D 明场定量前后对比与 CSV 效果预览图
├── macros/
│   ├── OrgaQC_2D_Spheroid_Analyze.ijm        # 单张明场图 / 多帧 TIFF 宏
│   └── OrgaQC_2D_Batch_Folder.ijm            # 文件夹批处理 & 散片 Z-stack 自动择优宏
├── scripts/
│   └── orgaqc_2d_batch_fiji.py               # 零依赖 Fiji Jython 脚本（支持 GUI / 命令行无头运行）
├── samples/
│   ├── generate_sample_data.py               # 零依赖 MIT 合成测试图生成脚本
│   ├── sample_brightfield_spheroids_2d.tif   # 含 1.30 um/px 标尺的 512×512 明场 2D 示例图
│   ├── sample_zstack_well_A01/               # 5 层散片 Z-stack 示例目录（z03 为最清晰焦面）
│   └── expected_sample_output.csv            # 标准 20 列 CSV 输出示例表
└── docs/
    ├── microscope-export-guide.md            # Revvity Harmony 与 Keyence BZ-X800 导图操作 SOP
    └── csv-schema-and-orgaqc-upgrade.md      # CSV 字段定义、几何公式与 3D 升级指南
```

### 品牌与科学可视化色阶约定

遵循 `OrgaQC` 品牌视觉体系：界面品牌色（`#0187A9` 主青 · `#0B1F3A` 墨蓝 · `#22D3EE` 暗室高亮青 · `#10B981` 质控翠绿）与科学定量轮廓层（`#FF6B35` 实心轮廓橙）严格隔离，保障明场灰阶下的高对比度与色觉无障碍辨识。

</details>

---

> **科研专用声明（RUO）**：本结果仅反映样本的客观物理形态学测量参数，仅供科学研究使用（RUO），不构成任何临床诊断或治疗依据。

本仓库采用 [MIT License](./LICENSE) 开源发布，允许高校、科研院所与商业研发团队自由使用、修改与分发。
