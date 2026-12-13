import AVFoundation
import Flutter
import Intents
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, INPlayMediaIntentHandling, UIDocumentPickerDelegate {
  static weak var shared: AppDelegate?

  private var deepLinkChannel: FlutterMethodChannel?
  private var siriChannel: FlutterMethodChannel?
  private var storageChannel: FlutterMethodChannel?
  private var pendingInitialLink: String?
  private var pendingSiriArgs: [String: Any]?
  private var pendingFolderPickResult: FlutterResult?
  private var activeSecurityScopedURL: URL?
  private let savedFolderBookmarkKey = "kikite.downloads.customFolderBookmark"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    AppDelegate.shared = self
    configureAudioSession()

    if let url = launchOptions?[.url] as? URL {
      pendingInitialLink = url.absoluteString
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "KikiteChannels") {
      let messenger = registrar.messenger()

      let linkChannel = FlutterMethodChannel(
        name: "kikite/deeplink",
        binaryMessenger: messenger
      )
      linkChannel.setMethodCallHandler { [weak self] call, result in
        if call.method == "getInitialLink" {
          result(self?.pendingInitialLink)
          self?.pendingInitialLink = nil
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
      self.deepLinkChannel = linkChannel

      let siri = FlutterMethodChannel(
        name: "kikite/siri",
        binaryMessenger: messenger
      )
      self.siriChannel = siri

      if let queued = pendingSiriArgs {
        pendingSiriArgs = nil
        siri.invokeMethod("playFromSearch", arguments: queued)
      }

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
    }
  }

  func handleIncomingDeepLink(_ urlString: String, isInitial: Bool) {
    guard !urlString.isEmpty else { return }
    if let channel = deepLinkChannel, !isInitial {
      channel.invokeMethod("onLink", arguments: urlString)
    } else {
      pendingInitialLink = urlString
      if let channel = deepLinkChannel {
        channel.invokeMethod("onLink", arguments: urlString)
        pendingInitialLink = nil
      }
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
      if let channel = self.siriChannel {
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
      try session.setCategory(.playback, mode: .default)
    } catch {
      NSLog("Kikite AppDelegate: failed to configure AVAudioSession: \(error.localizedDescription)")
    }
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
