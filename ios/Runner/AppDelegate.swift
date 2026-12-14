import AVFoundation
import AVKit
import Flutter
import Intents
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, INPlayMediaIntentHandling, UIDocumentPickerDelegate {
  static weak var shared: AppDelegate?

  private var sharedEngine: FlutterEngine?
  private var pluginsRegistered = false
  private var deepLinkChannel: FlutterMethodChannel?
  private var siriChannel: FlutterMethodChannel?
  private var storageChannel: FlutterMethodChannel?
  private var pendingInitialLink: String?
  private var dartReady = false
  private var pendingSiriArgs: [String: Any]?
  private var siriReady = false
  private var pendingFolderPickResult: FlutterResult?
  private var activeSecurityScopedURL: URL?
  private let savedFolderBookmarkKey = "kikite.downloads.customFolderBookmark"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    AppDelegate.shared = self
    configureAudioSession()
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleMediaServicesWereReset),
      name: AVAudioSession.mediaServicesWereResetNotification,
      object: AVAudioSession.sharedInstance()
    )

    if let url = launchOptions?[.url] as? URL {
      pendingInitialLink = url.absoluteString
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func ensureFlutterEngine() -> FlutterEngine {
    if let existing = sharedEngine {
      return existing
    }
    let engine = FlutterEngine(name: "kikite_shared_engine", project: nil)
    engine.run()
    registerPluginsAndChannels(with: engine)
    sharedEngine = engine
    return engine
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    registerPluginsAndChannels(with: engineBridge.pluginRegistry)
  }

  private func registerPluginsAndChannels(with registry: FlutterPluginRegistry) {
    guard !pluginsRegistered else { return }
    pluginsRegistered = true

    GeneratedPluginRegistrant.register(with: registry)

    if let registrar = registry.registrar(forPlugin: "KikiteChannels") {
      let messenger = registrar.messenger()

      let deviceInfoChannel = FlutterMethodChannel(
        name: "kikite/device_info",
        binaryMessenger: messenger
      )
      deviceInfoChannel.setMethodCallHandler { call, result in
        if call.method == "getDeviceName" {
          result(UIDevice.current.name)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      let platformChannel = FlutterMethodChannel(
        name: "kikite/platform",
        binaryMessenger: messenger
      )
      platformChannel.setMethodCallHandler { call, result in
        if call.method == "openExternalUrl" {
          let rawUrl = (call.arguments as? [String: Any])?["url"] as? String
            ?? (call.arguments as? String)
            ?? ""
          let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
          guard let url = URL(string: trimmed),
                let scheme = url.scheme?.lowercased(),
                scheme == "http" || scheme == "https" else {
            result(false)
            return
          }
          DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { success in
              result(success)
            }
          }
        } else {
          result(FlutterMethodNotImplemented)
        }
      }

      let linkChannel = FlutterMethodChannel(
        name: "kikite/deeplink",
        binaryMessenger: messenger
      )
      linkChannel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "getInitialLink" {
          self.dartReady = true
          let link = self.pendingInitialLink
          self.pendingInitialLink = nil
          result(link)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.deepLinkChannel = linkChannel

      let siri = FlutterMethodChannel(
        name: "kikite/siri",
        binaryMessenger: messenger
      )
      siri.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        if call.method == "getPendingSiriSearch" {
          self.siriReady = true
          let queued = self.pendingSiriArgs
          self.pendingSiriArgs = nil
          result(queued)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.siriChannel = siri

      let storage = FlutterMethodChannel(
        name: "kikite/storage",
        binaryMessenger: messenger
      )
      storage.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        switch call.method {
        case "pickFolder":
          self.presentFolderPicker(result: result)
        case "resolveSavedFolder":
          result(self.resolveSavedFolderBookmark())
        case "clearSavedFolder":
          self.clearSavedFolderBookmark()
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      self.storageChannel = storage
      VisualizerPlugin.shared.register(with: messenger)
      registrar.register(
        AirPlayRoutePickerFactory(),
        withId: "kikite/airplay_route_picker"
      )
    }
  }

  override func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    if connectingSceneSession.role.rawValue == "CPTemplateApplicationSceneSessionRoleApplication" {
      _ = ensureFlutterEngine()
      return UISceneConfiguration(
        name: "CarPlay Configuration",
        sessionRole: connectingSceneSession.role
      )
    }
    return UISceneConfiguration(
      name: "Default Configuration",
      sessionRole: connectingSceneSession.role
    )
  }

  func handleIncomingDeepLink(_ urlString: String, isInitial: Bool) {
    guard !urlString.isEmpty else { return }
    if !dartReady {
      pendingInitialLink = urlString
      return
    }
    if let channel = deepLinkChannel {
      channel.invokeMethod("onLink", arguments: urlString)
    } else {
      pendingInitialLink = urlString
    }
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    handleIncomingDeepLink(url.absoluteString, isInitial: false)
    return super.application(app, open: url, options: options)
  }

  @available(iOS 14.0, *)
  override func application(
    _ application: UIApplication,
    handlerFor intent: INIntent
  ) -> Any? {
    if intent is INPlayMediaIntent {
      return self
    }
    return nil
  }

  func handle(
    intent: INPlayMediaIntent,
    completion: @escaping (INPlayMediaIntentResponse) -> Void
  ) {
    let query = intent.mediaSearch?.mediaName
      ?? intent.mediaSearch?.artistName
      ?? intent.mediaSearch?.albumName
      ?? intent.mediaContainer?.title
      ?? ""
    let mediaType = Self.mapMediaType(intent.mediaSearch?.mediaType)
    let shuffle = intent.playShuffled ?? false

    let args: [String: Any] = [
      "query": query,
      "mediaType": mediaType,
      "shuffle": shuffle,
    ]

    DispatchQueue.main.async { [weak self] in
      guard let self = self else {
        completion(INPlayMediaIntentResponse(code: .failure, userActivity: nil))
        return
      }
      _ = self.ensureFlutterEngine()
      if self.siriReady, let channel = self.siriChannel {
        channel.invokeMethod("playFromSearch", arguments: args)
      } else {
        self.pendingSiriArgs = args
      }
      completion(INPlayMediaIntentResponse(code: .success, userActivity: nil))
    }
  }

  private func presentFolderPicker(result: @escaping FlutterResult) {
    DispatchQueue.main.async { [weak self] in
      guard let self = self else {
        result(nil)
        return
      }
      guard let presenter = self.topMostViewController() else {
        result(FlutterError(code: "NO_VIEW_CONTROLLER", message: "Unable to find active view controller", details: nil))
        return
      }
      self.pendingFolderPickResult?(nil)
      self.pendingFolderPickResult = result

      let picker: UIDocumentPickerViewController
      if #available(iOS 14.0, *) {
        picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.folder])
      } else {
        picker = UIDocumentPickerViewController(documentTypes: ["public.folder"], in: .open)
      }
      picker.delegate = self
      picker.allowsMultipleSelection = false
      presenter.present(picker, animated: true, completion: nil)
    }
  }

  private func resolveSavedFolderBookmark() -> [String: String]? {
    guard let bookmarkData = UserDefaults.standard.data(forKey: savedFolderBookmarkKey) else {
      return nil
    }
    do {
      var isStale = false
      let url = try URL(
        resolvingBookmarkData: bookmarkData,
        options: [],
        relativeTo: nil,
        bookmarkDataIsStale: &isStale
      )
      if let previous = activeSecurityScopedURL, previous != url {
        previous.stopAccessingSecurityScopedResource()
      }
      let started = url.startAccessingSecurityScopedResource()
      if started {
        activeSecurityScopedURL = url
      }
      if isStale {
        if let refreshed = try? url.bookmarkData(
          options: .minimalBookmark,
          includingResourceValuesForKeys: nil,
          relativeTo: nil
        ) {
          UserDefaults.standard.set(refreshed, forKey: savedFolderBookmarkKey)
        }
      }
      let label = url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
      return [
        "uri": url.path,
        "label": label,
      ]
    } catch {
      NSLog("Kikite AppDelegate: failed to resolve saved folder bookmark: \(error.localizedDescription)")
      return nil
    }
  }

  private func clearSavedFolderBookmark() {
    activeSecurityScopedURL?.stopAccessingSecurityScopedResource()
    activeSecurityScopedURL = nil
    UserDefaults.standard.removeObject(forKey: savedFolderBookmarkKey)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let pending = pendingFolderPickResult else { return }
    pendingFolderPickResult = nil

    guard let url = urls.first else {
      pending(nil)
      return
    }
    if let previous = activeSecurityScopedURL, previous != url {
      previous.stopAccessingSecurityScopedResource()
    }
    let started = url.startAccessingSecurityScopedResource()
    if started {
      activeSecurityScopedURL = url
    }
    do {
      let bookmarkData = try url.bookmarkData(
        options: .minimalBookmark,
        includingResourceValuesForKeys: nil,
        relativeTo: nil
      )
      UserDefaults.standard.set(bookmarkData, forKey: savedFolderBookmarkKey)
      let label = url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
      pending([
        "uri": url.path,
        "label": label,
      ])
    } catch {
      pending(FlutterError(
        code: "BOOKMARK_FAILED",
        message: "Failed to save folder bookmark: \(error.localizedDescription)",
        details: nil
      ))
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let pending = pendingFolderPickResult
    pendingFolderPickResult = nil
    pending?(nil)
  }

  private func topMostViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let activeScene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
    let keyWindow = activeScene?.windows.first { $0.isKeyWindow } ?? activeScene?.windows.first
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  private func configureAudioSession() {
    do {
      let session = AVAudioSession.sharedInstance()
      if #available(iOS 11.0, *) {
        try session.setCategory(.playback, mode: .default, policy: .longFormAudio)
      } else {
        try session.setCategory(.playback, mode: .default)
      }
    } catch {
      NSLog("Kikite AppDelegate: failed to configure AVAudioSession: \(error.localizedDescription)")
    }
  }

  @objc private func handleMediaServicesWereReset() {
    NSLog("Kikite AppDelegate: AVAudioSession media services were reset; reconfiguring audio session")
    configureAudioSession()
  }

  private static func mapMediaType(_ type: INMediaItemType?) -> String {
    guard let type = type else { return "any" }
    switch type {
    case .song:
      return "song"
    case .album:
      return "album"
    case .artist:
      return "artist"
    case .playlist:
      return "playlist"
    default:
      return "any"
    }
  }
}

private final class AirPlayRoutePickerFactory: NSObject, FlutterPlatformViewFactory {
  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    AirPlayRoutePickerPlatformView(frame: frame, arguments: args)
  }
}

private final class AirPlayRoutePickerPlatformView: NSObject, FlutterPlatformView {
  private let containerView: UIView

  init(frame: CGRect, arguments args: Any?) {
    let params = args as? [String: Any]
    if #available(iOS 11.0, *) {
      let picker = AVRoutePickerView(frame: frame)
      if #available(iOS 13.0, *) {
        picker.prioritizesVideoDevices = false
      }
      if let tintArgb = (params?["tintColor"] as? NSNumber)?.uint32Value {
        picker.tintColor = Self.colorFromArgb(tintArgb)
      }
      if let activeTintArgb = (params?["activeTintColor"] as? NSNumber)?.uint32Value {
        picker.activeTintColor = Self.colorFromArgb(activeTintArgb)
      }
      self.containerView = picker
    } else {
      self.containerView = UIView(frame: frame)
    }
    super.init()
  }

  func view() -> UIView {
    containerView
  }

  private static func colorFromArgb(_ argb: UInt32) -> UIColor {
    let a = CGFloat((argb >> 24) & 0xFF) / 255.0
    let r = CGFloat((argb >> 16) & 0xFF) / 255.0
    let g = CGFloat((argb >> 8) & 0xFF) / 255.0
    let b = CGFloat(argb & 0xFF) / 255.0
    return UIColor(red: r, green: g, blue: b, alpha: a)
  }
}
