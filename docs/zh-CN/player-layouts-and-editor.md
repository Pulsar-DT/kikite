[English](../player-layouts-and-editor.md) | **简体中文**

# 播放器布局与可视化编辑器

Kikite 的**模块化播放器布局引擎 v2** 让你可以自由设计、定制、预览并分享专属的「正在播放」界面。你可以在**设置 → 播放器布局**中管理布局，或直接从展开播放器点击编辑按钮进入编辑器。

![Kikite 移动端竖屏布局展示](../images/mobile-layouts-showcase.png)

---

## 方向分桶：竖屏（Portrait）与横屏（Landscape）

布局按屏幕方向独立保存，让手机、平板与桌面显示器各自拥有最符合人体工学的设计：

- **竖屏（Portrait，`6×12` 网格，默认 9:16 比例）** — 当 `height > width` 时自动启用（手机、竖屏显示器、窄分屏窗口）。
- **横屏（Landscape，`12×8` 网格，默认 16:9 比例）** — 当 `width >= height` 时自动启用（桌面窗口、横屏平板、处于书本模式的折叠屏）。

你可以在同一套预设中分别编辑两个方向，并在可视化编辑器中随时切换预览。

---

## 10 套内置默认预设

Kikite 预置了 **10 套精选默认预设**（每套均针对竖屏与横屏分别精心调校），并附带通用辅助子布局（`_Lyrics` 与 `_Queue`）：

| 预设 | 风格与适用场景 |
|---|---|
| **`Immersive`** | 默认氛围感播放器，配备全出血封面渐变氛围、精致圆角封面、行内音频规格、可折叠侧边栏与无干扰播控栏。 |
| **`Lumina`** | 无边框氛围歌词体验，结合动态封面氛围、实时同步歌词、音量滑块以及一键切换 `_Queue` 队列。 |
| **`Pulse`** | 面向竖屏的现代布局，融合醒目专辑封面、波形/胶囊进度条、行内评分与快捷操作控件。 |
| **`Horizon`** | 均衡的多面板分栏仪表盘，同时呈现专辑封面、音频信号路径、聚焦歌词与快捷操作。 |
| **`Wave`** | 富有表现力的专辑封面搭配流畅面积频谱可视化，以及 `_Lyrics` 与 `_Queue` 快捷布局切换按钮。 |
| **`Hi-Res`** | 专为音频发烧友打造，突出展示编码格式、码率、音质配置、ReplayGain 信号路径、队列与精准播控栏。 |
| **`Prism`** | 利落高对比度的模块化竖屏与桌面布局，采用清晰卡片几何线条与封面色调点缀。 |
| **`Aura`** | 柔和通透的封面背景氛围布局，突出视觉流动感与极简界面元素。 |
| **`Console`** | 工作室控制台风格，集成灵感源自 AudioMotion 的热力渐变 LED 频谱分析仪、实时 10 段参量均衡器、音频规格与停靠式队列。 |
| **`Turntable`** | 黑胶唱盘休闲布局，将旋转黑胶封面置于环形音频可视化中央，搭配聚焦歌词与氛围时钟。 |

![Kikite Console 布局](../images/layout-console.png)

![Kikite Turntable 布局](../images/layout-turntable.png)

### 子布局（`_Lyrics` 与 `_Queue`）

任何名称以下划线（`_`）开头的预设——例如内置的 **`_Lyrics`** 与 **`_Queue`**——都会被识别为**子布局（Sub-Layout）**：

- 子布局会自动收纳排序至预设选择列表底部并以柔和样式呈现，避免干扰你的主布局清单。
- 可以为 **`布局按钮`（`layoutSwitch`）** 磁贴绑定跳转至 `_Lyrics` 或 `_Queue`，并使用特殊目标 **`__back__`**（`layoutBack`）返回上一个布局（`backSteps` 可配置 `0` 至 `10`，设为 `0` 时直接返回主布局）。

---

## 全部 23 个原子模块

每个模块化布局都由 **23 个可自由编排的原子模块**构成，在可视化编辑器面板中分为 5 大类别：

### 媒体（Media）
1. **`artwork`（专辑封面）** — 支持 `contain`/`cover` 填充方式、形状（`rounded`、`square`、`circle` 以及带旋转动画的 `vinyl` 黑胶）、边缘羽化（`none`、`bottom`、`radial`）与立体阴影；在展开播放器中支持**封面交互手势**（**左右滑动切歌**，以及**双击左侧/右侧快退或快进 `±10s`**）。
2. **`visualizer`（音频可视化）** — 支持按磁贴独立覆盖完整 `VisualizerConfig`（全平台音量无关、后台省电模式 60 Hz 帧率上限；7 种风格、3 种配色模式、12–1024 频段、灵敏度、平滑度、柱间距、峰值保持、倒影）。
3. **`spacer`（占位 / 背景板）** — 视觉留白或装饰背景面板（`empty`、`divider_h`、`divider_v`、`glass_card`）。

### 信息（Info）
4. **`trackInfo`（曲目信息）** — 显示标题、艺人、专辑，支持对齐方式（`left`、`center`、`right`）、字号缩放（`0.7×`–`1.6×`）、行内音频规格、合并艺人/专辑行、强调色艺人名、尾部快捷操作以及可选副标题头。
5. **`audioSpecs`（音频规格与编码）** — 显示编码格式、采样率、位深、码率与 ReplayGain 徽章（`auto`、`inline_line`、`badge_pill`、`pills`、`table`）。
6. **`signalPath`（音频信号路径）** — 详细展示从音源到输出端的完整音频链路。
7. **`upNextPreview`（下一曲预览条）** — 紧凑展示播放队列中下一首曲目的预览条。
8. **`clock`（氛围时钟）** — 实时时钟，支持 12/24 小时制切换（`clock24h`）与可选日期显示（`clockShowDate`）。

### 控制（Controls）
9. **`seekbar`（进度条）** — 4 种视觉样式（`slider`、`thick_pill`、`waveform`、`minimal_line`）、时间戳位置（`below`、`inline`、`above`、`hidden`）以及已播/剩余时长切换；内置**桌面悬停时间预览（Hover Preview）**、**有声书/长音频书签刻度（Bookmark Ticks）**以及 **A-B 循环区间括号（A-B Loop Brackets）** 视觉标记。
10. **`playbackButtons`（播放控制按钮）** — 可选按钮组合（`play_only`、`prev_play_next`、`full_5`、`with_skip15`）、播放键样式（`filled_circle`、`white_circle`、`squircle`、`plain_icon`、`outlined`）、间距模式（`spread`、`clustered`）与按钮缩放（`0.7×`–`1.5×`）。
11. **`volumeSlider`（音量滑块）** — 支持水平或垂直方向、多种样式（`slider`、`thick_pill`、`compact`）以及可选静音/音量图标。
12. **`transport`（一体化播控栏）** — 紧凑的一站式播控模块，支持可选进度条、音量控制以及随机/循环模式覆写。

### 操作（Actions）
13. **`actionBar`（操作栏）** — 水平或垂直排列的可定制播放器操作栏（`icon_only`、`icon_with_label`、`pills`、`segmented`），支持逐项覆写图标与颜色。
14. **`actionButton`（单个功能按钮）** — 可触发全部 24 项标准播放器操作（`dismiss`、`playPause`、`previous`、`next`、`shuffle`、`repeat`、`skipBack15`、`skipForward15`、`favorite`、`more`、`queue`、`lyrics`、`devices`、`cast`、`speed`、`sleepTimer`、`quality`、`equalizer`、`addToPlaylist`、`share`、`mute`、`layoutSwitch`、`layoutBack`、`editLayout`），支持 `icon_only`、`filled_circle`、`white_circle`、`squircle`、`pill` 或 `outlined` 样式。
15. **`layoutSwitch`（布局切换按钮）** — 专用于切换其他预设或子布局的按钮（`pill`、`icon_only`、`text_tab`、`fab`）。
16. **`rating`（星级评分）** — 交互式 1–5 星曲目评分控件。
17. **`quickChips`（快捷操作胶囊）** — 紧凑排列的快捷实用功能胶囊栏。

### 面板（Panels）
18. **`lyrics`（同步歌词）** — 支持多种模式（`scrolling`、`spotlight`、`caption`）、对齐方式（`left`、`center`、`right`）、卡拉 OK 逐字同步开关、缩放（`0.7×`–`1.5×`）、上下边缘渐隐、点击行为（`seek` 或 `open_lyrics`）、可选 `Queue | Lyrics` 标签切换（`showQueueTab`）配独立**歌词标签背景**（`lyricsBackgroundStyle`），以及**全屏时隐藏背景**（`hideBgInFullscreen`，默认开启）。
19. **`queue`（播放队列）** — 基于统一的 `SharedQueueList`，支持拖拽排序、一键移除、滑动删除、桌面端从曲库直接拖入曲目/专辑、队列替换撤销缓冲区与可调行密度。
20. **`equalizer`（10 段均衡器）** — 实时交互式 10 段参量均衡器与前级增益面板。
21. **`sessions`（听歌会话与输出设备）** — 实时同步听歌会话与音频输出设备切换面板。
22. **`library`（曲库与搜索浏览器）** — 停靠在播放器工作区内的曲库与搜索浏览面板。
23. **`albumTracklist`（专辑曲目列表）** — 当前正在播放专辑的完整曲目列表。

---

## 可视化编辑器与精细定位

### 网格密度（`1×`–`4×`）与归一化相对坐标

可视化编辑器支持 **`1×`、`2×`、`3×` 与 `4×` 吸附网格密度**：

- 每个磁贴均存储精确的归一化相对坐标（`0.0..1.0` 范围内的 `normX`、`normY`、`normW`、`normH`），同时保留向后兼容的网格跨度。
- **切换网格密度绝不会导致已有磁贴偏移**——你可以先在 `1×` 网格下摆放主面板，再切到 `2×` 或 `4×` 精调按钮、分割线或悬浮层，而不会打乱画布上已有的任何内容。

### 磁贴重叠、Z 轴层级、闲置隐藏与全出血

- **允许重叠（`allowOverlap`）与 Z 轴层级（`zIndex`）：** 可将磁贴相互叠放（例如将 `artShape: vinyl` 的 `artwork` 居中叠放在 `radial` `visualizer` 之上，或在封面上悬浮一个 `layoutSwitch` 按钮）。
- **全出血（`bleed`）：** 允许磁贴忽略画布内边距，直接延伸至视口四边。
- **闲置自动隐藏与可折叠面板：** 可选在无操作时淡出控件，并在侧边面板收起时让相邻磁贴自动平滑扩展填补空间。
- **画布设计令牌：** 按预设自定义 `canvasPadding`（`0–40`）、`tileGap`（`0–28`）与 `tileRadius`（`0–28`）。

### 通用单磁贴配色、表面样式与图标

每个磁贴均支持细粒度的外观覆写：
- **配色：** `fgColor`、`accentColor`、`iconColor`、`borderColor` 与自定义背景 `bgColor`（支持 `#RGB`、`#RRGGBB` 或 `#AARRGGBB`）。
- **表面与装饰：** `bgStyle`、`showBorder`、`showHeader`、`opacity`（`0.05`–`1.0`）、单磁贴 `radius` 覆写与 `shadow` 阴影。
- **自定义图标：** 内置 40+ 精选 Lucide 图标键名（`play`、`heart`、`star`、`lyrics`、`queue`、`disc`、`wave`、`sparkles`、`layers`、`radio` 等），可供按钮与操作栏选用。

### 顶栏外观与拉出抽屉样式

每套预设均可通过 `WorkspaceStyleConfig` 独立配置顶部状态栏与底部拉出式队列/歌词抽屉：

- **`headerStyle`：**
  - `standard` — 完整播放器顶栏
  - `minimal` — 紧凑低调的精简顶栏
  - `hidden` — 完全隐藏，适合全出血自定义布局（如需返回按钮可搭配 `dismiss` 类型的 `actionButton`）
- **`bottomDrawerMode`：**
  - `auto` — 当布局内尚未包含队列/歌词面板时自动显示底部拉出抽屉
  - `always` — 始终显示底部拉出抽屉
  - `never` — 隐藏底部拉出抽屉
- **拉出抽屉样式：** 可自定义 `drawerBgMode`（`auto`、`cover_tinted`、`transparent`、`static_color`）、`drawerBgHex`、`drawerFgHex`、`drawerAccentHex`、`drawerOpacity`（`0.2`–`1.0`）与 `drawerRadius`（`0`–`32`）。

---

## 实时预设预览、草稿/撤销与键盘快捷键

### 实时预设预览
在**设置 → 播放器布局**中点击任意预设的**预览（Preview）**，即可打开交互式全屏**实时预设预览**窗口。它会直接渲染你当前正在播放的真实曲目、实时频谱可视化与可用控件，确认满意后再应用。

### 本地草稿、撤销/重做与未保存保护
在可视化布局编辑器中直接编辑布局时：
- 所有改动都会先应用到独立的**本地草稿**中（在你明确保存前不会修改已生效布局，退出时若存在未保存修改还会弹出确认保护提示）。
- 完整的**撤销 / 重做**历史栈支持逐步回退或重做磁贴移动、缩放、样式修改与删除操作。

### 可视化编辑器键盘快捷键

| 快捷键 | 功能 |
|---|---|
| `Ctrl+Z` / `Cmd+Z` | 撤销 |
| `Ctrl+Shift+Z` / `Cmd+Shift+Z` / `Ctrl+Y` | 重做 |
| `Ctrl+S` / `Cmd+S` | 就地保存布局草稿 |
| `Ctrl+D` / `Cmd+D` | 复制选中磁贴 |
| `方向键` | 按 1 个网格步长微移选中磁贴 |
| `Shift+方向键` | 按 1 个网格步长调整选中磁贴尺寸 |
| `Delete` / `Backspace` | 删除选中磁贴 |
| `Escape` | 退出实时预览或取消选中当前磁贴 |

---

## 导入、导出与跨设备同步预设

- **账户同步（Onzoku）：** 你的自定义预设与当前激活的布局选择会自动同步到你的 Onzoku 用户配置，在多台设备间保持一致。
- **剪贴板分享（Base64 / JSON）：** 在**设置 → 播放器布局**中可通过布局剪贴板一键复制或粘贴任意预设，格式为循环安全、紧凑的 `kikite-layout:v1:<base64>` 字符串（也兼容原始 JSON）。
