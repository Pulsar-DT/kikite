[English](../listen-along-and-discord-rpc.md) | **简体中文**

# 同步听歌会话（Listen-Along）与 Discord Rich Presence

Kikite 支持实时多设备播放接力、跨独立 Onzoku 服务器的**联邦同步听歌（Federated Listen-Along）**、零账号配置的**临时访客同步听歌模式（Temporary Guest Listen-Along）**、高精度 **PLL 微同步**，以及**本地桌面端**与**服务端**两种 **Discord Rich Presence** 模式。

![联邦同步听歌会话](../images/modular-sessions.png)

---

## 共享与联邦同步听歌会话

你可以从桌面端侧边栏、播放器操作栏或工作区中的 `sessions` 磁贴打开**会话（Sessions）**面板。Sessions 面板采用**高对比度不透明表面**，即使在任意专辑封面背景下，控制按钮、参与者列表与同步播放队列依然清晰易读。

### 会话加入机制（三级回退）

当你打开邀请链接（`kikite://session/<CODE>?server=<url>`）或手动输入会话码与主机 URL 时，Kikite 会自动选择最佳加入方式：

1. **已认证直接加入：** 如果你本地已保存与 `<url>` 匹配的 Onzoku 服务器，Kikite 会直接使用你的账号加入会话。
2. **联邦加入（Federated Join）：** 如果你登录的是另一台**已启用联邦功能**的 Onzoku 服务器，Kikite 会通过你所在服务器的联邦桥接加入会话——来自不同 Onzoku 服务器的参与者可以从各自的音乐库点歌入队，并共享联邦队列缩略图与歌词。
3. **临时访客同步听歌模式（Temporary Guest Listen-Along Mode）：** 如果你**尚未配置任何 Onzoku 服务器**（哪怕刚打开新手引导页！），或你的服务器未开启联邦功能，Kikite 会通过 `/rest/onzoku/sessions/guest/*` 以临时访客身份加入。

### 临时访客模式（`guestToken`）

- 使用严格保存在内存中的**会话级 `guestToken`**——不会向本地数据库写入任何服务器记录，也无需注册或登录账号。
- 直接从主会话的访客端点流式获取音频、封面图与同步歌词。
- 当联邦节点成员向你以访客身份加入的会话添加曲目时，支持**源服务器对等曲目路由**。
- 离开会话（或关闭 Kikite）后会立即销毁临时 `guestToken`。

---

## 高精度播放同步

同步听歌会话可让 Linux、macOS、Windows、Android、iOS、TV 与 Web 端的每一位参与者精准卡在同一拍上：

- **类 NTP 时钟偏移估算：** 持续测量你的设备与主服务器之间的时钟偏差与网络往返延迟（RTT）。
- **协同起播（`startAtMs`）：** 提前考虑网络 RTT 调度切歌与中途加入的起播时间，使所有设备平滑同步开播，避免二次跳转或卡顿。
- **PLL 微同步（锁相环，Phase-Locked Loop）：** 通过细微且人耳不可察觉的播放倍速微调持续吸收亚秒级时钟漂移，让听众保持相位锁定，避免生硬的曲中跳转或音频断续。
- **循环模式同步（Loop Sync）：** 在会话内所有参与者之间平滑同步 `Repeat-One`（单曲循环）与 `Repeat-All`（列表循环）的同曲重播。
- **显式 `seekRevision` 同步：** 手动拖动曲中进度会递增 `seekRevision`，确保每位听众准确跳转至新时间戳；并配合加固的 SSE 看门狗与心跳恢复机制，应对不稳定的移动网络或 Wi-Fi 环境。
- **快速“在此设备收听（Listen on this device / Listen Here）”：** 几乎零延迟地将当前播放输出切换到你的手机、桌面端或始终待命的 TV 设备，具备干净的离开/交接语义。

---

## 深层链接（`kikite://` 与 `onzoku://`）

Kikite 在 **Android、iOS、macOS、Windows 与 Linux** 上均注册了 `kikite://` 与 `onzoku://` 自定义 URL Scheme（Linux 端通过单实例 `$XDG_RUNTIME_DIR/kikite.instance.sock` 转发）：

- **加入会话：** `kikite://session/<CODE>` 或 `kikite://session/<CODE>?server=https://music.example.com`
- **配对 TV / 设备：** `kikite://pair/<CODE>?server=https://music.example.com`
- **二维码分享（会话与公开分享）：** 可在 **Sessions** 面板与**公开分享（Public Shares）**管理器中直接生成可扫描二维码，身旁好友一扫即可加入会话或打开分享链接。
- 点击 Discord 上的 **Join Listen-Along** 按钮，或在“加入会话”对话框中粘贴邀请链接，即可直接进入对应会话。

---

## Discord Rich Presence

Kikite 支持**两种互补的 Discord 状态展示模式**：

### 1. 桌面端 Rich Presence（本地 IPC —— **设置 → Discord**）
当本地运行 Discord 桌面客户端时，适用于 **Windows、macOS 与 Linux**（在 **Settings → Discord** 中配置）：
- **暂停时显示（Show when paused）：** 播放暂停期间仍保留正在收听的活动状态。
- **显示时间戳（Show timestamps）：** 在 Discord 中实时展示已播/剩余进度。
- **状态显示行（Status display line）：** 可选择让 Discord 显示**应用名称（App name）**、**歌曲标题（Song title）**或**艺术家名称（Artist name）**。
- **活动类型（Activity type）：** 支持 `Listening`、`Playing`、`Watching` 或 `Competing`。
- **封面来源（Cover art source）：**
  - `Server` —— 优先使用公网可访问的服务器封面；本地/局域网服务器会自动回退至 MusicBrainz + Cover Art Archive（CAA）。
  - `MusicBrainz` —— 优先使用 MusicBrainz + CAA，不可用时回退至服务器公网封面。
  - `None` —— 显示默认的 Kikite 图标。
- **同步听歌派对与加入按钮：** 当你创建或参与可分享的同步听歌会话时，Kikite 会同步发布派对人数、同步听歌缩略图以及 **Join** 按钮，好友点击后将通过 `kikite://session/<CODE>?server=<url>` 直接加入。
- **自定义 Client ID：** 如有需要，可覆盖默认的 Discord Application Client ID。

### 2. 服务端 Discord 网关状态（**Onzoku Manager（`/onzoku`）→ Discord Presence**）
连接至 **Onzoku** 服务器时，可在 **Onzoku Manager（`/onzoku`）→ Discord Presence** 中配置**服务端 Discord Presence**（支持 Token 或二维码登录）。由于由 Onzoku 直接代你向 Discord 上报状态，即使你在 **Android、iOS、Android TV、Web、CarPlay 或 Android Auto** 上听歌，你的收听状态（含曲目封面、时间戳与同步听歌邀请）同样会自动实时更新。
