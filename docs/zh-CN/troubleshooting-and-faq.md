[English](../troubleshooting-and-faq.md) | **简体中文**

# 故障排查与常见问题（FAQ）

本指南解答关于流媒体音质、缓存管理、Linux 原生 Wayland + Vulkan、本地文件夹模式、MusicBrainz `tport`/OAuth2、桌面端 IPC、隐私与同步听歌会话的常见问题。

---

## 流媒体与音频质量

### 应该选择 `Max (Original)` 还是转码配置？
- 在 Wi-Fi、有线网络或高速不限量移动网络下，推荐使用 **`Max (Original)`**，可原汁原味按比特流式传输服务器上的无损（FLAC/ALAC/WAV）或源文件，同时不消耗服务器转码 CPU。
- 在计费流量或较慢的蜂窝移动网络下，推荐使用**转码配置**（如 `Balanced · 192 OPUS`、`High · 320 MP3` 或自定义的 **Onzoku 服务端转码配置**）。
- 你可以在 **Settings → Playback & Audio** 与 **Settings → Offline & Downloads** 中分别设置**流媒体音质（Streaming Quality）**、**移动数据音质（Mobile Data Quality）**与**离线下载格式（Offline Download Format）**；使用蜂窝数据时，还可直接在播放器界面中的自适应选择器里快速切换移动网络音质。

### 为什么在转码流中无法拖动曲中进度？
服务端转码流的曲中进度跳转需要 OpenSubsonic **`transcodeOffset`** 扩展支持。请确认 **Settings → Advanced → Transcode time offset (`transcodeOffset`)** 已开启，且你的服务器支持该扩展（Onzoku 原生开箱支持）。

---

## 清理缓存与存储空间管理

Kikite 会在原生平台（Android、iOS、macOS、Windows、Linux）上维护本地缓存。如果你遇到旧封面未刷新、服务器大规模重打标签后元数据陈旧，或需要释放磁盘空间，请前往 **Settings → Offline & Downloads**：

- **Clear Audio Stream Cache（清理音频流缓存）：** 清空 500 MiB 的 `kikite_audio_cache` 目录（存放经完整性校验、预取的下两首曲目音频）。**不会**删除你手动下载的离线音乐。
- **Clear Cover Art Cache（清理封面缓存）：** 清空 500 MiB 的 `kikite_cover_cache` 目录，使专辑与艺术家封面重新从服务器拉取。
- **Clear Metadata / UI Cache（清理元数据 / 界面缓存）：** 清除本地 Drift SQLite L2 界面缓存与内存中的 `ServerCache`，强制重新从服务器加载曲库列表、专辑详情与歌单。
- **清理服务端转码缓存（Onzoku 管理员）：** 前往 **Settings → Server & Account → Server admin → Transcoding** 查看转码缓存文件数量与磁盘占用，并点击 **Clear Cache**（`/rest/onzoku/transcodeClear`）。
- **清理已缓存歌词：** 可在 **Onzoku Manager（`/onzoku`）→ Lyrics & Sync** 中执行，或通过 **Clear Metadata / UI Cache** 一并清理。

> **离线听歌记录与离线变更发件箱（Outbox）：** 如果你在离线或服务器短暂中断期间收听音乐、收藏曲目、评分或编辑歌单，Kikite 会将播放记录暂存在 SQLite（`PendingScrobbles`）中，并将收藏/歌单等变更写入**持久化合并式离线发件箱（Outbox）**自动去重，网络恢复后自动重放并触发 **SWR 自动重新校验**刷新界面。

### 离线下载失败、中断或文件损坏怎么办？
- Kikite 的下载队列内置**指数退避自动重试**；若网络长时间中断导致部分任务失败，可在下载管理界面一键点击 **重试全部失败项（Retry All Failed）**，并在 **Settings → Offline & Downloads** 中按需调整**并发下载数**。
- 如怀疑本地离线文件缺失或损坏，请运行 **校验与修复（Verify & Repair）**，Kikite 会检查全部已下载文件的完整性并自动重新下载异常项。
- 若启用了**「保持离线同步（Keep Synced Offline）」**，从歌单移除的曲目会在双向同步时自动清理以释放空间。

### 顶部出现认证过期横幅，或局域网内找不到服务器？
- **认证过期横幅：** 若服务器 API Key、Bearer 令牌或密码失效，直接点击顶部**可操作的认证过期横幅**即可快速重新认证，无需删除现有服务器或缓存。
- **局域网 mDNS 自动发现与扫码登录：** 请确保设备与服务器处于同一局域网且路由器未隔离 mDNS/组播流量；若跨网段访问，可直接在添加服务器页面使用**扫码登录导入（QR Login Import）**快速完成配置。
- **多目标 Scrobbling 说明：** Kikite 与 Onzoku 支持向多个兼容 **ListenBrainz** 协议的目标（如 ListenBrainz、Maloja 等）同步播放记录，不支持 Last.fm。

---

## Linux Wayland + Vulkan、窗口管理与桌面音频

### Linux 运行时依赖（`.tar.gz` 压缩包 / 从源码构建）
Linux 端 Kikite 采用**原生 Wayland + Vulkan + Impeller** 运行器，实现**零 GTK、零 GLib、零 OpenGL、零 X11**。

- **预构建安装包（`.deb`、`.rpm`、`.pkg.tar.zst`、`.AppImage`、Flatpak、Nix、Denial OS）：** 自动处理全部依赖。
- **`.tar.gz` 或从源码构建：** 请确保系统已安装 **Wayland 合成器**、**Vulkan 加载器与 GPU Vulkan 驱动**（`vulkan-icd-loader` + Mesa/NVIDIA Vulkan 驱动）、**`libmpv`**、**`wayland`**、**`libxkbcommon`**、**`libdrm`**、**`fontconfig`** 与 **`sqlite3`**。不再需要 GTK 3 与 X11。

### 从 `v0.0.85` 之前的旧版 Linux 构建升级（已保存凭据）
自原生 Wayland + Vulkan 运行器版本（`v0.0.86+`）起，Kikite 将加密凭据存储在 XDG vault 路径下，并在启动时自动迁移旧版 Linux 构建的凭据库。如果偶尔需要重新认证，只需在 **Settings → Server & Account** 中重新输入服务器凭据或 API 密钥即可。

### 自定义标题栏显示异常或不适配平铺式窗口管理器
- 关闭 **Settings → Appearance → Custom window titlebar (frameless)**，切换为合成器的服务端装饰（`xdg-decoration-unstable-v1`），在 Hyprland、Sway 等平铺式合成器下尤为整洁。如有提示，请重启 Kikite。

### 桌面端音频输出设备、均衡器滤镜、托盘与防休眠
- 打开 **Sessions & Outputs** 面板（或 **Settings → Playback & Audio**），无需重启 Kikite 即可实时切换音频输出设备。
- 在 Windows 上，如果某个音频设备无法初始化 `libmpv` 的 `lavfi` 均衡器滤镜，Kikite 会自动回退并旁路该滤镜，确保播放流畅不卡死。
- 开启 **Settings → Appearance → Minimize to system tray** 可在关闭主窗口时最小化至系统托盘继续后台播放（Linux 端采用原生 Wayland SNI）。
- 若长时间听歌时电脑会自动休眠，请开启 **Settings → Desktop → Prevent sleep while playing**。

---

## 本地文件夹模式（Local Folder(s) Mode）

### 新添加的曲目没有显示出来
打开 **Settings → Local Music** 并点击 **Scan Folders** 执行增量扫描。系统仅会重新解析新增、修改或删除的文件。

### Android 文件夹权限问题
在 Android 上，Kikite 通过系统存储访问框架（SAF）以持久化权限访问你选择的文件夹。如果你在外部移动或重命名了该文件夹，请在 **Settings → Local Music** 中移除失效条目，然后重新添加更新后的文件夹。

### 本地文件夹模式下的伴随歌词文件
将 `.lrc`、`.elrc`、`.lyricsfile.yaml`、`.srt`、`.vtt`、`.ttml` 或 `.txt` 文件与音频文件放在同一目录，并保持相同的基础文件名（例如 `01 - Track.flac` → `01 - Track.lrc`）。在 Kikite 的[同步歌词编辑器](./lyrics-metadata-and-uploads.md#内置同步歌词编辑器)中编辑歌词时，系统会自动写入或更新同目录的 `.lrc`（若为逐字同步还会同步写入 `.lyricsfile.yaml`）。

---

## MusicBrainz `[Tagger]`（`tport`）、OAuth2 与桌面端 IPC

### 浏览器中 `musicbrainz.org` 的 `[Tagger]` 按钮无法将发行版发送到 Kikite
- 请确认已在 **Onzoku Manager（`/onzoku`）→ Tagging & Beets** 中开启 **Browser `[Tagger]` listener**（默认监听 `127.0.0.1` 的 `8000` 端口）。
- 如果 MusicBrainz Picard 或其他程序已经占用了 `8000` 端口，请在 Kikite 中更换其他端口，并从 Kikite 内点击 **Search** 或 **Seed Release**，以便自动附带 `?tport=<port>` 参数。
- 使用一键 **MetaBrainz OAuth2** 登录时，请确保本地浏览器能够访问 `http://127.0.0.1` 以完成 `/auth` PKCE 本地回环回调。

### 桌面端 IPC 集成无法连接
- Kikite 默认监听 `127.0.0.1:47823`（若 `47823` 被占用则自动回退至临时端口），并将当前实际端口与 Unix 套接字路径写入 `ipc.json`（详见[桌面端 IPC 协议](./ipc.md)）。
- 在脚本或小组件中请始终读取 `ipc.json`，切勿硬编码端口 `47823`。
- 浏览器网页发出的带 `Origin` 请求头的访问会因 CSRF 防护被主动拒绝（`403 Forbidden`）；请改用原生工具、`curl` 或 **[`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)**。

### Discord Rich Presence 未显示
- **桌面端 IPC：** 请确保已启动 Discord 桌面客户端（而不仅仅是在浏览器中打开 Discord 网页版），并且已在 **Settings → Discord → Discord Rich Presence** 中开启开关。
- **移动端 / TV / Web / CarPlay / Android Auto：** 本地 IPC 仅支持桌面端。如果你使用 **Onzoku** 服务器，请在 **Onzoku Manager（`/onzoku`）→ Discord Presence** 中开启**服务端 Discord Presence**，即可让 Onzoku 在任意设备听歌时为你广播状态。
- **局域网服务器封面不显示：** Discord 服务器无法访问私有局域网 IP（如 `192.168.x.x`、`localhost`）上的图片。请将**封面来源（Cover art source）**设为 `Server`（遇到局域网服务器会自动回退到 MusicBrainz + Cover Art Archive）或 `MusicBrainz`。

---

## 隐私与临时访客会话清理

### Kikite 会收集遥测数据或分析信息吗？
不会。Kikite **零遥测、零数据分析、零广告/追踪 SDK**。它仅连接你明确配置的音乐服务器、你通过同步听歌邀请主动加入的主机服务器、你手动触发的外部服务（如 MusicBrainz、LRCLIB 发布或 Cover Art Archive），以及你发起投屏时的局域网 Cast 接收设备。完整说明请参阅 [`PRIVACY.md`](../../PRIVACY.md)。

### 离开临时访客同步听歌会话后会发生什么？
- 临时访客模式仅使用严格保存在内存中的**会话级 `guestToken`** 进行认证。
- 不会向本地数据库写入任何服务器条目或凭据。
- 离开会话（或关闭 Kikite）后会立即通知主服务器（`/rest/onzoku/sessions/guest/leave`）并销毁 `guestToken`。

---

## 诊断与反馈 Bug

如果你遇到 Bug，请按以下步骤反馈：
1. 打开 **Settings → Advanced → App logs** 查看、筛选并导出客户端日志。
2. 若为同步歌词时间轴异常，请在播放受影响曲目时运行 **Settings → Advanced → Check lyrics conformance**。
3. 前往 [GitHub Issues](https://github.com/Pulsar-DT/kikite/issues) 提交 Issue，并附上你的系统平台、Kikite 版本、服务器类型与版本（或注明为本地文件夹模式）以及相关日志片段。
