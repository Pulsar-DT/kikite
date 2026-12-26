[English](../getting-started.md) | **简体中文**

# 快速上手 Kikite

Kikite 是一款跨平台音乐播放器，支持 **[Onzoku](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md)**、任意 **OpenSubsonic / Subsonic** 服务器（如 Navidrome、Gonic 或 Subsonic）以及完全无需服务器的独立**本地文件夹模式**。即使未配置任何服务器，你也可以直接启动 Kikite，以临时访客身份加入好友的 Onzoku 同步听歌（Listen-Along）会话。

![Kikite 桌面端主页](../images/desktop-hero.png)

---

## 支持平台与下载

预构建安装包发布于 [GitHub Releases](https://github.com/Pulsar-DT/kikite/releases)：

| 平台 | 安装包格式 | 核心特性 |
|---|---|---|
| **Linux** | `.deb`、`.rpm`、`.pkg.tar.zst`、`.AppImage`、`.tar.gz`（`x64` 与 `arm64`），另支持 Flatpak、Nix Flake 与 Denial OS | **原生 Wayland + Vulkan + Impeller** 运行器（零 GTK、零 GLib、零 OpenGL、零 X11）、`media_kit`（`libmpv`）、`xdg-decoration` 实时 CSD/SSD 与透明标题栏、Wayland SNI 系统托盘、MPRIS2、XDG Portals、IPC v1、10 段 EQ/DSP、双卡座淡入淡出。 |
| **Windows** | `-setup.exe` / 便携版 `.zip`（`x64`） | `media_kit` 音频引擎、Win32 DWM 无边框/原生与透明标题栏、系统托盘与迷你播放器、SMTC 封面/时间轴/进度拖动、IPC v1、Discord RPC、10 段 EQ/DSP、双卡座淡入淡出。 |
| **macOS** | `.dmg` / `.zip`（Apple Silicon） | `media_kit` 音频引擎、无边框/原生与透明窗口样式、系统托盘与迷你播放器、IPC v1、Discord RPC、10 段 EQ/DSP、双卡座淡入淡出。 |
| **Android** | `.apk`（`--split-per-abi`：`arm64` 与 `armv7`） | `just_audio` + `audio_service`、**Android TV / Google TV / Fire TV**（`LEANBACK_LAUNCHER` 与 10-Foot 方向键界面）、Android Auto（实时 Up Next/流派/电台/播客与自动恢复）、桌面小组件、音量无关 FFT 可视化、**原生软件 10 段 EQ/单声道/平衡 `AudioProcessor`**、Chromecast、本地文件夹（SAF）、折叠屏、Shizuku + PackageInstaller 应用内更新器。 |
| **iOS** | `.ipa`（未签名） | `just_audio` + `audio_service`、Apple CarPlay（实时 Up Next/流派/电台/播客）、Siri（`INPlayMediaIntent`）、Chromecast、`MTAudioProcessingTap` FFT 可视化、本地文件夹（Documents 目录）。 |
| **Web** | `.tar.gz` 静态 SPA / Docker（`ghcr.io/pulsar-dt/kikite`） | `media_kit` HTML5 播放、Web Audio API 10 段 EQ/DSP 与音量无关 `AnalyserNode` 可视化、Web Media Session API，已开箱内置于 `ghcr.io/pulsar-dt/onzoku`。 |

---

## Linux 原生 Wayland + Vulkan + Impeller 与打包

Linux 版 Kikite 作为独立的**原生 Wayland + Vulkan + Impeller** 应用发布——完全不依赖 **GTK**、**GLib**、**OpenGL**、**EGL** 与 **X11**。应用通过基于 Vulkan 的 Flutter Impeller 渲染，支持 `linux-dmabuf-v1`、显式同步（`linux-drm-syncobj-v1`）、`wp_presentation` 垂直同步、`wp_fractional_scale_v1` 分数缩放、`zwp_text_input_v3` 输入法、原生 `wl_data_device_manager` 剪贴板与拖拽、XDG Desktop Portals（`FileChooser`、`OpenURI`）、Wayland SNI 系统托盘，以及基于 `$XDG_RUNTIME_DIR/kikite.instance.sock` 的单实例深度链接分发。

### 在 Linux 上安装

- **Debian / Ubuntu（`.deb`）：**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.deb
  sudo apt install ./kikite-linux-x64.deb
  ```
- **Fedora / openSUSE / RHEL（`.rpm`）：**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.rpm
  sudo dnf install ./kikite-linux-x64.rpm
  ```
- **Arch Linux / CachyOS / EndeavourOS（`.pkg.tar.zst`）：**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst
  sudo pacman -U kikite-linux-x64.pkg.tar.zst
  ```
  仓库中也在 [`linux/packaging/arch/`](../../linux/packaging/arch/README.md) 维护了一份本地 `PKGBUILD`。
- **通用 `.AppImage`：**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.AppImage
  chmod +x kikite-linux-x64.AppImage
  ./kikite-linux-x64.AppImage
  ```
  *（在 `aarch64` Linux 设备上，可将 `.deb`、`.rpm`、`.pkg.tar.zst`、`.AppImage` 或 `.tar.gz` 下载链接中的 `x64` 替换为 `arm64`。）*
- **Flatpak：** 基于 `org.freedesktop.Platform//24.08`（Wayland + Vulkan + PipeWire/PulseAudio）的清单位于 [`linux/packaging/flatpak/`](../../linux/packaging/flatpak/README.md)。
- **Nix / NixOS：** 支持 `x86_64-linux` 与 `aarch64-linux` 的 Flake 配置位于 [`flake.nix`](../../flake.nix)。
- **Denial OS：** 附带 Denial Packages Store（`swcatalog`）元数据的原生 Wayland + Vulkan pacman 打包方案位于 [`linux/packaging/denial/`](../../linux/packaging/denial/README.md)。

---

## 本地文件夹模式（离线，无需服务器）

Kikite 可直接读取设备上的本地目录，作为功能完备的**独立离线音乐播放器**使用，完全无需 OpenSubsonic 或 Onzoku 服务器。

![Kikite 本地文件夹模式](../images/local-folders.png)

### 配置本地文件夹

1. 在首次启动引导页（或随时进入**设置 → 本地音乐** / **设置 → 服务器与账户**）中选择**本地文件夹**（也可以在本地文件夹与任意已保存的 OpenSubsonic/Onzoku 服务器之间一键切换）。
2. 添加一个或多个音乐目录：
   - **桌面端（Linux、macOS、Windows）：** 使用系统原生目录选择器添加文件夹，或直接将文件夹**拖拽**进**设置 → 本地音乐**页面。
   - **Android：** 通过 Android 存储访问框架（SAF `content://` 目录树）授权文件夹。
   - **iOS：** 在**设置 → 本地音乐**中直接添加应用的 **Kikite Documents** 目录。

### 本地文件夹模式包含的功能

- **纯 Dart 增量标签扫描器：** 支持索引 **20+ 音频格式**（`FLAC`、`MP3`、`M4A`、`MP4`、`AAC`、`ALAC`、`OGG`/`OGA`、`OPUS`、`WAV`、`AIFF`/`AIF`/`AIFC`、`APE`、`WV`、`WMA`、`WebM`、`MKA`、`CAF`、`DSF`、`DFF`），并在缺失标签时自动回退解析文件名与目录结构。
- **封面与 ReplayGain：** 提取内嵌封面及目录封面图片（`cover`、`folder`、`front`、`album`、`artwork`、`albumart`，支持 `.jpg`/`.png`/`.webp`），同时读取 ReplayGain 曲目/专辑增益标签实现自动响度标准化。
- **M3U / M3U8 播放列表：** 支持导入已有 `.m3u` / `.m3u8` 播放列表（保留 `#PLAYLIST:` 标题、`file://` URI 与相对路径），并可将本地播放列表导出为扩展 M3U8 格式。
- **内嵌与旁挂歌词及编辑：** 自动读取内嵌歌词与同目录旁挂歌词文件（`.lyricsfile.yaml`、`.lrc`、`.elrc`、`.srt`、`.vtt`、`.ttml`、`.txt`），并支持在[同步歌词编辑器](./lyrics-metadata-and-uploads.md)中直接创作或编辑同步歌词，以原子写入方式保存为旁挂 `.lrc` / `.lyricsfile.yaml`。
- **完整播放器能力：** 专辑、艺人、歌曲、流派、年代、文件夹浏览、即时搜索、10 段 EQ/DSP、双卡座淡入淡出、音量无关可视化以及桌面 IPC v1 均可完全离线运行。

---

## 连接到服务器

1. 启动 Kikite，在首次引导页（或**设置 → 服务器与账户**）通过以下任一方式添加服务器：
   - **手动填写：** 输入**服务器地址（Server URL）**（例如 `https://music.example.com` 或 `http://192.168.1.50:4533`）以及**用户名与密码**（或 **Onzoku API Key**），凭证将通过平台原生的 `SecureCredentialStore` 安全存储，并在支持的接口上使用标准的 **`Authorization: Bearer`** 认证头。
   - **局域网 mDNS 自动发现：** 在添加服务器界面自动发现同一局域网内广播的 Onzoku / OpenSubsonic 实例，点击即可自动填充地址，免去手动输入 IP 与端口。
   - **扫码登录导入（QR Login Import）：** 直接扫描由其他已登录设备或 Onzoku 生成的登录二维码，一键导入服务器配置与认证信息。
2. Kikite 会自动探测 **OpenSubsonic 扩展能力**（`formPost`、`songLyrics`、`songLyrics v2`、`sonicSimilarity`、`indexBasedQueue`、`playbackReport`、`transcodeOffset`），并自动识别 **Onzoku** 服务器，同时建立 **SSE 实时事件流**连接以即时同步曲库、歌单与服务端任务更新。
3. 连接至 **Onzoku** 后，Kikite 会自动解锁专属的 **[Onzoku 管理器（`/onzoku`）](./lyrics-metadata-and-uploads.md)** 工作区、全面焕新的管理上传面板、共享/联邦同步听歌会话、扫码配对、多端偏好同步、服务端 Discord 状态展示、Picard 风格 MusicBrainz 标签匹配、96 维声学分析（Sonic Mix / Acoustic Radio / 声学桥接）、协作歌单与服务端管理控制。

### 认证过期提示与断网重连自动刷新

- **可操作的认证过期横幅（Auth-Expired Banner）：** 当服务器令牌、API Key 或密码失效（例如返回 `401` / 认证失败）时，应用顶部会显示清晰且**可直接操作**的提示横幅，点击即可快速重新登录或更新凭据，无需反复排查错误。
- **断网重连 SWR 自动重新校验（Stale-While-Revalidate）：** 离线或弱网期间优先即时呈现本地缓存数据；网络恢复后，Kikite 会自动在后台执行 SWR 重新校验并刷新陈旧视图，同时重放[离线变更发件箱（Outbox）](./audio-visualizer-and-playback.md#离线下载高可靠同步与离线发件箱)中暂存的操作。

### 多服务器与本地模式切换

你可以在**设置 → 服务器与账户**中同时添加多个 OpenSubsonic/Onzoku 服务器以及**本地文件夹模式**，并随时切换。所有缓存与曲库数据表均按服务器 ID 严格隔离，切换时绝不会串库或混淆元数据。

---

## 临时访客同步听歌（无需服务器）

如果好友邀请你加入 Onzoku 同步听歌（Listen-Along）会话，但你**尚未**拥有 Onzoku 账号或未配置服务器：

1. 在首次引导页（或**添加服务器**界面）点击**以访客身份加入同步听歌**，或直接打开深度链接，例如 `kikite://session/<CODE>?server=https://host.example.com`。
2. 输入**房主服务器地址**、**会话加入码**以及你的**显示名称**。
3. Kikite 会使用仅驻留于内存的**会话级 `guestToken`** 完成认证（不会写入磁盘），并在你离开会话或关闭应用时彻底清除。

完整加入流程与高精度同步机制请参阅[同步听歌与 Discord RPC](./listen-along-and-discord-rpc.md)。

---

## Android TV / Google TV / Fire TV 与 10-Foot 电视模式

Kikite 内置专为 **Android TV、Google TV 与 Fire TV** 遥控器打造的 **10-Foot Leanback 界面**，同时也支持在任意桌面端、平板、手机或 Web 设备上手动开启。

![Kikite 10-Foot Android TV 模式](../images/tv-mode.png)

### 启用与切换

- **电视硬件自动识别：** 在 Android 平台上，Kikite 会自动检测电视设备（`UiModeManager.UI_MODE_TYPE_TELEVISION` / `PackageManager.FEATURE_LEANBACK`），提供 `LEANBACK_LAUNCHER` 入口与电视横幅图标，并直接进入针对 1080p 与 4K 客厅大屏优化的 10-Foot 界面。
- **全平台手动切换：** 打开**设置 → 外观 → 电视 / 10-Foot 模式**（`自动`、`开启` 或 `关闭`），随时也可通过**电视设置 → 退出电视模式**切回标准界面。

### 10-Foot 界面、氛围卡拉 OK 屏保与扫码配对

- **可折叠方向键导航栏：** 使用遥控器即可顺畅浏览**主页**、**音乐库**（专辑、艺人、播放列表、收藏）、**搜索**、**正在播放**、**配对电视**与**设置**。
- **免输入二维码与配对码配对（Onzoku）：**
  1. 在电视首次启动时（或通过**配对电视** / **电视设置 → 配对新服务器**），输入你的 Onzoku 服务器地址，屏幕将显示可扫描二维码（`https://<server>/pair/<CODE>`）与 6 位配对码（`XXX-XXX`，有效期 10 分钟）。
  2. 使用手机扫码（`kikite://pair/<CODE>?server=...` 或 `/pair/<CODE>` 网页接力），或在任意已登录的 Kikite 客户端中打开**设置 → 服务器与账户 → 配对电视 / 设备**。
  3. 确认授权后，电视端将自动获取专属的设备级 API Key，全程无需用遥控器输入账号密码。普通 OpenSubsonic 服务器仍支持**手动登录**。
- **氛围卡拉 OK 屏保与 OLED 防烧屏保护：** 在**电视设置**中可配置**屏保延迟**（`关闭`、`15s`、`20s`、`30s`、`60s`，默认 `20s`），播放期间自动隐藏播控栏并切换为氛围同步歌词卡拉 OK 画面，同时配合 **OLED 防烧屏像素位移**在空闲时微幅漂移界面元素。
- **常驻电视投播目标会话：** 在**电视设置**中默认开启，会自动广播一个单人 Onzoku 同步听歌目标，让手机端可一键将播放接力到电视。

---

## 桌面窗口外观、迷你播放器与 4K / HiDPI 缩放

### 无边框自定义标题栏（主界面、设置与 Onzoku 管理器）

在 **Linux、macOS 与 Windows** 上，Kikite 在主应用、**设置**以及 **Onzoku 管理器**界面均提供贴边、符合菲茨定律（Fitts' law）的无边框自定义标题栏，支持拖动移动窗口、双击最大化与流畅的边缘缩放：

- 可在**设置 → 外观 → 自定义窗口标题栏（无边框）**中切换无边框模式与系统原生窗口装饰。
- 在 Linux Wayland 上，Kikite 支持 `xdg-decoration-unstable-v1` 实时 CSD/SSD 切换、帧同步 Vulkan 窗口缩放，以及不遮挡滚动条操作的窄边缘缩放热区。
- **窗口透明与系统托盘：** 在**设置 → 外观**中开启**透明窗口**并调节**窗口不透明度**滑块（`20%`–`95%`），同时可开启**最小化到系统托盘**（Linux 上支持原生 Wayland SNI 托盘）。
- **紧凑桌面迷你播放器（约 `340×480`）：** 一键切换为精巧的紧凑迷你播放器窗口（默认约 `340×480` 像素，支持置顶悬浮），在桌面角落清晰呈现专辑封面、进度条与核心播控按钮，随时可切回完整主窗口。
- **桌面端拖拽到队列与侧边栏歌单：** 在桌面端浏览曲库时，可直接将任意曲目或专辑**拖拽**至右侧**停靠式播放队列**快速插播/入队，或直接拖放至左侧**侧边栏歌单**中完成添加。
- **下滑收起迷你播放器：** 在底部迷你播放器上向下滑动即可静默收起并停止播放；当播放队列清空时，迷你播放器也会自动收起以释放屏幕空间。

### 自适应 4K / HiDPI `AppScale`

Kikite 会根据屏幕分辨率自动缩放界面排版、间距与控件尺寸：

- 宽度 `<= 1280px` 的显示器保持 `1.0×`。
- 在 `1920px`（1080p）下平滑缩放至 `1.15×`，`2560px`（1440p）下为 `1.30×`，在 4K（`3840px+`）显示器上最高可达 `1.55×`。
- 针对超窄外屏（`< 340dp`）、折叠屏的**书本模式（Book）**与**桌面/悬停模式（Tabletop / Flex）**（`MediaQuery.displayFeaturesOf`）以及超宽屏（`>= 1920dp`），同样内置了专属断点布局。

---

## 常用桌面端键盘快捷键

在桌面端任意界面按下 `?` 即可查看快捷键浮层，或按下 `Ctrl+K` / `Cmd+K` 打开**命令面板（Command Palette）**，实现即时模糊搜索、声学桥接、均衡器与页面跳转。

| 快捷键 | 功能 |
|---|---|
| `Ctrl+K` / `Cmd+K` | 打开命令面板 |
| `?` | 显示键盘快捷键浮层 |
| `Space` | 播放 / 暂停 |
| `←` / `→` | 快退 / 快进 |
| `Shift+←` / `Shift+→` | 上一曲 / 下一曲 |
| `↑` / `↓` | 增大 / 减小音量 |
| `M` | 静音 / 取消静音 |
| `F` | 切换展开正在播放界面 |

---

## 下一步

- 在[播放器布局与可视化编辑器](./player-layouts-and-editor.md)中定制专属的「正在播放」界面
- 在[音频可视化与播放引擎](./audio-visualizer-and-playback.md)中调校 10 段 EQ/DSP、缓存与音量无关可视化
- 在[同步听歌与 Discord RPC](./listen-along-and-discord-rpc.md)中配置同步听歌会话与 Discord 状态展示
- 通过[桌面 IPC 协议（v1）](./ipc.md)对接状态栏、OBS 悬浮窗或自定义脚本
