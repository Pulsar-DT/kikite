[English](../README.md) | **简体中文**

# Kikite 文档

欢迎查阅 **Kikite**（`v0.0.93`）官方文档。Kikite 是一款基于 Flutter 构建的统一跨平台音乐播放器，支持 **OpenSubsonic**、**[Onzoku](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md)** 以及独立**本地文件夹**。

![Kikite 桌面端主页与快速精选](../images/desktop-hero.png)

---

## 使用指南

| 指南 | 你将了解 |
|---|---|
| **[快速上手](./getting-started.md)** | 支持的平台、Linux 原生 **Wayland + Vulkan + Impeller** 运行器与打包格式（`.deb`、`.rpm`、`.pkg.tar.zst`、`.AppImage`、Flatpak、Nix、Denial OS）、独立**本地文件夹模式**、带氛围卡拉 OK 屏保与扫码配对的 **Android TV / 10-Foot 模式**、服务器配置、访客同步听歌、无边框窗口、下滑收起迷你播放器以及快捷键。 |
| **[播放器布局与可视化编辑器](./player-layouts-and-editor.md)** | 模块化播放器布局引擎 v2、全部 23 个原子模块、10 套内置预设、`_Lyrics` 与 `_Queue` 子布局、实时预设预览、1×–4× 归一化网格密度、草稿与撤销/重做、键盘快捷键、单磁贴配色与图标、拉出抽屉样式以及 JSON/Base64 剪贴板分享。 |
| **[音频可视化与播放引擎](./audio-visualizer-and-playback.md)** | 覆盖**全平台**（Android、iOS、macOS、Linux、Windows、Web）的 7 种风格音量无关实时 FFT 音频可视化、带前级增益与自定义预设的 10 段 EQ、发烧级 DSP（单声道混音、立体声平衡、跳过静音、音高偏移、独占模式、A-B 循环）、双卡座重叠淡入淡出、极速起播与队列切换、500 MiB 缓存、离线下载与播放记录（Scrobble）队列。 |
| **[同步听歌与 Discord RPC](./listen-along-and-discord-rpc.md)** | 共享会话、联邦同步听歌、临时访客模式（`guestToken`）、二维码分享、NTP/RTT 协同起播、**PLL 微同步**、**循环同步**、快速**「在此设备收听」**无缝接力、客户端 IPC Discord RPC（`设置 → Discord`）、服务端 Discord 状态展示（**Onzoku 管理器（`/onzoku`）→ Discord Presence**）以及 `kikite://session/<CODE>` 深度链接。 |
| **[歌词、元数据与上传](./lyrics-metadata-and-uploads.md)** | 支持拖拽与多格式的**同步歌词编辑器**（`.lrc`、`.elrc`、`.srt`、`.vtt`、`.ttml`、`.ass`、`.txt`）、**LRCLIB 发布**、本地文件夹旁挂 `.lrc` 编辑、**Picard 风格 MusicBrainz 标签器**（可视化候选匹配、逐曲差异对比、搜索/MBID 对话框、浏览器 `[Tagger]` `tport` 监听、纯 POST `/release/add` 与 `/recording/create` 投稿、一键 MetaBrainz OAuth2 PKCE）、**Onzoku 管理器（`/onzoku`）**、流派/年代/文件夹浏览、多选批量操作、声学桥接（Acoustic Bridge）、智能播放列表以及车载/系统媒体集成。 |
| **[主题与界面自定义](./themes-and-customization.md)** | 10 套主题（8 套精选多色调主题 + **Material You** 与 **Material You AMOLED**）、**Material Color Utilities（Celebi + Score + HCT）**封面取色、**自动浅色/深色**系统主题组合、`matugen`/GTK/XDG Portal 实时热重载、主窗口/设置/管理器无边框标题栏、桌面窗口透明与不透明度滑块、Wayland SNI 托盘、下滑收起迷你播放器、折叠屏适配与云端偏好同步。 |
| **[桌面 IPC 协议（v1）](./ipc.md)** | 跨平台本地 HTTP/JSON + SSE（Linux/macOS 另支持 Unix 套接字）桥接，包含发现文件、`/search`、`/cover`、`/lyrics` 与 `/control`，以及官方 **[kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)** 插件套件（Waybar、Polybar、Hyprland、KDE Plasma、Denial、SketchyBar、macOS MenuBar、Windows、OBS、`kikite-ctl`、Go SDK）。 |
| **[故障排查与常见问题](./troubleshooting-and-faq.md)** | 流媒体与转码音质、清理本地与服务端缓存、Linux 原生 Wayland + Vulkan 依赖与旧版凭证库迁移、本地文件夹模式、MusicBrainz `tport`/OAuth2、桌面 IPC、Discord RPC、隐私说明与诊断方法。 |

---

## 快捷链接

- **GitHub Wiki：** [github.com/Pulsar-DT/kikite/wiki](https://github.com/Pulsar-DT/kikite/wiki)
- **发布版本与下载：** [github.com/Pulsar-DT/kikite/releases](https://github.com/Pulsar-DT/kikite/releases)
- **桌面集成与 Go SDK：** [github.com/Pulsar-DT/kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)
- **配套服务端（Onzoku）：** [github.com/Pulsar-DT/onzoku](https://github.com/Pulsar-DT/onzoku/blob/main/README.zh-CN.md)
- **隐私政策：** [PRIVACY.md](../../PRIVACY.md)
- **更新日志：** [CHANGELOG.md](../../CHANGELOG.md)
