<p align="center">
  <a href="README.md">English</a> | <strong>简体中文</strong>
</p>

<div align="center">
  <img src="assets/icons/kikite-github-icon.svg" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>面向 OpenSubsonic、<a href="https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md">Onzoku</a> 与独立本地文件夹的统一跨平台音乐播放器 — 基于 Flutter 构建，支持桌面端、移动端、电视端、折叠屏、Web 与车载系统。</strong></p>

  <p>
    <a href="https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md"><img src="https://img.shields.io/badge/Companion%20Server-Onzoku-0f766e?style=flat-square&logo=go&logoColor=white" alt="Companion Server: Onzoku" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/releases"><img src="https://img.shields.io/github/v/release/Pulsar-DT/kikite?include_prereleases&style=flat-square&color=0f766e" alt="Release" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/Pulsar-DT/kikite/release.yml?style=flat-square&label=CI" alt="CI" /></a>
    <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-0f766e?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/OpenSubsonic-1.16.1-0f766e?style=flat-square" alt="OpenSubsonic" />
    <a href="LICENSE"><img src="https://img.shields.io/github/license/Pulsar-DT/kikite?style=flat-square&color=334155" alt="License" /></a>
  </p>

  <p>
    <a href="#下载"><strong>下载</strong></a> •
    <a href="#界面预览">界面预览</a> •
    <a href="#核心亮点">核心亮点</a> •
    <a href="https://github.com/Pulsar-DT/kikite/wiki"><strong>Wiki</strong></a> •
    <a href="docs/zh-CN/README.md">文档</a> •
    <a href="https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md">桌面集成</a> •
    <a href="#从源码构建">源码构建</a> •
    <a href="https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md">Onzoku 服务端</a> •
    <a href="PRIVACY.md">隐私政策</a>
  </p>
</div>

<p align="center">
  <img src="docs/images/desktop-hero.png" alt="Kikite 桌面端主页与快速精选" width="100%" />
</p>

---

## 下载

预构建的安装程序与软件包会自动发布在 **[GitHub Releases](https://github.com/Pulsar-DT/kikite/releases)**：

| 平台 | 直接下载（最新版本） | 说明 |
|---|---|---|
| **Windows** | [`.exe` 安装程序](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64-setup.exe) · [`.zip` 便携版](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64.zip) | x64 Inno Setup 安装包与便携压缩包；支持 SMTC、IPC v1、10 段 EQ/DSP |
| **macOS** | [`.dmg`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.dmg) · [`.zip`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.zip) | Apple Silicon 原生应用包；支持 IPC v1、10 段 EQ/DSP |
| **Linux** | [`x64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.deb) · [`x64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.rpm) · [`x64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst) · [`x64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.AppImage) · [`x64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.tar.gz)<br>[`ARM64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.deb) · [`ARM64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.rpm) · [`ARM64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.pkg.tar.zst) · [`ARM64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.AppImage) · [`ARM64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.tar.gz) | **原生 Wayland + Vulkan + Impeller**（零 GTK、零 OpenGL、零 X11）；支持 Debian/Ubuntu、Fedora/openSUSE、Arch、[Flatpak](linux/packaging/flatpak/README.md)、[Nix Flake](flake.nix) 与 [Denial OS](linux/packaging/denial/README.md) |
| **Android** | [`arm64 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-arm64.apk) · [`armv7 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-armv7.apk) | 支持 Android Auto（自动恢复播放）、**Android TV / Google TV / Fire TV**（Leanback 10-Foot 界面）、桌面小组件、10 段 EQ、Chromecast 与折叠屏 |
| **iOS** | [`.ipa`（未签名）](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-ios-unsigned.ipa) | 支持 Apple CarPlay 与 Siri 语音播放 |
| **Web** | [`.tar.gz` 静态 SPA](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-web.tar.gz) · [`ghcr.io/pulsar-dt/kikite`](https://github.com/Pulsar-DT/kikite/pkgs/container/kikite) | 支持 Web Audio API 10 段 EQ/DSP 与音量无关频谱可视化；已**开箱内置**于 [`ghcr.io/pulsar-dt/onzoku`](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md) |

兼容**任意 OpenSubsonic / Subsonic 服务器**（[Onzoku](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md)、Navidrome、Gonic、Subsonic），也支持完全离线的**[本地文件夹模式](docs/zh-CN/getting-started.md#本地文件夹模式离线无需服务器)**，或通过[临时访客模式](docs/zh-CN/listen-along-and-discord-rpc.md)在**无需配置任何服务器**的情况下直接加入好友的 Onzoku 同步听歌（Listen-Along）会话。

---

## 界面预览

### 模块化正在播放布局（桌面端与移动端）

<p align="center">
  <img src="docs/images/layout-immersive.png" alt="Kikite Immersive 默认播放器布局" width="100%" />
  <sub><strong><code>Immersive</code> — 默认氛围感播放器</strong> · 基于 Material Color Utilities（Celebi/Score/HCT）的全出血封面氛围背景、圆角专辑封面、行内音频规格与无干扰播控栏。</sub>
</p>

<p align="center">
  <img src="docs/images/mobile-layouts-showcase.png" alt="Kikite 移动端竖屏布局：Immersive、Lumina、Pulse、Horizon、Wave 与 Turntable" width="100%" />
  <sub><strong>内置移动端布局（<code>Immersive</code>、<code>Lumina</code>、<code>Pulse</code>、<code>Horizon</code>、<code>Wave</code> 与 <code>Turntable</code>）</strong> · 23 个可自由编排的原子模块、10 套预设、实时预设预览与可自定义拉出抽屉。</sub>
</p>

<details>
  <summary><strong>更多桌面端播放器布局（<code>Console</code>、<code>Lumina</code>、<code>Turntable</code>、<code>Horizon</code>、<code>Hi-Res</code> 与 <code>Wave</code>）</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/layout-console.png" alt="Kikite Console 播放器布局" width="100%" />
    <sub><strong><code>Console</code></strong> · 热力渐变 LED 频谱分析仪、实时 10 段均衡器、音频规格与停靠式播放队列。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-lumina.png" alt="Kikite Lumina 无边框氛围歌词布局" width="100%" />
    <sub><strong><code>Lumina</code></strong> · 动态封面氛围背景搭配实时同步歌词，并支持一键切换 <code>_Queue</code> 队列子布局。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-turntable.png" alt="Kikite Turntable 黑胶唱盘休闲布局" width="100%" />
    <sub><strong><code>Turntable</code></strong> · 环形音频可视化中旋转的黑胶封面，搭配聚焦歌词与氛围时钟。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-horizon.png" alt="Kikite Horizon 播放器布局" width="100%" />
    <sub><strong><code>Horizon</code></strong> · 多面板仪表盘布局，同时呈现专辑封面、音频信号路径、聚焦歌词与快捷操作。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-hires.png" alt="Kikite Hi-Res 发烧友播放器布局" width="100%" />
    <sub><strong><code>Hi-Res</code></strong> · 突出显示编码格式、码率、音质配置与 ReplayGain 信号路径，搭配队列与精准播控。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-wave.png" alt="Kikite Wave 播放器布局" width="100%" />
    <sub><strong><code>Wave</code></strong> · 富有表现力的专辑封面搭配流畅面积频谱可视化，以及 <code>_Lyrics</code> / <code>_Queue</code> 快捷切换按钮。</sub>
  </p>
</details>

### 主题、本地文件夹、10-Foot 电视模式与音频 DSP

<p align="center">
  <img src="docs/images/themes-editorial.png" alt="Kikite 主题：Midnight、Light、Espresso、Sakura 与 Material You（动态）" width="100%" />
  <sub><strong>10 套主题（8 套精选配色 + Material You 与 Material You AMOLED）</strong> · 自动跟随系统浅色/深色主题组合、Material Color Utilities（Celebi/Score/HCT）封面取色、桌面窗口透明与不透明度滑块、<code>matugen</code>/GTK/XDG Portal 实时热重载。</sub>
</p>

<p align="center">
  <img src="docs/images/tv-mode.png" alt="Kikite 10-Foot Android TV Leanback 模式" width="100%" />
  <sub><strong>10-Foot Android TV / Leanback 模式</strong> · 在 Android TV / Google TV / Fire TV 上自动启用（亦可在任意设备上手动切换），提供方向键货架浏览、氛围卡拉 OK 屏保、OLED 防烧屏像素位移与免输入扫码配对。</sub>
</p>

<p align="center">
  <img src="docs/images/local-folders.png" alt="Kikite 本地文件夹模式" width="100%" />
  <sub><strong>本地文件夹模式（无需服务器）</strong> · 纯 Dart 增量标签扫描器，支持 20+ 音频格式、内嵌与文件夹封面、ReplayGain、M3U/M3U8 播放列表以及完全离线的旁挂 <code>.lrc</code> 歌词编辑。</sub>
</p>

<p align="center">
  <img src="docs/images/eq-dsp.png" alt="Kikite 10 段均衡器、发烧级 DSP 与双卡座淡入淡出" width="100%" />
  <sub><strong>10 段均衡器、发烧级 DSP 与双卡座淡入淡出</strong> · 前级增益、自定义预设、单声道混音、立体声平衡、跳过静音、音高偏移、独占模式、A-B 循环、软拐点真峰值限幅器、夜间模式 DRC 以及专辑感知双卡座重叠淡入淡出。</sub>
</p>

<p align="center">
  <img src="docs/images/desktop-mini-player.png" alt="Kikite 桌面紧凑迷你播放器（竖屏画中画与超紧凑横条模式）" width="100%" />
  <sub><strong>桌面紧凑迷你播放器</strong> · 专属 ~340×480 竖屏画中画窗口与 320×180 超紧凑横条模式，支持置顶图钉、封面氛围模糊背景、可拖动进度条以及可展开的「接下来播放」队列抽屉。</sub>
</p>

<details>
  <summary><strong>更多应用界面（同步听歌会话、同步歌词编辑器、移动端浏览与 Picard 风格 MusicBrainz 标签器）</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/modular-sessions.png" alt="联邦同步听歌会话与实时同步队列" width="100%" />
    <sub><strong>联邦与访客同步听歌会话</strong> · 支持跨服务器与临时访客会话，提供 NTP/RTT 协同起播、PLL 微同步、循环同步、快速「在此设备收听」接力以及 Discord 加入邀请。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/lyrics-editor.png" alt="同步歌词编辑器" width="100%" />
    <sub><strong>同步歌词编辑器</strong> · 拖拽式多格式导入/导出（<code>.lrc</code>、<code>.elrc</code>、<code>.srt</code>、<code>.vtt</code>、<code>.ttml</code>、<code>.ass</code>、<code>.txt</code>）、直接发布到 LRCLIB，并为 Onzoku 与本地文件夹提供会话安全的编辑体验。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/mobile-shell.png" alt="Kikite 移动端体验：主页、专辑详情与接下来播放队列" width="100%" />
    <sub><strong>移动端体验</strong> · 原生 iOS 与 Android 应用，支持离线下载、Chromecast、Android Auto、Apple CarPlay、Siri 以及下滑收起的迷你播放器。</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/tagger-uploads.png" alt="流式文件夹上传与 Picard 风格 MusicBrainz 标签器" width="100%" />
    <sub><strong>Picard 风格 MusicBrainz 标签器与 Onzoku 管理器</strong> · 可视化候选发行匹配、逐曲差异对比、搜索/MBID 对话框、浏览器 <code>[Tagger]</code> <code>tport</code> 监听、纯 POST 发行版与录音投稿（Seeding）以及一键 MetaBrainz OAuth2 登录。</sub>
  </p>
</details>

---

## 核心亮点

- **Linux 原生 Wayland + Vulkan + Impeller 与全套打包体系** — 自研独立 Linux 运行器，**零 GTK、零 GLib、零 OpenGL、零 X11**，支持帧同步 Vulkan 窗口缩放、Wayland SNI 系统托盘、XDG Portals，并提供 `.deb`、`.rpm`、`.pkg.tar.zst`（Arch）、`.AppImage`、`.tar.gz`、Flatpak、Nix Flake 与 Denial OS 安装包。（[指南 →](docs/zh-CN/getting-started.md#linux-原生-wayland--vulkan--impeller-与打包)）
- **独立本地文件夹模式** — 无需配置任何服务器即可完全离线使用 Kikite：纯 Dart 增量标签扫描器（20+ 格式）、ReplayGain、文件夹与内嵌封面、M3U/M3U8 导入导出以及旁挂 `.lrc` / `.lyricsfile.yaml` 歌词编辑。（[指南 →](docs/zh-CN/getting-started.md#本地文件夹模式离线无需服务器)）
- **跨平台桌面 IPC v1 与集成生态** — 统一的本地 HTTP/JSON + SSE（Linux/macOS 另支持 Unix 套接字）桥接协议，附带发现文件、`/search`、`/cover`、`/lyrics` 与播放控制接口。现成插件托管于 **[`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)**，涵盖 **Waybar、Polybar、Hyprland、KDE Plasma、Denial、SketchyBar、macOS MenuBar、Windows、OBS、`kikite-ctl` 与 Go SDK**。（[协议 →](docs/zh-CN/ipc.md)）
- **10 段 EQ、发烧级 DSP、智能播放与音量无关频谱可视化** — 带前级增益与自定义预设的 10 段均衡器（桌面端、**Android 原生软件 10 段 EQ/单声道/立体声平衡 `AudioProcessor`**、Web）、**软拐点真峰值限幅器与夜间模式 DRC**、ReplayGain **无标签曲目回退前级增益**、**专辑感知智能双卡座淡入淡出**、**吞吐量感知自适应音质（迟滞防抖）**、跳过静音、音高偏移、独占模式、A-B 循环、**有声书/长音频自动书签与智能回退**、扩展睡眠定时器（`+5m`/`+15m`/当前专辑结束）、**队列替换撤销缓冲区**、**生命周期感知后台省电模式（可视化 60 Hz 上限）**、500 MiB 完整性校验音频/封面缓存，以及**全平台 7 种风格的音量无关实时 FFT 可视化**。（[指南 →](docs/zh-CN/audio-visualizer-and-playback.md)）
- **紧凑桌面迷你播放器、手势交互与高可靠离线体验** — 约 `340×480` 的**紧凑桌面迷你播放器窗口**、**桌面端拖拽**曲目/专辑至停靠式队列与侧边栏歌单、展开播放器**封面手势**（滑动切歌、双击 `±10s`）与**进度条悬停预览 / 书签刻度 / A-B 循环括号**；支持**跨歌单与流派的统一搜索及无缝离线回退**、弹性离线下载（指数退避重试、一键重试全部失败项、并发控制、校验与修复）与**「保持离线同步」双向自动清理**，以及**持久化合并式离线变更队列与发件箱（Outbox）**。（[布局 →](docs/zh-CN/player-layouts-and-editor.md) · [音频与离线 →](docs/zh-CN/audio-visualizer-and-playback.md)）
- **局域网发现、无缝重连与跨仓库客户端生态** — 支持**局域网 mDNS 自动发现**与**扫码登录导入**、可操作的**认证过期横幅**与断网重连 **SWR 自动刷新**；内置 `Authorization: Bearer` 认证头与 **SSE 实时事件流**、**Sonic Mix**、**Acoustic Radio**、**固化智能歌单**、**协作歌单角色权限**、**冲突安全歌单增量补丁**，以及**兼容 ListenBrainz 协议的多目标 Scrobbling**（不含 Last.fm）。（[快速上手 →](docs/zh-CN/getting-started.md) · [元数据与曲库 →](docs/zh-CN/lyrics-metadata-and-uploads.md)）
- **高精度同步听歌与 Discord RPC** — 支持共享、联邦与免配置临时访客会话，具备 NTP/RTT 协同起播、**PLL 微同步**、**循环同步**、快速**「在此设备收听」**无缝接力、二维码分享，以及客户端和服务端双模式 Discord RPC。（[指南 →](docs/zh-CN/listen-along-and-discord-rpc.md)）
- **Picard 风格 MusicBrainz 标签器与多格式歌词编辑器** — 可视化候选匹配与逐曲差异预览、搜索/MBID 查询、浏览器 `[Tagger]` `tport` 回环监听、纯 POST 的 MusicBrainz 发行版（`/release/add`）与独立录音（`/recording/create`）投稿，以及**一键 MetaBrainz OAuth2（PKCE）**登录；同时内置会话安全的歌词编辑器，支持拖拽导入/导出多种格式（`.lrc`、`.elrc`、`.srt`、`.vtt`、`.ttml`、`.ass`、`.txt`）与 **LRCLIB 直接发布**。（[指南 →](docs/zh-CN/lyrics-metadata-and-uploads.md)）
- **模块化播放器布局引擎 v2 与 10 套主题** — 23 个可自由组合的原子模块、10 套预设、竖屏/横屏独立配置、本地草稿与撤销/重做、剪贴板布局分享、**Material You AMOLED**、**Material Color Utilities（Celebi/Score/HCT）**封面取色、桌面窗口透明与不透明度滑块、无边框设置/管理器标题栏，以及下滑收起迷你播放器。（[布局 →](docs/zh-CN/player-layouts-and-editor.md) · [主题 →](docs/zh-CN/themes-and-customization.md)）
- **Android TV 10-Foot 模式、焕新上传管理与车载生态** — 支持方向键操控的 Leanback 电视界面，内置氛围卡拉 OK 屏保、OLED 像素位移与扫码配对；统一的 **Onzoku 管理器（`/onzoku`）**与全面焕新的**管理上传面板**（**Beets 标签队列**与**音乐曲库管理**）；流派/年代/文件夹浏览、声学桥接（Acoustic Bridge）、智能播放列表、折叠屏、Chromecast、Siri，以及支持实时 **Up Next / 流派 / 电台 / 播客**的 **Apple CarPlay 与 Android Auto**。（[指南 →](docs/zh-CN/getting-started.md#android-tv--google-tv--fire-tv-与-10-foot-电视模式)）

---

## 文档与 Wiki

完整使用指南托管在 **[Kikite GitHub Wiki](https://github.com/Pulsar-DT/kikite/wiki)** 以及本仓库的 [`docs/zh-CN/`](docs/zh-CN/README.md) 目录中：

| 指南 | 内容概览 |
|---|---|
| **[快速上手](docs/zh-CN/getting-started.md)** | 支持平台、Linux Wayland+Vulkan 安装包、本地文件夹模式、mDNS 局域网发现与扫码登录、紧凑桌面迷你播放器（~340×480）与拖拽、Android TV 10-Foot 模式、快捷键 |
| **[播放器布局与可视化编辑器](docs/zh-CN/player-layouts-and-editor.md)** | 23 个原子模块、10 套预设、`_Lyrics`/`_Queue` 子布局、展开播放器封面手势与进度条悬停/书签/A-B 括号、网格密度、撤销/重做与剪贴板分享 |
| **[音频可视化与播放引擎](docs/zh-CN/audio-visualizer-and-playback.md)** | 全平台音量无关 FFT（后台 60 Hz 省电上限）、Android 软件 10 段 `AudioProcessor`、真峰值限幅器/夜间 DRC、专辑感知淡入淡出、自适应音质、有声书书签、高可靠离线下载与发件箱 |
| **[同步听歌与 Discord RPC](docs/zh-CN/listen-along-and-discord-rpc.md)** | 共享/联邦/访客会话、协同起播、PLL 微同步、循环同步、快速「在此设备收听」、二维码与 Discord RPC |
| **[歌词、元数据与上传](docs/zh-CN/lyrics-metadata-and-uploads.md)** | 多格式歌词编辑器与 LRCLIB、Picard 风格标签器、焕新管理上传面板（Beets 队列与曲库）、统一搜索、Sonic Mix/Radio、协作与固化歌单、ListenBrainz 多目标 Scrobbling、CarPlay/Android Auto |
| **[主题与界面自定义](docs/zh-CN/themes-and-customization.md)** | 10 套主题（含 `Material You AMOLED`）、Celebi/Score/HCT 封面取色、自动浅色/深色、`matugen`、窗口透明与无边框窗口 |
| **[桌面 IPC 协议（v1）](docs/zh-CN/ipc.md)** | 跨平台 HTTP/JSON + SSE（+ Unix 套接字）IPC、`/search`、`/cover`、`/lyrics`、`/control`、发现文件与 [`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md) |
| **[故障排查与常见问题](docs/zh-CN/troubleshooting-and-faq.md)** | 流媒体/转码、清理缓存、Linux Wayland/Vulkan 依赖、本地文件夹、MusicBrainz `tport`、IPC 与诊断信息 |

---

## 从源码构建

需要 **Flutter 3.50+**（Dart SDK `^3.14.0`）。

```bash
git clone https://github.com/Pulsar-DT/kikite.git
cd kikite
flutter pub get

# Linux 原生 Wayland + Vulkan + Impeller 构建包（零 GTK、零 OpenGL）
KIKITE_VERSION=0.0.93 ./linux/wayland_vulkan/build.sh
```

<details>
  <summary><strong>其他平台构建目标、Drift 代码生成、Docker Web 与测试</strong></summary>

```bash
# 修改数据库结构后重新生成 Drift 绑定代码
dart run build_runner build --delete-conflicting-outputs

# 桌面端 / 移动端 / Web 端构建
flutter build macos --release --dart-define=KIKITE_VERSION=0.0.93
flutter build windows --release --dart-define=KIKITE_VERSION=0.0.93
flutter build apk --release --split-per-abi --dart-define=KIKITE_VERSION=0.0.93
flutter build ios --release --no-codesign --dart-define=KIKITE_VERSION=0.0.93
flutter build web --release --dart-define=KIKITE_VERSION=0.0.93

# 独立 Web Docker 容器
cp web/settings.example.js web/settings.js
docker build -f web/Dockerfile -t kikite-web .
docker run -p 8080:80 kikite-web

# 代码检查与测试
flutter analyze && flutter test
```

</details>

- 配套服务端：**[Onzoku](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md)** · 桌面集成：**[kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)** · 贡献指南：[`AGENTS.md`](AGENTS.md) · 隐私政策：[`PRIVACY.md`](PRIVACY.md) · 更新日志：[`CHANGELOG.md`](CHANGELOG.md) · 许可证：[`LICENSE`](LICENSE)
