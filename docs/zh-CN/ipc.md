[English](../ipc.md) | **简体中文**

# Kikite 桌面端 IPC 协议（`v1`）

Kikite 在 **Linux、macOS 与 Windows** 上提供了一个轻量级、跨平台的本地 IPC 桥接服务，使外部桌面集成——包括状态栏、合成器小组件、启动器、OBS 直播浮层与 CLI 工具——能够通过**一套统一的 HTTP/JSON + SSE 协议**查看播放状态、订阅实时更新、搜索曲库、获取封面图与同步歌词，并控制播放。

---

## 官方集成与 Go SDK（`kikite-integrations`）

如果你想直接使用现成的小组件、插件、命令行工具或 SDK，请访问官方配套仓库：

👉 **[`github.com/Pulsar-DT/kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations/blob/main/README.zh-CN.md)**

包含基于 IPC v1 构建的官方集成与工具链：
- **Linux：** Waybar、Polybar、Hyprland、KDE Plasma、Denial
- **macOS：** SketchyBar、macOS MenuBar
- **Windows：** Windows 桌面集成
- **直播与自动化：** OBS Studio 浮层、**`kikite-ctl`** CLI 以及 **Go SDK**

---

## 服务发现与传输方式

所有桌面平台均遵循完全一致的 HTTP/1.1 + JSON + Server-Sent Events（SSE）契约（在 OpenSubsonic、Onzoku 与本地文件夹模式下行为完全一致）。

### 1. 本地回环 HTTP（Linux、macOS、Windows）
- 仅绑定至 IPv4 本地回环地址（`127.0.0.1`），默认端口为 **`47823`**（`http://127.0.0.1:47823`）。
- 若端口 `47823` 已被占用，Kikite 会自动回退至临时回环端口，并将实际绑定的端口写入服务发现文件。

### 2. Unix 域套接字（Linux 与 macOS，可选别名）
- 通过权限为 `0600` 的单用户 Unix 套接字提供**完全相同的 HTTP/JSON + SSE 协议**：
  - **Linux：** `$XDG_RUNTIME_DIR/kikite/ipc.sock`（回退路径：`~/.cache/kikite/ipc.sock`）
  - **macOS：** `~/Library/Application Support/kikite/ipc.sock`
- 示例：
  ```bash
  curl --unix-socket "$XDG_RUNTIME_DIR/kikite/ipc.sock" http://localhost/state
  ```

### 3. 服务发现文件（`ipc.json`）
启动时，Kikite 会原子性地写入 JSON 服务发现文件（正常退出时自动清理）：

| 操作系统 | 默认路径 |
| --- | --- |
| Linux | `$XDG_RUNTIME_DIR/kikite/ipc.json`（回退路径：`~/.cache/kikite/ipc.json`） |
| macOS | `~/Library/Application Support/kikite/ipc.json` |
| Windows | `%LOCALAPPDATA%\kikite\ipc.json` |

```json
{
  "protocolVersion": 1,
  "appVersion": "0.0.93",
  "pid": 12345,
  "host": "127.0.0.1",
  "port": 47823,
  "url": "http://127.0.0.1:47823",
  "socketPath": "/run/user/1000/kikite/ipc.sock"
}
```

> 在 Windows 上或当 Unix 套接字无法绑定时，响应中将省略 `socketPath` 字段。

---

## 安全模型

由于服务监听在同样可能运行 Web 浏览器的桌面端本地回环地址上，Kikite 实施了三项轻量级安全防护，且绝不干扰原生集成使用：

1. **禁止跨源浏览器访问：** 任何携带 `Origin` 请求头的请求都会被拒绝并返回 `403 Forbidden`。
2. **防 DNS 重绑定保护：** 在 TCP 回环连接上，若存在 `Host` 请求头，其主机名必须解析为 `127.0.0.1`、`localhost` 或 `::1`；其他主机名一律返回 `403 Forbidden`。
3. **严格 JSON POST 校验：** `POST /control` 要求携带 `Content-Type: application/json`，请求体上限为 **16 KiB**（超出返回 `413`），格式错误的 JSON 返回 `400 Bad Request`。

---

## 接口端点

### `GET /health`（别名 `GET /`）
快速存活检测与协议版本查询。

```json
{
  "ok": true,
  "protocolVersion": 1,
  "appVersion": "0.0.93"
}
```

---

### `GET /state`
返回当前播放状态快照（`Cache-Control: no-store`）。

```json
{
  "protocolVersion": 1,
  "playing": true,
  "positionMs": 42150,
  "positionUpdatedAtMs": 1766270400000,
  "durationMs": 214000,
  "volume": 0.85,
  "speed": 1.0,
  "shuffled": false,
  "repeatMode": "off",
  "starred": true,
  "track": {
    "id": "tr-101",
    "title": "Night Drive",
    "artist": "Synthwave",
    "artists": ["Synthwave"],
    "album": "Neon",
    "albumId": "al-42",
    "durationMs": 214000,
    "coverArt": "al-42",
    "coverPath": "/home/user/.cache/kikite/covers/...",
    "hasCover": true,
    "starred": true
  },
  "session": {
    "id": "sess-1",
    "listeners": 2,
    "federated": false
  }
}
```

- 未加载任何曲目时省略 `track` 字段。
- 当本地已存在已下载或缓存的封面文件时，会包含 `track.coverPath`；如需在任意平台上通过 HTTP 可靠获取封面字节流，请使用 `GET /cover`。
- 当 Kikite 处于活跃的同步听歌会话中时，会包含 `session` 字段。
- **平滑进度条与同步歌词插值：** 当 `playing` 为 `true` 时，客户端无需轮询即可本地推算实时播放进度：
  ```text
  livePositionMs = min(durationMs, positionMs + (nowMs - positionUpdatedAtMs) * speed)
  ```

---

### `GET /events`（Server-Sent Events）
长连接 SSE 事件流（`text/event-stream; charset=utf-8`）。

- 建立连接后立即推送一帧初始 `event: state`，其 JSON 结构与 `GET /state` 完全一致。
- 每当曲目、播放/暂停、收藏状态、音量、倍速、随机播放、循环模式、总时长、封面缓存、会话状态或进度跳转（跳变 `> 2s`）发生变化时，立即推送新的 `event: state` 事件帧。
- 空闲期间每 25 秒发送一次 `: keepalive` 注释心跳。

```text
event: state
data: {"protocolVersion":1,"playing":true,"positionMs":1200,...}

: keepalive
```

---

### `GET /cover[?trackId=<id>]`
返回所请求 `trackId` 对应的封面图片二进制数据（`image/jpeg`、`image/png`、`image/webp` 或 `image/gif`；会在当前曲目与活跃队列中查找，省略 `trackId` 时默认返回当前正在播放曲目的封面）。

- 自动复用 Kikite 的离线下载文件、本地文件夹封面以及磁盘封面缓存，必要时按需向当前服务器拉取——外部插件完全无需接触 Subsonic 凭据。
- 当无可用封面时返回 `404 {"error":"cover unavailable"}`。

---

### `GET /lyrics[?trackId=<id>]`
返回指定 `trackId` 的 OpenSubsonic `StructuredLyrics` 对象 JSON 数组（省略 `trackId` 时默认查询当前正在播放的曲目）。

数组中的每一项均遵循 Kikite 的结构化歌词格式（包含 `lang`、`synced`、`offset`、`source`、`timing`、`instrumental`、由 `{start, value}` 组成的 `line` 数组，以及用于逐字时间轴的可选 `cueLine` 数组）。

- 未找到该曲目歌词时返回 `200 []`。
- 未加载曲目且未传入 `trackId` 时返回 `404 {"error":"lyrics unavailable"}`。

---

### `GET /search?q=<query>`
从当前活跃曲库中返回最多 20 首匹配歌曲的 JSON 数组（调用当前 OpenSubsonic/Onzoku 服务器的 `search3` 接口，或查询本地文件夹模式索引）。

```json
[
  {
    "id": "tr-101",
    "title": "Night Drive",
    "artist": "Synthwave",
    "album": "Neon",
    "coverArt": "al-42"
  }
]
```

- 无匹配曲目（或当前没有活跃曲库/服务器）时返回 `200 []`。
- `q` 为空或搜索功能不可用时返回 `404 {"error":"search unavailable"}`。

---

### `POST /control`
发送播放控制或窗口控制指令。请求头必须包含 `Content-Type: application/json`。

**请求体：**
```json
{ "action": "<name>", "value": "<optional>" }
```
*（注意：`playTrack` 使用顶层字段 `"trackId": "<id>"`，而非 `"value"`。）*

**响应：**
- `200 OK`：`{"ok":true}`
- `400 Bad Request`：`{"error":"..."}`（未知操作、缺少字段或参数越界、JSON 格式非法）
- `413 Request Entity Too Large`：请求体超过 16 KiB
- `415 Unsupported Media Type`：缺少 `Content-Type: application/json`

| Action | 参数 | 说明 |
| --- | --- | --- |
| `play` | *（无）* | 若已加载曲目且处于暂停状态，则恢复播放 |
| `pause` | *（无）* | 若正在播放，则暂停 |
| `togglePlayPause` | *（无）* | 切换播放/暂停状态 |
| `stop` | *（无）* | 暂停播放并将进度归零至 `0` ms |
| `next` | *（无）* | 切换至下一曲 |
| `previous` | *（无）* | 从头重播当前曲目或切换至上一曲 |
| `seek` | `"value"`：数值（`>= 0`，单位 ms） | 跳转至指定绝对时间位置（毫秒） |
| `seekRelative` | `"value"`：数值（ms，可正可负） | 相对当前进度快进/快退（自动限制在曲目时长范围内） |
| `volume` | `"value"`：数值（`0.0`–`1.0`） | 设置播放音量并持久化保存该偏好 |
| `shuffle` | `"value"`：可选 `bool` | 传入布尔值时设置随机播放状态；省略时切换开关 |
| `repeat` | `"value"`：可选 `"off" \| "all" \| "one"` | 传入模式时直接设置；省略时循环切换模式 |
| `speed` | `"value"`：数值（`0.5`–`2.0`） | 设置播放倍速 |
| `toggleStar` | *（无）* | 收藏或取消收藏当前播放曲目 |
| `playTrack` | `"trackId"`：字符串 | 播放当前队列中匹配 `trackId` 的曲目 |
| `raiseWindow` | *（无）* | 将 Kikite 窗口置前显示 |
| `toggleWindow` | *（无）* | 显示或隐藏 Kikite 窗口 |

---

## 快速示例

### `curl`（Linux / macOS / Windows）
```bash
# 读取当前播放状态
curl -s http://127.0.0.1:47823/state | jq

# 通过 SSE 订阅实时状态推送（零轮询）
curl -N http://127.0.0.1:47823/events

# 获取当前曲目封面图
curl -s http://127.0.0.1:47823/cover -o /tmp/kikite-cover.jpg

# 获取当前曲目同步歌词
curl -s http://127.0.0.1:47823/lyrics | jq

# 搜索当前活跃曲库
curl -s 'http://127.0.0.1:47823/search?q=night' | jq

# 控制播放
curl -X POST http://127.0.0.1:47823/control \
  -H 'Content-Type: application/json' \
  -d '{"action":"togglePlayPause"}'

curl -X POST http://127.0.0.1:47823/control \
  -H 'Content-Type: application/json' \
  -d '{"action":"volume","value":0.6}'

# 播放队列中的指定曲目
curl -X POST http://127.0.0.1:47823/control \
  -H 'Content-Type: application/json' \
  -d '{"action":"playTrack","trackId":"tr-101"}'
```

### PowerShell（Windows）
```powershell
$ipc = Get-Content "$env:LOCALAPPDATA\kikite\ipc.json" | ConvertFrom-Json
Invoke-RestMethod "$($ipc.url)/state"
Invoke-RestMethod -Method Post "$($ipc.url)/control" `
  -ContentType 'application/json' `
  -Body '{"action":"next"}'
```
