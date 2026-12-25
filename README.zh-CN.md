# OrgaQC ImageJ / Fiji 开源定量插件（本地协同）`orga-fiji-plugin`

[![License: MIT](https://img.shields.io/badge/License-MIT-0187A9.svg)](./LICENSE)
[![Platform: ImageJ / Fiji](https://img.shields.io/badge/Platform-ImageJ%201.x%20%7C%20Fiji-10B981.svg)](https://fiji.sc/)
[![Zero Dependencies](https://img.shields.io/badge/Dependencies-零第三方插件依赖-22D3EE.svg)](#核心特性)

[English README](./README.md) | [显微镜导图操作指南（Revvity / Keyence）](./docs/microscope-export-guide.md) | [CSV 字段说明与 3D 升级指南](./docs/csv-schema-and-orgaqc-upgrade.md)

**零外部依赖、纯 MIT 协议** 的 ImageJ / Fiji 宏与 Jython 脚本包，面向高校与研发实验室的 **2D 单层明场肿瘤球（Spheroid）、类器官（Organoid）与干细胞球**，提供完全离线、零云端成本的本地自动分割计数、等效直径/面积导出 CSV 与质控轮廓叠加图。

---

## 核心特性

- **100% 原生 ImageJ / Fiji 运行（零外部插件依赖）**：仅调用 ImageJ / Fiji 内置图像读取与粒子分析接口，无需安装任何第三方格式解析插件，完全离线本地运行。
- **兼容常见明场 TIFF 与散片 Z-stack 目录**：
  - 单张 2D 明场图 / 多帧 TIFF Z-stack：`macros/OrgaQC_2D_Spheroid_Analyze.ijm`
  - 文件夹批处理与散片 Z-stack 子目录：`macros/OrgaQC_2D_Batch_Folder.ijm` 及 `scripts/orgaqc_2d_batch_fiji.py` —— 自动计算每层边缘清晰度评分并择优选取最清晰焦面（`best_focus_slice`）。
- **物理标尺自动识别与标准化 CSV 导出**：
  - 自动读取 TIFF 内嵌物理标尺（`μm/pixel`），也支持在弹窗中手动录入物镜标尺。
  - 同时导出 **单目标明细表**（`objects_metrics.csv`：面积、等效直径、球体估算体积、长/短径、周长、Feret 直径、圆度、实心度、长宽比、平均灰度、光学密度近似值）与 **视野汇总表**（`summary_fov_metrics.csv`）。
- **直观质控叠层图**：自动在原图上绘制 `#FF6B35` 轮廓与目标编号并保存 `*_qc_overlay.png`，方便科研人员快速目视复核。
- **开箱即用合成示例图**：仓库内置 `samples/sample_brightfield_spheroids_2d.tif` 与 5 层散片 Z-stack 示例 `samples/sample_zstack_well_A01/`，30 秒跑通全流程。

---

## 30 秒快速上手

### 方式一：单图 / 多层 TIFF 分析宏（`OrgaQC_2D_Spheroid_Analyze.ijm`）

1. 下载或克隆本仓库到本地。
2. 打开 **Fiji**（或经典版 ImageJ 1.54+）。
3. 将 `samples/sample_brightfield_spheroids_2d.tif` 直接拖入 Fiji 窗口（如未预先打开图片，运行宏时也会自动弹出选图对话框）。
4. 菜单栏点击 **`Plugins > Macros > Run...`**，选择 `macros/OrgaQC_2D_Spheroid_Analyze.ijm`。
5. 弹窗中会自动识别示例图内嵌的 `1.30 um/px` 标尺，保持默认参数点击 **OK**。
6. 运行完成后自动弹出编号轮廓质控图，并在 `samples/orgaqc_2d_output/` 下生成：
   - `sample_brightfield_spheroids_2d_objects.csv`（单类器官/肿瘤球明细）
   - `sample_brightfield_spheroids_2d_summary.csv`（视野汇总）
   - `sample_brightfield_spheroids_2d_qc_overlay.png`（质控轮廓叠加图）

### 方式二：整夹批处理与散片 Z-stack 自动择优（`OrgaQC_2D_Batch_Folder.ijm`）

1. 点击 **`Plugins > Macros > Run...`**，选择 `macros/OrgaQC_2D_Batch_Folder.ijm`。
2. 选择输入目录（可直接选本仓库的 `samples/`，或您自己的扁平 TIFF 文件夹 / 按孔位分文件夹的散片 Z-stack 目录如 `samples/sample_zstack_well_A01/`）。
3. 选择输出目录后点击 **OK**。脚本会自动识别 `sample_zstack_well_A01/well_A01_z01.tif`..`z05.tif`，自动选出清晰度最高的 `well_A01_z03.tif` 执行分割，并汇总生成 `objects_metrics.csv`、`summary_fov_metrics.csv` 与 `qc_overlays/`。

### 方式三：Fiji Jython 脚本（支持可视化弹窗与命令行无头批处理）

在 Fiji 中打开 `File > New > Script...`，选择语言 `Python (Jython)` 并载入 `scripts/orgaqc_2d_batch_fiji.py` 点击 Run；也可通过命令行批量执行：

```bash
ImageJ-win64.exe --ij2 --headless --console ^
  --run scripts/orgaqc_2d_batch_fiji.py ^
  "input_dir='./samples',output_dir='./output',fallback_um_per_px=1.30,threshold_method='Otsu'"
```

---

## 常见显微镜导图速查（Revvity / Keyence）

本插件优先通过 ImageJ 原生能力读取标准无压缩 / LZW 压缩 TIFF，导出明场图时请注意以下要点（**切勿在图像画面中烧录比例尺线条**，避免误检为目标）：

| 成像设备 | 配套软件 | 推荐导出格式 | 关键操作提示 |
| :--- | :--- | :--- | :--- |
| **Revvity**（原 PerkinElmer）Opera Phenix / Operetta CLS | Harmony | 单焦面 TIFF 或按孔位分目录导出的散片 Z-stack TIFF | 仅勾选 Brightfield 明场通道导出；物镜 `μm/px` 可从导出的 `Index.idx.xml` 查得（如 10× 空气镜约 `0.60–1.20 μm/px`） |
| **Keyence** BZ-X800 / BZ-X810 | BZ-X Analyzer | 标准 TIFF（`CH4` 明场通道）或 Z-stack 散片序列（`well_A01_z01.tif`...） | 导出前务必**取消勾选“叠印比例尺 / Scale Bar”**；手动填入物镜标尺（4× 约 `1.89`、10× 约 `0.75`、20× 约 `0.38 μm/px`） |
| **Olympus / Nikon / Zeiss** | cellSens / NIS-Elements / ZEN | 标准 8-bit 或 16-bit 明场 TIFF | 保留物理标尺元数据或在弹窗中手动录入 `μm/px` |

完整图文步骤与目录命名规范详见：[docs/microscope-export-guide.md](./docs/microscope-export-guide.md)。

---

## 从 2D 本地计数升级至 OrgaQC · Vision AI（3D Z-stack / 96 孔板 / 4PL IC50）

本开源 Fiji 插件明确定位为 **“单层清晰焦面 2D 明场图的本地快速计数与 CSV 导出”**（零云端算力成本）。当您的实验进入真实 **3D 基质胶穹顶（Matrigel Dome）多层 Z-stack、密集粘连类器官、96/384 孔板高通量药敏筛选或连续多天时序追踪** 时，单层 2D 阈值分割容易受离焦光晕与不同 Z 深度漏检影响，推荐直接衔接 **OrgaQC · Vision AI** 平台：

| 核心能力 | `orga-fiji-plugin`（MIT 本地 2D） | **OrgaQC · Vision AI**（3D AI 定量与药敏平台） |
| :--- | :---: | :---: |
| 单层清晰 2D 明场肿瘤球 / 类器官计数与 CSV 导出 | ✅ 开箱即用 | ✅ 全面支持 |
| 多层 Z-stack 处理 | 择优提取单层最清晰焦面 | ✅ 全栈 **3D EDoF 全焦融合**（兼容 12/16-bit，消除基质胶离焦光晕） |
| 显微镜私有格式（`.nd2`/`.czi`/`.lif`/`.ome.tif`） | 需先导出为标准 TIFF | ✅ 纯 BSD-3 原生直读 + Folder Watcher 文件夹无侵入监听采集 |
| 复杂粘连与双表型识别（实心暗核 vs 囊状） | 传统灰度阈值 + 分水岭 | ✅ 无标记 AI 实例分割 + Web 暗室 Studio 人工精修与双值封存 |
| 96 / 384 孔板矩阵与实验质控 | 按文件夹输出明细 | ✅ 可视化孔板配置、阳/阴对照容差带、Z-factor 与热力图 |
| 时序追踪与 4PL IC50 药敏拟合 | 需自行导入 Prism / Excel | ✅ 跨天单类器官 ID 追踪、4PL IC50 / 95% CI / R² 及 SCI 出版级矢量图导出 |
| 部署形态 | 本地 Fiji 桌面端 | 公有云 SaaS / 局域网 B/S 私有化（不限装机数并发）/ 仪器商离线 Docker |

- **免登录在线体验 3D Z-stack 示例板（只读 Studio）**：[https://vision.orgaqc.com/vision/sample-studio](https://vision.orgaqc.com/vision/sample-studio)
- **访问 OrgaQC · Vision AI 科研平台**：[https://vision.orgaqc.com](https://vision.orgaqc.com)
- **显微镜 / 成像仪器厂商离线 Docker 白标合作**：[https://vision.orgaqc.com/vision/oem](https://vision.orgaqc.com/vision/oem)

---

## 目录结构

```text
orga-fiji-plugin/
├── LICENSE                                    # MIT 开源许可协议
├── README.md                                  # 英文说明文档
├── README.zh-CN.md                            # 简体中文说明文档
├── macros/
│   ├── OrgaQC_2D_Spheroid_Analyze.ijm         # 单张明场图 / 多帧 TIFF 宏
│   └── OrgaQC_2D_Batch_Folder.ijm             # 文件夹批处理 & 散片 Z-stack 择优宏
├── scripts/
│   └── orgaqc_2d_batch_fiji.py                # 零依赖 Fiji Jython 批处理脚本（支持 GUI/无头运行）
├── samples/
│   ├── generate_sample_data.py                # 零依赖 MIT 合成测试图生成脚本
│   ├── sample_brightfield_spheroids_2d.tif    # 含 1.30 um/px 标尺的 512×512 明场 2D 示例图
│   ├── sample_zstack_well_A01/                # 5 层散片 Z-stack 示例目录（z03 为清晰焦面）
│   └── expected_sample_output.csv             # 标准 20 列 CSV 输出示例表
└── docs/
    ├── microscope-export-guide.md             # Revvity Harmony 与 Keyence BZ-X800 导图操作 SOP
    └── csv-schema-and-orgaqc-upgrade.md       # CSV 字段定义、几何公式与 3D 升级指南
```

---

## 合规与科研用途声明（RUO）

> **科研专用声明（RUO）**：本结果仅反映样本的客观物理形态学测量参数，仅供科学研究使用（RUO），不构成任何临床诊断或治疗依据。

## 开源许可

本仓库采用 [MIT License](./LICENSE) 开源发布，允许高校、科研院所与商业研发团队自由使用、修改与分发。
