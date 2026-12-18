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
  private var showHideMenuItem: NSMenuItem?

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
      showHideMenuItem = nil
    }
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
      button.toolTip = "Kikite"
    }

    let menu = NSMenu()
    let toggleItem = NSMenuItem(
      title: "Show / Hide Kikite",
      action: #selector(toggleMainWindow),
      keyEquivalent: ""
    )
    toggleItem.target = self
    menu.addItem(toggleItem)
    self.showHideMenuItem = toggleItem

    menu.addItem(NSMenuItem.separator())

    let playPauseItem = NSMenuItem(
      title: "Play / Pause",
      action: #selector(trayPlayPause),
      keyEquivalent: ""
    )
    playPauseItem.target = self
    menu.addItem(playPauseItem)

    let nextItem = NSMenuItem(
      title: "Next Track",
      action: #selector(trayNext),
      keyEquivalent: ""
    )
    nextItem.target = self
    menu.addItem(nextItem)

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

  @objc private func trayNext() {
    windowChannel?.invokeMethod("onTrayCommand", arguments: "next")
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
