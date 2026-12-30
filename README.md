# Dust & Gild（《尘与金》）

一款面向 Steam 的 **Godot 4.8 第一人称古董家具捡漏翻新 + 撬夹层开盲盒 + 聚光灯拍卖** 独立游戏（Linux / macOS / Windows 跨平台开发）。

## 核心特性
- **5 件 KOICAD 真实多部件古董家具 `.glb`**（零穿模、独立可交互抽屉/背板/断腿/拉手/暗格藏品）：
  - 双抽复古床头柜（`vintage_nightstand.glb`）
  - 残腿实木靠背椅（`carved_wooden_chair.glb`）
  - 老式四斗古董柜（`antique_chest.glb`）
  - 黄铜喇叭留声机柜（`gramophone_cabinet.glb`）
  - 维多利亚药剂师写字台（`apothecary_desk.glb`）
- **3D 对象空间实时涂抹着色器**：`32×32×32` `ImageTexture3D` 双通道遮罩（打磨去污 → 高光烤漆/鎏金清漆），零 UV 接缝、88% 自动补齐闪光，支持拍卖台 **翻新前/后（Before / After）一键对比**。
- **44.1kHz 程序化 ASMR 音效引擎**：纯内存合成 12 套音效（落台木响、撬木嘎吱、断裂咔嚓、循环砂光、喷漆气流、暗格宝藏和弦、落锤与金币连响）。
- **肉鸽镇店之宝 & 每日 VIP 悬赏**：撬出的暗格宝藏可二选一——**留作桌面天鹅绒托盘镇店之宝（永久被动 Buff）** 或 **随家具打包触发 `+20%` 历史故事溢价拍卖**。

## 环境要求（Linux / macOS 统一版本）
- **Godot 4.8-stable Standard（GDScript 版，无需 .NET）**
- 所有 `.glb`、无缝 PBR 贴图与思源黑体（`assets/fonts/NotoSansSC.ttf`）已入库，**macOS 克隆后无需安装 KOICAD 即可直接运行与开发**。

## 快速启动

### macOS
1. 安装 **Godot 4.8-stable Standard（macOS Universal）**。
2. 克隆仓库并在 Godot 编辑器中导入 `project.godot`，点右上角运行即可（原生 Apple Metal 硬件加速）。

### Linux / WSL2
```bash
# 直接试玩（WSL2 自动启用 NVIDIA D3D12 硬件加速 + WSLg PulseAudio 音效）
./run_game.sh

# 打开 Godot 4.8 编辑器
./run_game.sh --editor
```

## 自动化测试与视觉验收
```bash
# 无头全量单测（市场、评分、拍卖、存档、音效、3D 遮罩、5 件 GLB 绑定）
godot --headless --path . -s tests/run_tests.gd

# 实机渲染自动试玩并截取 5 张 1440x900 关键画面到 .superpowers/playtest_shots/
./run_game.sh -s tests/visual_playtest.gd
```

## 资产重建（可选，需 KOICAD）
```bash
# 所有参数化家具脚本位于 tools/cad/
bash tools/cad/build_assets.sh
```

## 目录结构
- `scripts/core/`：零渲染依赖纯逻辑（图鉴、市场/VIP、评分器、拍卖引擎、存档、全局状态）
- `scripts/audio/`：`sfx_synth.gd` 44.1kHz 程序化 ASMR 音效合成
- `scripts/workbench/`：3D 体素涂抹遮罩、KOICAD 多部件家具加载器、暖光工作台与 4 工具控制
- `scripts/ui/`：暖木黄铜风格 HUD、旧货市场、聚光灯拍卖台、工具升级与宝藏二选一弹窗
- `shaders/restoration.gdshader`：Triplanar 木纹 + 双阶段涂抹 + Before/After 对比着色器
- `assets/`：5 件 `.glb` 模型、4 套无缝 PBR 贴图、`NotoSansSC.ttf` 字体
- `docs/superpowers/`：设计文档与各阶段实施计划
