[English](../themes-and-customization.md) | **简体中文**

# 主题与界面自定义

Kikite 融合了 **10 套主题**（**8 套精选多色调主题** + **Material You** 与 **Material You AMOLED** 动态主题）、**自动跟随系统浅色/深色主题组合**、**6 套强调色方案**、**Material Color Utilities（Celebi + Score + HCT）**专辑封面取色、无边框桌面窗口、窗口透明与系统托盘控制。

![Kikite 主题：Midnight、Light、Espresso、Sakura 与 Material You（动态）](../images/themes-editorial.png)

---

## 10 套主题（8 套精选多色调 + Material You 动态主题）

可在**设置 → 外观 → 主题**中选择基础表面配色：

| 主题 | 视觉风格 |
|---|---|
| **`Dark`** | 均衡的中性深岩灰色调，适合长时间聆听。 |
| **`Light`** | 清晰高对比度的日间浅色配色，表面层次柔和统一。 |
| **`AMOLED`** | 纯正 `#000000` 极黑画布，专为 OLED 屏幕优化。 |
| **`Midnight`** | 深邃靛蓝夜色系，富有冷色调层次感。 |
| **`Nordic`** | 沉静清冷的极地霜岩灰蓝色调。 |
| **`Espresso`** | 温暖醇厚的烘焙咖啡与深琥珀质感。 |
| **`Sakura`** | 柔和玫瑰粉调的暮色氛围。 |
| **`Forest`** | 浓郁常青与深苔藓绿配色。 |
| **`Material You`** | 自动检测操作系统、桌面环境或 `matugen` / GTK 颜色令牌，并支持实时热重载的动态配色。 |
| **`Material You AMOLED`** | 纯黑 `#000000` AMOLED 背景表面，搭配实时 Material You / `matugen` / 系统强调色。 |

每套精选主题都会将中性表面、边框以及邻近的次级/三级色调与你选择的**强调色**（`Teal`、`Green`、`Blue`、`Purple`、`Orange` 或 `Pink`）细腻协调统一。

在移动端上，Kikite 还支持随所选强调色自动切换**动态应用图标**。

### 自动浅色/深色系统主题组合

开启**设置 → 外观 → 跟随系统浅色/深色**后，你可以分别指定**浅色模式主题**（`Light` 或 `Material You`）与**深色模式主题**（任意支持深色的主题，包括 `Dark`、`AMOLED`、`Midnight`、`Nordic`、`Espresso`、`Sakura`、`Forest`、`Material You` 或 `Material You AMOLED`）。当操作系统外观切换时，Kikite 会自动在你指定的浅色与深色主题间切换。

---

## Material You（系统动态主题与实时热重载）

在**设置 → 外观 → 主题**中选择 **Material You** 或 **Material You AMOLED** 后，Kikite 会自动检测系统动态配色方案，并无需重启即可实时更新界面。

### 自动检测优先级

1. **`~/.config/kikite/colors.json`** — 专用 JSON 颜色令牌文件（非常适合 `matugen`、`wallust` 或自定义壁纸取色脚本）。
2. **GTK4 / GTK3 CSS（`@define-color`）** — 解析 `~/.config/gtk-4.0/gtk.css` 与 `~/.config/gtk-3.0/gtk.css`（支持跟踪 `@import` 指令）中的 Material You / adw-gtk3 / matugen 颜色定义。
3. **XDG Desktop Portal** — 在 Linux 桌面环境（GNOME、KDE Plasma、Hyprland、Sway、Cosmic、Denial 等）上查询 `org.freedesktop.portal.Settings` 的强调色与色彩方案偏好。
4. **平台原生动态配色** — 读取 Android 12+ `CorePalette`（Material You 壁纸取色）以及 Windows / macOS 原生系统强调色。
5. **平台明暗模式回退** — 在 Web 与 iOS 平台上优雅回退为匹配系统浅色/深色模式的 Material 3 `ColorScheme`。

### 实时热重载（`Directory.watch()`）

在桌面端，Kikite 会通过 `Directory.watch()`（带防抖）持续监听 `~/.config/kikite/` 与 GTK 配置目录，因此切换壁纸或用 `matugen` 重新生成配色后，整个 Kikite 界面都会立即热重载生效。

### 开箱即用的 `matugen` 模板

将以下模板保存到 `~/.config/matugen/templates/kikite-colors.json`：

```json
{
  "brightness": "{{mode}}",
  "primary": "{{colors.primary.default.hex}}",
  "on_primary": "{{colors.on_primary.default.hex}}",
  "secondary": "{{colors.secondary.default.hex}}",
  "tertiary": "{{colors.tertiary.default.hex}}",
  "background": "{{colors.background.default.hex}}",
  "surface": "{{colors.surface.default.hex}}",
  "surface_container_low": "{{colors.surface_container_low.default.hex}}",
  "surface_container": "{{colors.surface_container.default.hex}}",
  "surface_container_high": "{{colors.surface_container_high.default.hex}}",
  "on_surface": "{{colors.on_surface.default.hex}}",
  "on_surface_variant": "{{colors.on_surface_variant.default.hex}}",
  "outline": "{{colors.outline.default.hex}}",
  "outline_variant": "{{colors.outline_variant.default.hex}}",
  "error": "{{colors.error.default.hex}}"
}
```

然后在 `~/.config/matugen/config.toml` 中注册该模板：

```toml
[templates.kikite]
input_path = "~/.config/matugen/templates/kikite-colors.json"
output_path = "~/.config/kikite/colors.json"
```

---

## 动态专辑封面氛围（Material Color Utilities：Celebi + Score + HCT）

Kikite 使用 **Google 的 Material Color Utilities**（在 `AmbienceExtractor` 中结合 `QuantizerWu` + `QuantizerWsmeans` Celebi 量化、感知 `Score` 排序与 `HCT` 色调映射）提取专辑封面调色板——色彩保真度媲美 Android 13–15 媒体通知卡片（深色表面采用 `T82` 强调色调、浅色表面采用 `T40`，并内置单色保护机制，让黑白封面保持纯净中性而不泛色）。

可在**设置 → 外观 → 背景氛围**中配置全局氛围模式：

- **`Blur`** — 从专辑封面提取、经 HCT 映射的柔和全出血色彩晕染背景，覆盖详情页与播放器视图。
- **`Cover Blur`** — 直接将当前专辑封面全出血铺满，叠加平滑高斯模糊与对比度遮罩层。
- **`Gradient`** — 由当前封面的主色与辅色生成的多色标平滑渐变背景。
- **`Solid`** — 基于封面色板调制的纯净单色表面。
- **`None`** — 纯净主题背景，不叠加封面着色。

### 按预设定制与全出血无边背景

在[可视化布局编辑器](./player-layouts-and-editor.md)中，每套模块化播放器预设都可以独立覆盖以下选项：
- **背景模式（`bgMode`）：** `theme`、`cover_blur`（可调模糊半径 `bgBlur` sigma `0–48`）、`ambient_blur`、`ambient_gradient`、`cover_dominant`、`cover_secondary` 或 `static_color`（可调遮罩强度 `bgScrim` `0.0–0.9`）。
- **表面模式（`surfaceMode`）：** `theme`、`cover_tinted`、`transparent` 或 `static_color`。
- **强调色与前景色模式：** 可跟随应用主题、动态追踪 `cover_dominant` / `cover_secondary`，或锁定为自定义十六进制颜色（`auto` 自动对比度前景色确保文字在任何封面上都清晰可读）。
- **全出血（`bleed`）：** 为封面、可视化或背景板启用 `bleed: true`，配合 `headerStyle: hidden` 即可打造四边全出血的沉浸式「正在播放」布局。

---

## 桌面窗口外观、透明效果、系统托盘与迷你播放器

### 自定义无边框标题栏 vs. 系统原生标题栏

在 **Linux、macOS 与 Windows** 上，进入**设置 → 外观 → 自定义窗口标题栏（无边框）**：

- **开启（自定义无边框标题栏）：** 在主界面、**设置**与 **Onzoku 管理器**窗口中统一提供贴边、符合菲茨定律的窗口控制按钮，并在 Windows（Win32 DWM）、macOS 与 Linux（原生 Wayland `xdg-decoration-unstable-v1` + 不遮挡滚动条的窄边缘缩放热区）上实现平滑边缘缩放。
- **关闭（原生标题栏）：** 使用操作系统或窗口管理器的标准标题栏与窗口装饰。

> 若切换该选项后 Kikite 弹出提示，请重启应用以干净地应用新的窗口外观。

### 桌面窗口透明与不透明度滑块

在 Linux、macOS 与 Windows 上，开启**设置 → 外观 → 透明窗口**可让窗口表面呈半透明效果（兼容所有主题与系统合成器模糊），并可在 **`20%` 至 `95%`** 之间自由调节**窗口不透明度**。

### 系统托盘、紧凑迷你播放器与后台省电

- **最小化到系统托盘**（**设置 → 外观**）：关闭窗口时让 Kikite 继续在后台托盘运行——Linux 上采用原生 **Wayland StatusNotifierItem（SNI）** 托盘，macOS 与 Windows 上提供原生托盘菜单。
- **紧凑桌面迷你播放器（约 `340×480`）：** 通过桌面窗口控制栏或系统托盘菜单切换为独立的紧凑桌面迷你播放器窗口（约 `340×480`，支持置顶悬浮），将专辑封面、进度条与核心播控按钮常驻于其他窗口之上，随时一键还原完整窗口。
- **下滑收起迷你播放器：** 在应用内底部迷你播放器上向下滑动即可静默收起并停止播放；当队列为空时，迷你播放器会自动收起。
- **生命周期感知后台省电模式：** 窗口失焦、最小化或应用切入后台时自动降低动画与渲染开销，并将音频可视化限制在 **60 Hz 上限**以节省电量与 GPU 资源（详见[音频可视化与播放引擎](./audio-visualizer-and-playback.md#生命周期感知后台省电模式60-hz-可视化上限)）。

---

## 折叠屏、10-Foot 电视模式与高分辨率屏幕

- **10-Foot 电视模式：** 在**设置 → 外观 → 电视 / 10-Foot 模式**（`自动`、`开启`、`关闭`）中随时在标准界面与 Leanback 方向键电视界面之间切换。
- **折叠屏适配（`MediaQuery.displayFeaturesOf`）：** 自动适配**书本模式（Book mode）**（展开播放器与服务端管理界面沿铰链分栏）与**桌面/悬停模式（Tabletop / Flex mode）**（上半屏展示封面/歌词，下半屏放置播控操作）。
- **4K / HiDPI `AppScale`：** 从 `1.0×`（`<= 1280px`）起平滑自适应缩放，在 4K（`3840px+`）显示器上最高可达 `1.55×`。
- **超窄屏与超宽屏：** 针对折叠屏外屏（`< 340dp`）与超宽显示器（`>= 1920dp`）进行了专属布局打磨。

---

## 跨设备同步用户偏好（Onzoku）

连接至 **Onzoku** 服务器时，你的视觉偏好（主题、强调色、背景氛围与自定义播放器布局预设）会在所有设备间自动同步；而与硬件强相关的设置（如本地音频输出设备、缓存容量以及桌面窗口样式）则保持各设备本地独立。
