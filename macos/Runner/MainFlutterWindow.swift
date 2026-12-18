import AVKit
import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var mediaControlsPlugin: MediaControlsPlugin?
  private var lastLeftMouseDownEvent: NSEvent?
  private weak var flutterViewControllerRef: FlutterViewController?
  private var visualEffectView: NSVisualEffectView?

  override func sendEvent(_ event: NSEvent) {
    if event.type == .leftMouseDown {
      lastLeftMouseDownEvent = event
    }
    super.sendEvent(event)
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.flutterViewControllerRef = flutterViewController
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.minSize = NSSize(width: 820, height: 560)
    self.title = "Kikite"

    RegisterGeneratedPlugins(registry: flutterViewController)
    flutterViewController
      .registrar(forPlugin: "AirPlayRoutePickerPlugin")
      .register(
        MacAirPlayRoutePickerFactory(),
        withId: "kikite/airplay_route_picker"
      )

    let messenger = flutterViewController.engine.binaryMessenger
    self.mediaControlsPlugin = MediaControlsPlugin(messenger: messenger)
    (NSApp.delegate as? AppDelegate)?.attachDeepLinkChannel(messenger: messenger)

    let windowChannel = FlutterMethodChannel(
      name: "kikite/window",
      binaryMessenger: messenger
    )
    windowChannel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "setFrameless":
        let enabled = (call.arguments as? Bool) ?? false
        if enabled {
          self.styleMask.insert(.fullSizeContentView)
          self.titleVisibility = .hidden
          self.titlebarAppearsTransparent = true
          self.standardWindowButton(.closeButton)?.isHidden = true
          self.standardWindowButton(.miniaturizeButton)?.isHidden = true
          self.standardWindowButton(.zoomButton)?.isHidden = true
        } else {
          self.styleMask.remove(.fullSizeContentView)
          self.titleVisibility = .visible
          self.titlebarAppearsTransparent = false
          self.standardWindowButton(.closeButton)?.isHidden = false
          self.standardWindowButton(.miniaturizeButton)?.isHidden = false
          self.standardWindowButton(.zoomButton)?.isHidden = false
        }
        result(true)
      case "setTransparent":
        let enabled = (call.arguments as? Bool) ?? false
        if enabled {
          self.isOpaque = false
          self.backgroundColor = .clear
          self.flutterViewControllerRef?.backgroundColor = .clear
          if let contentView = self.contentView {
            let effectView: NSVisualEffectView
            if let existing = self.visualEffectView {
              effectView = existing
            } else {
              let v = NSVisualEffectView(frame: contentView.bounds)
              v.autoresizingMask = [.width, .height]
              v.blendingMode = .behindWindow
              v.material = .underWindowBackground
              v.state = .active
              contentView.addSubview(v, positioned: .below, relativeTo: nil)
              self.visualEffectView = v
              effectView = v
            }
            effectView.isHidden = false
          }
        } else {
          self.visualEffectView?.isHidden = true
          self.isOpaque = true
          self.backgroundColor = .windowBackgroundColor
          self.flutterViewControllerRef?.backgroundColor = .windowBackgroundColor
        }
        result(true)
      case "startDrag":
        let dragEvent: NSEvent?
        if let current = NSApp.currentEvent, current.type == .leftMouseDown {
          dragEvent = current
        } else if let cached = self.lastLeftMouseDownEvent, cached.type == .leftMouseDown {
          dragEvent = cached
        } else {
          dragEvent = nil
        }
        if let event = dragEvent {
          self.performDrag(with: event)
          result(true)
        } else {
          result(false)
        }
      case "raise":
        NSApp.activate(ignoringOtherApps: true)
        self.makeKeyAndOrderFront(nil)
        result(true)
      case "minimize":
        self.miniaturize(nil)
        result(true)
      case "toggleMaximize":
        self.zoom(nil)
        result(self.isZoomed)
      case "isMaximized":
        result(self.isZoomed)
      case "close":
        self.performClose(nil)
        result(true)
      case "setFullscreen":
        let enabled = (call.arguments as? Bool) ?? false
        let isFs = self.styleMask.contains(.fullScreen)
        if enabled != isFs {
          self.toggleFullScreen(nil)
        }
        result(true)
      case "isFullscreen":
        result(self.styleMask.contains(.fullScreen))
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    super.awakeFromNib()
  }
}

private final class MacAirPlayRoutePickerFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> (FlutterMessageCodec & NSObjectProtocol)? {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withViewIdentifier viewId: Int64, arguments args: Any?) -> NSView {
    let params = args as? [String: Any]
    if #available(macOS 10.15, *) {
      let picker = AVRoutePickerView(frame: .zero)
      picker.isRoutePickerButtonBordered = false
      if let tintArgb = (params?["tintColor"] as? NSNumber)?.uint32Value {
        picker.setRoutePickerButtonColor(Self.colorFromArgb(tintArgb), for: .normal)
      }
      if let activeTintArgb = (params?["activeTintColor"] as? NSNumber)?.uint32Value {
        picker.setRoutePickerButtonColor(Self.colorFromArgb(activeTintArgb), for: .active)
      }
      return picker
    }
    return NSView(frame: .zero)
  }

  private static func colorFromArgb(_ argb: UInt32) -> NSColor {
    let a = CGFloat((argb >> 24) & 0xFF) / 255.0
    let r = CGFloat((argb >> 16) & 0xFF) / 255.0
    let g = CGFloat((argb >> 8) & 0xFF) / 255.0
    let b = CGFloat(argb & 0xFF) / 255.0
    return NSColor(srgbRed: r, green: g, blue: b, alpha: a)
  }
}
