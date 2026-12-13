import AVFoundation
import Flutter
import Intents
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, INPlayMediaIntentHandling {
  static weak var shared: AppDelegate?

  private var deepLinkChannel: FlutterMethodChannel?
  private var siriChannel: FlutterMethodChannel?
  private var pendingInitialLink: String?
  private var pendingSiriArgs: [String: Any]?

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
    let shuffle = intent.playShuffled?.boolValue ?? false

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
