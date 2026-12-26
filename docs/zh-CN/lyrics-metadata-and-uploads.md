[English](../lyrics-metadata-and-uploads.md) | **简体中文**

# 歌词、元数据、标签整理与上传

Kikite 将卡拉 OK 级同步歌词、多格式歌词编辑器与 Picard 风格的 MusicBrainz 标签器、流式文件夹/压缩包上传，以及完整的车载与桌面媒体集成融为一体。

![同步歌词编辑器](../images/lyrics-editor.png)

---

## 同步歌词与内置歌词编辑器

### 纯文本、逐行同步与逐字同步歌词
- 支持 **纯文本（Plain）**、**LRC（逐行同步）** 以及 **TTML / `.lyricsfile.yaml` / OpenSubsonic `songLyrics v2`（逐字同步 / 卡拉 OK）** 歌词，具备单调微秒级时间轴与演唱者/角色标注支持。
- **下一曲歌词预加载：** 自动为播放队列中即将播放的曲目预加载歌词，切歌瞬间即刻显示。
- **同步类型徽章与行内重新获取：** 清晰标示当前歌词为纯文本、逐行同步还是逐字同步，并提供行内二次确认的 **Re-fetch** 按钮，从已配置的歌词源重新拉取最新歌词。
- **本地文件夹模式（Local Folder(s) Mode）伴随文件：** 自动读取音频内嵌标签及同目录伴随文件（`.lyricsfile.yaml`、`.lrc`、`.elrc`、`.srt`、`.vtt`、`.ttml`、`.txt`）。
- **每用户歌词源优先级排序（Onzoku）：** 在 **Onzoku Manager（`/onzoku`）→ Lyrics & Sync** 中启用/禁用歌词源并调整优先级。
- **歌词合规性诊断：** 在 **Settings → Advanced → Check lyrics conformance** 中校验当前播放曲目的结构化歌词与时间轴偏移是否符合规范。

### 内置同步歌词编辑器
在 **Onzoku 服务器** 或 **本地文件夹模式（Local Folder(s) Mode）** 下，均可从歌词界面直接打开**歌词编辑器（Lyrics Editor）**：

- **编写与重调时间轴：** 编辑**纯文本**、**逐行同步**与**逐字同步**歌词，跟随播放实时打点同步，并支持调整**单曲静态时间偏移**。
- **拖放多格式导入：** 直接将文件拖入编辑器（或通过文件选择器打开）即可导入以下格式：
  - **`.lrc`**（标准 LRC）
  - **`.elrc`**（增强型 LRC，支持行内 `<mm:ss.xx>` 逐字时间戳）
  - **`.srt`**（SubRip 字幕）
  - **`.vtt`**（WebVTT 字幕）
  - **`.ttml` / `.xml`**（Timed Text Markup Language）
  - **`.ass` / `.ssa`**（SubStation Alpha 字幕）
  - **`.lyricsfile.yaml` / `.yml`**（Onzoku 逐字同步 YAML）
  - **`.txt`**（纯文本）
  自动识别并处理 UTF-8 / UTF-16 LE / UTF-16 BE BOM 及 Latin-1 回退编码，同时完整保留逐行与逐字时间戳。
- **多格式导出与复制：** 支持导出或复制为**纯文本**、**带标签头的 `.lrc`**（含 `[ti:]`、`[ar:]`、`[al:]`、`[length:]` 头信息），以及**逐字同步的 `.lyricsfile.yaml`**。
- **一键发布至 LRCLIB：** 直接将纯文本、逐行同步或逐字同步歌词发布至 **`lrclib.net`**（`POST /api/publish`）——Kikite 会自动请求挑战值，并在后台 Isolate 中计算工作量证明（PoW）nonce 后提交，全程不阻塞界面。
- **会话安全编辑：** 在听歌（包括同步听歌会话）期间编辑歌词时，编辑器状态相互隔离，曲目或会话状态刷新绝不会清空未保存的编辑内容。
- **保存位置：** 连接 **Onzoku** 服务器时直接保存至服务器；在**本地文件夹模式**下，则会原子性地在音频文件旁写入 `<track>.lrc`（若含逐字同步信息则同时写入 `<track>.lyricsfile.yaml`）伴随文件。

### 按布局定制歌词模块
在[可视化布局编辑器](./player-layouts-and-editor.md)中，`lyrics` 模块支持以下配置：
- **展示样式：** `scrolling`（完整同步滚动列表）、`spotlight`（聚焦当前行）或 `caption`（紧凑字幕浮层）。
- **排版格式：** 左/中/右对齐、字号缩放（`0.7×`–`1.5×`）、卡拉 OK 逐字同步开关，以及上下边缘渐隐效果。
- **点击行为：** 点击歌词行可执行 `seek` 跳转至该句时间戳，或设为 `open_lyrics` 以进入专用的 `_Lyrics` 子布局。

---

## Picard 风格标签整理与 MusicBrainz 集成

![流式文件夹上传与 Picard 风格 MusicBrainz 标签器](../images/tagger-uploads.png)

在 **Onzoku Manager（`/onzoku`）→ Tagging & Beets** 中，Kikite 提供了完整的 **MusicBrainz Picard 风格标签整理工作流**：

- **可视化候选匹配器与逐轨对比（Diff）：** 并排查看 Beets / MusicBrainz 发行版候选结果，在写入磁盘前清晰核对逐字段差异（标题、艺术家、专辑、音轨/碟片编号、年份、MBID 等）。
- **搜索与 MBID 查询对话框：** 直接在标签器队列中搜索 MusicBrainz，或粘贴指定 Release / Recording MBID，精准匹配冷门版本、合辑或单曲。
- **浏览器 `[Tagger]` `tport` 本地回环监听器：** 运行兼容 Picard 的本地 HTTP 监听服务（默认为 `127.0.0.1:8000`，端口可自定义），处理 `/openalbum`、`/openrelease`、`/opennat` 与 `/openrecording`。浏览 `musicbrainz.org` 时，点击绿色的 **`[Tagger]`** 按钮即可将该发行版或录音直接推送至 Kikite 当前选中的标签项。
- **全 POST 方式提交 MusicBrainz Release / Recording 种子数据：** 若专辑或曲目尚未收录于 MusicBrainz，可一键预填提交：
  - **添加发行版（`/release/add`）：** 通过与 Picard 一致的自动提交 `POST` 表单，预填发行标题、艺术家署名、碟片/曲目列表、时长与发行日期。
  - **添加独立录音（`/recording/create`）：** 通过 `POST` 预填单曲标题、艺术家署名与 `M:SS` 时长。
  - 当本地监听器处于激活状态时，会自动在表单 action 查询参数中追加 `?tport=<port>`，提交完成后即可立刻点击 `[Tagger]` 回传。
- **一键 MetaBrainz OAuth2 账号登录（PKCE）：** 直接在 **Tagging & Beets** 中使用 RFC 7636 PKCE（`S256`）登录你的 MusicBrainz / MetaBrainz 账号，并自动捕获本地回环 `/auth` 回调（请求 Picard 标准的 `profile`、`musicbrainz:tag`、`musicbrainz:rating`、`musicbrainz:collection`、`musicbrainz:submit_isrc` 与 `musicbrainz:submit_barcode` 权限范围，安全保存 refresh token，并可选配置自定义 OAuth Client ID/Secret）。

---

## Onzoku Manager（`/onzoku`）、管理上传与服务器管理

连接至 **Onzoku** 服务器时，Kikite 使用标准的 **`Authorization: Bearer`** 认证头并建立 **SSE 实时事件流**以即时接收曲库、歌单与服务端任务状态推送。打开 **Onzoku Manager（`/onzoku`）**（桌面端采用完整的无边框标题栏外观），即可在一个工作区中使用所有 Onzoku 专属功能：

- **全面焕新的「管理上传（Manage Uploads）」面板：** 整合**上传与入库**、专用的 **Beets 标签队列（Beets Tagging Queue）** 与 **音乐曲库（Music Libraries）** 管理视图。支持直接从磁盘流式上传**单个文件**、**整个文件夹**（保留相对路径以及 `cover.jpg`、`.lrc` 等伴随文件）或 **`.zip` / `.tar.*` 压缩包**，在统一面板中实时监控上传进度、随时取消、审核待处理的 Beets 标签队列并管理服务端各音乐曲库目录。
- **标签与 Beets（Tagging & Beets）：** 可视化 Picard 风格 MusicBrainz 标签器、按曲库执行并实时显示进度的 MusicBrainz 元数据补全、Beets 重新打标签、`tport` 浏览器监听器、发行版/录音种子提交与 MetaBrainz OAuth2 登录。
- **声学分析（Sonic Analysis）：** 查看曲库声学覆盖情况（96 维嵌入向量、情绪、BPM、能量度、明亮度），并启动或监控 Sonic 分析任务。
- **歌词与同步（Lyrics & Sync）：** 配置歌词源优先级、查看查询追踪日志，并启动同步歌词编辑器。
- **第三方集成与多目标 Scrobbling（Integrations）：** 支持**兼容 ListenBrainz 协议的多目标 Scrobbling**（可同时配置 ListenBrainz、Maloja 等多个兼容 ListenBrainz API 的端点，同步听歌记录与喜欢反馈；**不含 Last.fm**），以及 **MusicBrainz** 元数据补全。
- **Discord Presence：** 配置**服务端 Discord 网关状态**（支持 Token 或二维码登录）。
- **API 密钥（API Keys）：** 生成与吊销个人 Onzoku API 密钥。

### 应用内曲目、专辑与艺术家标签编辑器
在 Onzoku 上右键（或打开上下文菜单）点击任意曲目、专辑或艺术家，即可直接在 Kikite 内编辑内嵌元数据标签，无需启动外部标签工具。

### 服务器管理（`Settings → Server & Account → Server admin`）
服务器管理员（`PermAdmin`）还可访问专属的 **Server admin** 管理界面，涵盖用户管理、邀请/密码重置链接、运行时设置、日志、曲库管理，以及 **Server admin → Transcoding**（实时查看转码缓存文件数、磁盘占用并执行 **Clear Cache**）。

---

## 曲库浏览、声学桥梁、智能歌单与统计

- **全目录曲库标签页（`Genres`、`Decades`、`Folders`）：** 跨专辑、艺术家、歌曲、**流派（Genres）**、**年代（Decades）**与**文件夹（Folders）**浏览完整曲库并支持排序与筛选（通过 `getMusicFolders` / `getIndexes` / `getMusicDirectory` 实现——同时支持 OpenSubsonic/Onzoku 服务器与**本地文件夹模式**）。
- **多选批量曲目操作：** 在曲目列表中进入多选模式（桌面端支持 `Shift+Click` 连续范围选择），可对选中曲目批量执行**播放**、**加入队列**、**添加到歌单**、**下载**或**收藏（Star）**。
- **完整艺术家作品集：** 在艺术家详情页浏览完整作品集，支持查看 **Top Songs**，并一键**播放**或**随机播放**该艺术家的全部作品。
- **声学发现（Sonic Mix、Acoustic Radio 与声学桥梁）：** 支持一键启动基于声学特征的 **Sonic Mix（声学混音）** 与 **Acoustic Radio（声学电台）**，或使用 **Build Acoustic Bridge…**（可从曲目菜单、播放器操作栏或 `Ctrl+K` 命令面板呼出）在任意两首曲目之间生成平滑过渡的声学队列并保存为歌单。
- **增强型智能歌单、固化歌单与协作歌单：**
  - **动态智能歌单与一键固化（Freeze Smart Playlist）：** 创建和编辑基于动态规则的智能歌单，支持丰富的元数据/音频属性规则、嵌套 AND/OR 规则组以及实时预览（`totalCount` + 示例曲目）；支持随时将智能歌单的当前匹配结果**固化（Freeze）**为静态普通歌单保存。
  - **协作歌单角色权限与冲突安全增量补丁：** 支持为歌单协作者分配细粒度**角色权限**（Collaborative Playlist Roles），并在多人或多端同时增删/重排曲目时通过**冲突安全歌单增量补丁（Conflict-Safe Playlist Patching）**避免并发修改互相覆盖。
  - **M3U8 导入/导出与拖拽添加：** 支持 `.m3u` / `.m3u8` 歌单导入与导出（服务器模式与本地文件夹模式均可用），桌面端还支持直接将曲目/专辑拖拽至左侧边栏歌单。
- **跨歌单与流派的统一搜索、离线回退与听歌统计：** 统一搜索框现已全面覆盖歌曲、专辑、艺术家、**歌单（Playlists）**与**流派（Genres）**，并在断网或离线时**无缝回退**至本地缓存与已下载内容；使用 `Ctrl+K` / `Cmd+K` 快速导航、打开声学桥梁或均衡器；在桌面端搜索结果上右键呼出快捷操作菜单，或直接点击行内入队/电台按钮；在 **Stats** 中查看听歌时长、最常听艺术家/专辑/曲目、每日趋势以及 **Top Genres**。

---

## 车载系统、小组件、语音与桌面媒体集成

![Kikite 移动端主页、专辑详情与播放队列](../images/mobile-shell.png)

- **Android Auto 与 Apple CarPlay：** 专为驾驶场景设计的一目了然浏览界面，支持实时 **接下来播放（Up Next）**、**流派（Genres）**、**电台（Radio）**、**播客（Podcasts）**、**Quick Picks**、**Playlists**、**Offline Downloads** 与 **Library**，且 Android Auto 支持本地队列持久化与自动续播。
- **Android 正在播放桌面小组件：** 原生主屏幕小组件（`KikiteMediaWidgetProvider`），展示专辑封面、曲目信息及播放/暂停/上一曲/下一曲控制。
- **Siri 语音播放（iOS）：** 原生集成 `INPlayMediaIntent`，可直接通过 Siri 语音播放曲库中的歌曲、专辑、艺术家或歌单。
- **桌面端 IPC v1 与 `kikite-integrations`：** 统一的跨平台 HTTP/JSON + SSE（以及 Unix 套接字）IPC 服务，为 **Waybar、Polybar、Hyprland、KDE Plasma、Denial、SketchyBar、macOS MenuBar、Windows、OBS、`kikite-ctl` 与 Go SDK** 等官方集成提供支持——详见[桌面端 IPC 协议](./ipc.md)。
- **MPRIS（Linux）：** 原生 D-Bus MPRIS2 集成，支持桌面媒体快捷键、播放倍速、状态栏小组件与锁屏控制。
- **SMTC（Windows）：** 原生支持 Windows 系统媒体传输控制（SMTC），呈现专辑封面、时长/当前进度条、进度拖动及硬件媒体键。
- **Web Media Session API：** 在浏览器中运行 Kikite Web 时，支持锁屏与浏览器原生媒体控制。
