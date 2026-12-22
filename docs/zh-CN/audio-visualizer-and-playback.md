[English](../audio-visualizer-and-playback.md) | **简体中文**

# 音频可视化与播放引擎

Kikite 融合了各平台原生音频引擎、极速起播优化、发烧级 10 段 EQ/DSP、高效多层缓存以及覆盖**全平台**的音量无关实时 FFT 音频可视化。

![Kikite 10 段均衡器、发烧级 DSP 与淡入淡出](../images/eq-dsp.png)

---

## 各平台播放引擎

- **桌面端（Linux、macOS、Windows）与 Web：** 基于 `media_kit`（桌面端使用 `libmpv`，Web 端使用 HTML5 Audio + Web Audio API DSP 节点图），具备极速直连流起播、串行化队列变更与流畅队列切换能力。
- **Android 与 iOS：** 基于 `just_audio` + `audio_service`（+ `audio_session`），提供完整后台播放、锁屏媒体控制与滑动窗口 MediaSession 同步（即使队列超过 10,000 首歌曲也能稳定运行）。

---

## 音量无关实时音频可视化（7 种风格）

Kikite 在**全部 6 个平台**（Android、iOS、macOS、Linux、Windows 与 Web）上均提供低延迟、**音量无关（Volume-Invariant）**的真实 FFT 频谱数据——无论你是深夜轻声聆听还是开大音量，可视化波形始终饱满灵敏：

- **桌面端（Linux、macOS、Windows）：** 通过 `libmpv` 在音量调节前提取 16 频段多段 FFT 数据（`MediaKitPlayerService`），与 EQ 和 DSP 滤镜链无缝集成。
- **Android：** 纯 Kotlin 实现的 `VisualizerDsp`（`VisualizerPlugin.kt`），采用汉宁窗（Hann-windowed）Parseval 频带积分 FFT 与**严格不受输出音量影响的 dB 包络**——抵消 AudioFlinger 音量后衰减，与 `AudioManager.STREAM_MUSIC` 音量渐变步调完全同步（调节音量键时不会骤降或产生虚假鼓点尖峰），并平滑桥接 AudioFlinger 短暂的采集丢帧。
- **iOS：** 原生 `MTAudioProcessingTap`（`VisualizerPlugin.swift`），使用音量前汉宁窗 Parseval 频带积分 FFT，并具备暂停与滑出后的干净恢复机制。
- **Web：** 音量无关的 Web Audio API `AudioContext` + `AnalyserNode`（与 Web EQ/DSP 节点联动，并具备 CORS 安全门控，确保未配置 CORS 的第三方 Subsonic 服务器绝不会静音）。

所有动画均经过 `dt` 时间归一化处理，在 **60 Hz、120 Hz、240 Hz 与 480 Hz** 刷新率屏幕上同样顺滑流畅。

![带面积频谱可视化的 Kikite Wave 布局](../images/layout-wave.png)

### 可视化风格与参数配置

可在**设置 → 播放与音频**中配置全局默认样式，也可在[可视化布局编辑器](./player-layouts-and-editor.md)中按布局或按单个磁贴单独覆盖：

- **7 种风格：** `bars`（柱状）、`area`（面积）、`led`（分段 LED）、`mirrored`（镜像）、`line`（折线）、`radial`（环形）、`waveform`（波形）
- **3 种配色模式：**
  - `accent` — 跟随当前主题或磁贴强调色
  - `spectrum` — 跨频段彩虹频率渐变
  - `heat` — 灵感源自 AudioMotion 的热力渐变（绿 → 琥珀 → 红）
- **频段数量：** 按对数间隔分档，范围 **`12` 至 `1024`**（`12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024`，默认 `24`）
- **精细调参：**
  - `sensitivity`（灵敏度）：`0.5×` – `2.0×`（默认 `1.0×`）
  - `smoothing`（平滑度）：`0.0` – `1.0`（默认 `0.5`）
  - `barGap`（柱间距）：`0.0` – `6.0 px`（默认 `3.0 px`）
  - `peakHold`（峰值保持）：重力峰值下落物理开关
  - `reflection`（倒影）：底部柔和镜像倒影开关

---

## 极速起播、队列切换与多层缓存

Kikite 针对流媒体服务器与本地文件夹全面优化了冷启动起播与切歌响应：

- **极速起播与队列切换：** 无需阻塞等待额外元数据即可立即拉起直连音频流，在首个音频采样播放前即**强制预置 ReplayGain**（避免起播瞬间音量突跳），并平滑处理大型队列切换与播完重播（EOF re-play）。
- **优先同步服务端队列：** 可选开关，在跨设备重连时优先恢复服务器保存的 `playQueue`。

在原生平台（Android、iOS、macOS、Windows、Linux）上，三层协同缓存机制让浏览与切歌几乎零延迟：

| 缓存层 | 默认容量预算 | 工作原理 |
|---|---|---|
| **`AudioStreamCache`** | **500 MiB** LRU | 存储于 `<app_cache>/kikite_audio_cache/`，以 `(serverId, trackId, format, maxBitRate)` 的 SHA-256 作为键值。通过原子写入与请求超时保障文件完整性，自动**预取队列中接下来的 2 首歌曲**，命中缓存时无缝切换为本地文件播放。 |
| **`CoverDiskCache`** | **500 MiB** LRU | 存储于 `<app_cache>/kikite_cover_cache/`，按 `128`、`256`、`384` 与 `640 px` 分桶存储并支持跨桶复用。自动剥离易变的 Subsonic 认证查询参数（`s`、`t`、`p`、`u`、`v`、`c`、`f`、`apiKey`），确保重启或盐值轮换后封面缓存依然有效。 |
| **L2 SQLite `ServerCache` 与 Scrobble 队列** | 内存 + Drift SQLite | 按服务器 ID 隔离的 TTL + LRU 缓存（内存中保留最多 2,500 条热点记录，底层由本地 SQLite UI 缓存支撑），针对不同数据类型配置专属过期时间（`Lyrics 24h`、`Details 60m`、`Metadata 30m`、`Playlists 15m`、`Stats 10m`、`Search 5m`）；另配备持久化的 SQLite **离线 Scrobble 队列（`PendingScrobbles`）**，网络恢复后自动重放失败或离线期间的播放记录。 |

你可以在**设置 → 离线与下载**中查看各层缓存占用并分别独立清理。

---

## 流媒体音质与移动网络自适应选择器

可在**设置 → 播放与音频**及**设置 → 离线与下载**中分别为 **Wi-Fi / 有线网络**、**移动数据**与**离线下载**设置独立音质目标：

- **内置预设（适用于所有 OpenSubsonic 服务器）：**
  - `Max (Original)` — 原始无损/源文件直出
  - `High · 320 MP3` — 320 kbps MP3
  - `Balanced · 192 OPUS` — 192 kbps Opus
  - `Data Saver · 192 MP3` — 192 kbps MP3
- **Onzoku 服务端转码配置：** 自动发现并列出你的 Onzoku 服务器上已启用的转码配置方案，与 `Max (Original)` 一同呈现。
- **下载格式选择器：** 独立决定离线下载是保存原始无损文件，还是保存更省空间的转码格式/码率。
- **播放器内自适应移动网络音质选择器：** 使用蜂窝移动网络在线播放时，Kikite 会在播放器界面直接提供快捷音质切换入口，无需离开「正在播放」即可调整码率。

---

## 10 段均衡器、发烧级 DSP 与双卡座淡入淡出

### 10 段参量均衡器（桌面端、Android 与 Web）
可通过**设置 → 播放与音频**、`Ctrl+K` 命令面板打开，或直接嵌入如 `Console` 之类的播放器布局中：
- **10 个 ISO 中心频点：** `32 Hz`、`64 Hz`、`125 Hz`、`250 Hz`、`500 Hz`、`1 kHz`、`2 kHz`、`4 kHz`、`8 kHz`、`16 kHz`
- **增益范围与前级增益（Pre-Amp）：** 单频段支持 `-12.0 dB` 至 `+12.0 dB`，搭配独立的**前级增益**滑块（`-12.0 dB` 至 `+12.0 dB`），在提升低音或高音时有效防止削波失真。
- **7 套内置预设 + 命名自定义预设：** `Flat`、`Bass Boost`、`Vocal`、`Electronic`、`Rock`、`Acoustic`、`Late Night`，并支持保存多个**自定义 EQ 预设**。
- **原生引擎深度集成：**
  - **桌面端（`libmpv`）：** 组合式 `lavfi` 参量均衡器 + 前级增益滤镜链（若后端不支持 `lavfi` 则平滑回退），并支持实时切换音频输出设备。
  - **Android：** 将 10 段增益平滑插值映射至 `AndroidEqualizer`，并通过 `AndroidLoudnessEnhancer` 叠加正向 Pre-Amp 与 ReplayGain 增益。
  - **Web：** 实时 Web Audio API 10 段 `BiquadFilterNode` 滤镜链 + 前级增益/ReplayGain `GainNode`。

### 发烧级 DSP 控制
在**设置 → 播放与音频**（`AudioDspConfig`）中可配置以下进阶音频信号处理：
- **音频独占模式（Audio Exclusive Mode）：** 在支持的桌面音频后端上独占访问音频输出设备。
- **跳过静音（Skip Silence）：** 自动裁切曲目之间或乐段之间的过长静音（`-45 dB` 阈值）。
- **单声道混音（Mono Downmix）：** 将左右声道干净合并为单声道（`0.5·L + 0.5·R`），适合单耳佩戴或单声道扬声器场景。
- **立体声平衡（L/R）：** 从 `-1.0`（全左声道）到 `+1.0`（全右声道）的精细声道平衡调节，可与单声道混音叠加使用。
- **独立音高偏移（Pitch Shift）：** 在不改变播放速度的前提下，以半音为单位在 **`-6.0` 至 `+6.0` 半音**（`2^(st/12)`）范围内独立移调。
- **A-B 循环：** 点击设定起点 `A`，再次点击设定终点 `B`，即可无缝循环任意乐段；第三次点击清除循环。

### 无缝播放与双卡座重叠淡入淡出
- **无缝播放（Gapless Playback）：** 经过加固处理的无缝衔接机制，确保专辑连续曲目之间零停顿过渡。
- **双卡座重叠淡入淡出（Dual-Deck Overlapping Crossfade）：** 可在**设置 → 播放与音频**中配置 `0–12 s` 等功率重叠淡入淡出。在桌面端（`media_kit`）上，备用淡入淡出卡座会提前预加载下一曲，让淡出曲目与淡入曲目真正重叠平滑衔接，而非生硬切歌。

### ReplayGain 响度标准化
- 模式：**`Off`（关闭）**、**`Track`（单曲）**、**`Album`（专辑）**与 **`Auto`（自动）**（顺序播放专辑时采用专辑增益，其余情况采用单曲增益）。
- 同时支持 OpenSubsonic/Onzoku 服务器与**本地文件夹模式**（直接读取文件内嵌的 ReplayGain 标签），支持配置**前级增益（dB）**，并在曲目开始前强制生效。

### 睡眠定时器与播放倍速
- **睡眠定时器：** 提供快捷预设（`15m`、`30m`、`60m` 或**当前曲目结束时**），在暂停前执行平滑的等功率淡出。
- **播放倍速：** 支持 **`0.5×` 至 `2.0×`** 调节，并与桌面端 `media_kit` 播放及系统媒体控制（MPRIS、macOS、Windows SMTC）保持同步。

---

## 统一播放队列（`SharedQueueList`）

无论你在展开播放器抽屉、桌面侧边栏还是模块化 `queue` 磁贴中查看队列，Kikite 均采用统一的 `SharedQueueList` 组件：

- **拖拽排序：** 按住拖动手柄即可流畅调整待播曲目顺序。
- **一键移除与滑动删除：** 随时快速移出单首曲目。
- **清空待播并支持撤销：** 清空「接下来播放」时会弹出带**撤销（Undo）**按钮的提示条，误操作也能一键还原。
- **服务端 `playQueue` 同步：** 与 OpenSubsonic 服务器同步队列状态（若服务端支持，优先使用支持重复曲目的 `indexBasedQueue`）。

---

## 离线下载、Android Auto 与 Chromecast

- **智能离线模式：** 支持断点续传的 `.part` 下载、可自选下载格式/码率、基于 LRU 淘汰的存储容量上限、仅限 Wi-Fi 下载开关、自动下载收藏曲目以及离线歌词缓存（**设置 → 离线与下载**）。
- **Android Auto 队列持久化与自动恢复：** 重启后仍保留本地播放队列，加固冷启动浏览与弱网离线回退表现，并在重新连接车机时自动恢复 `MediaSession` 播放状态。
- **Chromecast（Android 与 iOS）：** 原生支持 Google Cast，具备 Cast 兼容编码自动转码、针对本地已下载文件的离线 HTTP Range 中继、双向队列/播放接力以及常驻投屏状态栏。
