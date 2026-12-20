import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var deepLinkChannel: FlutterMethodChannel?
  private weak var windowChannel: FlutterMethodChannel?
  private var initialLink: String?
  private var dartReady = false
  private(set) var minimizeToTray = false
  private var statusItem: NSStatusItem?
  private var nowPlayingMenuItem: NSMenuItem?
  private var playPauseMenuItem: NSMenuItem?
  private var previousMenuItem: NSMenuItem?
  private var nextMenuItem: NSMenuItem?
  private var favoriteMenuItem: NSMenuItem?
  private var showHideMenuItem: NSMenuItem?
  private var trayNowPlaying = "Not Playing"
  private var trayHasTrack = false
  private var trayPlaying = false
  private var trayIsStarred = false

  private var activeObserver: NSObjectProtocol?

  deinit {
    if let observer = activeObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }

  func attachWindowChannel(_ channel: FlutterMethodChannel) {
    self.windowChannel = channel
    if activeObserver == nil {
      activeObserver = NotificationCenter.default.addObserver(
        forName: NSApplication.didBecomeActiveNotification,
        object: NSApp,
        queue: .main
      ) { [weak self] _ in
        guard let self = self, self.minimizeToTray,
              let window = self.targetMainWindow(), !window.isVisible else {
          return
        }
        window.makeKeyAndOrderFront(nil)
      }
    }
  }

  func setMinimizeToTray(_ enabled: Bool) {
    minimizeToTray = enabled
    if enabled {
      ensureStatusItem()
    } else if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
      nowPlayingMenuItem = nil
      playPauseMenuItem = nil
      previousMenuItem = nil
      nextMenuItem = nil
      favoriteMenuItem = nil
      showHideMenuItem = nil
    }
  }

  func updateTrayState(
    nowPlaying: String,
    hasTrack: Bool,
    playing: Bool,
    isStarred: Bool
  ) {
    trayNowPlaying = nowPlaying.isEmpty ? "Not Playing" : nowPlaying
    trayHasTrack = hasTrack
    trayPlaying = playing
    trayIsStarred = isStarred
    applyTrayMenuState()
  }

  private func applyTrayMenuState() {
    nowPlayingMenuItem?.title = trayNowPlaying
    nowPlayingMenuItem?.isEnabled = false
    playPauseMenuItem?.title =
      trayHasTrack ? (trayPlaying ? "Pause" : "Play") : "Play / Pause"
    playPauseMenuItem?.isEnabled = trayHasTrack
    previousMenuItem?.isEnabled = trayHasTrack
    nextMenuItem?.isEnabled = trayHasTrack
    favoriteMenuItem?.title =
      trayIsStarred ? "Remove from Favorites" : "Add to Favorites"
    favoriteMenuItem?.isEnabled = trayHasTrack
    statusItem?.button?.toolTip = trayHasTrack ? trayNowPlaying : "Kikite"
  }

  private func ensureStatusItem() {
    if statusItem != nil { return }
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    if let button = item.button {
      if #available(macOS 11.0, *),
         let symbol = NSImage(systemSymbolName: "music.note", accessibilityDescription: "Kikite") {
        symbol.isTemplate = true
        button.image = symbol
      } else if let appIcon = NSApp.applicationIconImage.copy() as? NSImage {
        appIcon.size = NSSize(width: 18, height: 18)
        button.image = appIcon
      } else {
        button.title = "K"
      }
      button.toolTip = trayHasTrack ? trayNowPlaying : "Kikite"
    }

    let menu = NSMenu()
    menu.autoenablesItems = false

    let nowPlayingItem = NSMenuItem(
      title: trayNowPlaying,
      action: nil,
      keyEquivalent: ""
    )
    nowPlayingItem.isEnabled = false
    menu.addItem(nowPlayingItem)
    self.nowPlayingMenuItem = nowPlayingItem

    menu.addItem(NSMenuItem.separator())

    let playPauseItem = NSMenuItem(
      title: trayHasTrack ? (trayPlaying ? "Pause" : "Play") : "Play / Pause",
      action: #selector(trayPlayPause),
      keyEquivalent: ""
    )
    playPauseItem.target = self
    playPauseItem.isEnabled = trayHasTrack
    menu.addItem(playPauseItem)
    self.playPauseMenuItem = playPauseItem

    let previousItem = NSMenuItem(
      title: "Previous Track",
      action: #selector(trayPrevious),
      keyEquivalent: ""
    )
    previousItem.target = self
    previousItem.isEnabled = trayHasTrack
    menu.addItem(previousItem)
    self.previousMenuItem = previousItem

    let nextItem = NSMenuItem(
      title: "Next Track",
      action: #selector(trayNext),
      keyEquivalent: ""
    )
    nextItem.target = self
    nextItem.isEnabled = trayHasTrack
    menu.addItem(nextItem)
    self.nextMenuItem = nextItem

    let favoriteItem = NSMenuItem(
      title: trayIsStarred ? "Remove from Favorites" : "Add to Favorites",
      action: #selector(trayToggleFavorite),
      keyEquivalent: ""
    )
    favoriteItem.target = self
    favoriteItem.isEnabled = trayHasTrack
    menu.addItem(favoriteItem)
    self.favoriteMenuItem = favoriteItem

    menu.addItem(NSMenuItem.separator())

    let toggleItem = NSMenuItem(
      title: "Show / Hide Kikite",
      action: #selector(toggleMainWindow),
      keyEquivalent: ""
    )
    toggleItem.target = self
    menu.addItem(toggleItem)
    self.showHideMenuItem = toggleItem

    menu.addItem(NSMenuItem.separator())

    let quitItem = NSMenuItem(
      title: "Quit Kikite",
      action: #selector(trayQuit),
      keyEquivalent: "q"
    )
    quitItem.target = self
    menu.addItem(quitItem)

    item.menu = menu
    statusItem = item
  }

  private func targetMainWindow() -> NSWindow? {
    return mainFlutterWindow ?? NSApp.windows.first(where: { $0 is MainFlutterWindow })
  }

  @objc private func toggleMainWindow() {
    guard let window = targetMainWindow() else { return }
    if window.isVisible {
      window.orderOut(nil)
    } else {
      NSApp.activate(ignoringOtherApps: true)
      window.makeKeyAndOrderFront(nil)
    }
  }

  @objc private func trayPlayPause() {
    windowChannel?.invokeMethod("onTrayCommand", arguments: "playPause")
  }

  @objc private func trayPrevious() {
    windowChannel?.invokeMethod("onTrayCommand", arguments: "previous")
  }

  @objc private func trayNext() {
    windowChannel?.invokeMethod("onTrayCommand", arguments: "next")
  }

  @objc private func trayToggleFavorite() {
    windowChannel?.invokeMethod("onTrayCommand", arguments: "toggleFavorite")
  }

  @objc private func trayQuit() {
    minimizeToTray = false
    if let item = statusItem {
      NSStatusBar.system.removeStatusItem(item)
      statusItem = nil
    }
    if let channel = windowChannel {
      channel.invokeMethod("onTrayCommand", arguments: "quit")
    } else {
      NSApp.terminate(nil)
    }
  }

  func attachDeepLinkChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "kikite/deeplink",
      binaryMessenger: messenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "getInitialLink":
        self.dartReady = true
        let link = self.initialLink
        self.initialLink = nil
        result(link)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.deepLinkChannel = channel
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    guard let url = urls.first?.absoluteString, !url.isEmpty else {
      return
    }
    if dartReady, let channel = deepLinkChannel {
      channel.invokeMethod("onLink", arguments: url)
    } else {
      initialLink = url
    }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return !minimizeToTray
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
