import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var deepLinkChannel: FlutterMethodChannel?
  private var initialLink: String?
  private var dartReady = false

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
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
