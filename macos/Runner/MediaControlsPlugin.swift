import Cocoa
import FlutterMacOS
import MediaPlayer

/// Bridges macOS `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter` to Flutter
/// via the `kikite/media_controls` method channel.
final class MediaControlsPlugin {
  private let channel: FlutterMethodChannel
  private var lastArtworkUrl: String?
  private var cachedArtwork: MPMediaItemArtwork?
  private var artworkTask: URLSessionDataTask?
  private var commandTargets: [(MPRemoteCommand, Any)] = []

  init(messenger: FlutterBinaryMessenger) {
    self.channel = FlutterMethodChannel(
      name: "kikite/media_controls",
      binaryMessenger: messenger
    )
    self.channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "updateMetadata":
        if let args = call.arguments as? [String: Any] {
          self.handleUpdateMetadata(args)
        }
        result(true)
      case "clear":
        self.clearNowPlaying()
        result(true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    registerRemoteCommands()
  }

  deinit {
    artworkTask?.cancel()
    artworkTask = nil
    for (command, target) in commandTargets {
      command.removeTarget(target)
    }
    commandTargets.removeAll()
    channel.setMethodCallHandler(nil)
    clearNowPlaying()
  }

  private func registerRemoteCommands() {
    let center = MPRemoteCommandCenter.shared()

    addCommand(center.playCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("play", arguments: nil)
      }
      return .success
    }
    addCommand(center.pauseCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("pause", arguments: nil)
      }
      return .success
    }
    addCommand(center.togglePlayPauseCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("playPause", arguments: nil)
      }
      return .success
    }
    addCommand(center.stopCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("stop", arguments: nil)
      }
      return .success
    }
    addCommand(center.nextTrackCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("next", arguments: nil)
      }
      return .success
    }
    addCommand(center.previousTrackCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("previous", arguments: nil)
      }
      return .success
    }
    addCommand(center.changePlaybackPositionCommand) { [weak self] event in
      guard let posEvent = event as? MPChangePlaybackPositionCommandEvent else {
        return .commandFailed
      }
      let posMs = Int((posEvent.positionTime * 1000.0).rounded())
      DispatchQueue.main.async {
        self?.channel.invokeMethod("seek", arguments: posMs)
      }
      return .success
    }
    addCommand(center.changeShuffleModeCommand) { [weak self] event in
      guard let shuffleEvent = event as? MPChangeShuffleModeCommandEvent else {
        return .commandFailed
      }
      let enabled = shuffleEvent.shuffleType != .off
      DispatchQueue.main.async {
        self?.channel.invokeMethod("setShuffle", arguments: enabled)
      }
      return .success
    }
    addCommand(center.changeRepeatModeCommand) { [weak self] event in
      guard let repeatEvent = event as? MPChangeRepeatModeCommandEvent else {
        return .commandFailed
      }
      let mode: String
      switch repeatEvent.repeatType {
      case .one:
        mode = "Track"
      case .all:
        mode = "Playlist"
      default:
        mode = "None"
      }
      DispatchQueue.main.async {
        self?.channel.invokeMethod("setRepeatMode", arguments: mode)
      }
      return .success
    }
    center.likeCommand.localizedTitle = "Favorite"
    center.likeCommand.localizedShortTitle = "Favorite"
    addCommand(center.likeCommand) { [weak self] _ in
      DispatchQueue.main.async {
        self?.channel.invokeMethod("toggleFavorite", arguments: nil)
      }
      return .success
    }
  }

  private func addCommand(
    _ command: MPRemoteCommand,
    handler: @escaping (MPRemoteCommandEvent) -> MPRemoteCommandHandlerStatus
  ) {
    command.isEnabled = true
    let token = command.addTarget(handler: handler)
    commandTargets.append((command, token))
  }

  private func handleUpdateMetadata(_ args: [String: Any]) {
    let hasTrack = (args["hasTrack"] as? Bool) ?? false
    if !hasTrack {
      clearNowPlaying()
      return
    }

    let title = (args["title"] as? String) ?? ""
    let artist = (args["artist"] as? String) ?? ""
    let album = (args["album"] as? String) ?? ""
    let durationMs = (args["durationMs"] as? NSNumber)?.doubleValue ?? 0
    let positionMs = (args["positionMs"] as? NSNumber)?.doubleValue ?? 0
    let playing = (args["playing"] as? Bool) ?? false
    let rawPlaybackSpeed = (args["playbackSpeed"] as? NSNumber)?.doubleValue ?? 1.0
    let playbackSpeed = rawPlaybackSpeed.isFinite ? min(max(rawPlaybackSpeed, 0.5), 2.0) : 1.0
    let artUrl = args["artUrl"] as? String

    let remoteCenter = MPRemoteCommandCenter.shared()
    if let shuffled = args["shuffled"] as? Bool {
      remoteCenter.changeShuffleModeCommand.currentShuffleType =
        shuffled ? .items : .off
    }
    if let repeatMode = args["repeatMode"] as? String {
      let repeatType: MPRepeatType
      switch repeatMode {
      case "Track":
        repeatType = .one
      case "Playlist":
        repeatType = .all
      default:
        repeatType = .off
      }
      remoteCenter.changeRepeatModeCommand.currentRepeatType = repeatType
    }
    if let isStarred = args["isStarred"] as? Bool {
      remoteCenter.likeCommand.isActive = isStarred
    }

    var info: [String: Any] = [
      MPMediaItemPropertyTitle: title,
      MPMediaItemPropertyArtist: artist,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: max(0.0, positionMs / 1000.0),
      MPNowPlayingInfoPropertyPlaybackRate: playing ? playbackSpeed : 0.0,
      MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
    ]
    if !album.isEmpty {
      info[MPMediaItemPropertyAlbumTitle] = album
    }
    if durationMs > 0 {
      info[MPMediaItemPropertyPlaybackDuration] = durationMs / 1000.0
    }

    if let artUrl = artUrl, !artUrl.isEmpty {
      if artUrl == lastArtworkUrl, let cached = cachedArtwork {
        info[MPMediaItemPropertyArtwork] = cached
      } else if artUrl != lastArtworkUrl {
        if artUrl.hasPrefix("file://") || artUrl.hasPrefix("/") {
          if let localArtwork = loadLocalArtworkIfFile(for: artUrl) {
            info[MPMediaItemPropertyArtwork] = localArtwork
          }
        } else {
          fetchArtwork(for: artUrl)
        }
      }
    } else {
      artworkTask?.cancel()
      artworkTask = nil
      lastArtworkUrl = nil
      cachedArtwork = nil
    }

    let center = MPNowPlayingInfoCenter.default()
    center.nowPlayingInfo = info
    center.playbackState = playing ? .playing : .paused
  }

  private func loadLocalArtworkIfFile(for urlString: String) -> MPMediaItemArtwork? {
    let fileUrl: URL?
    if urlString.hasPrefix("file://") {
      fileUrl = URL(string: urlString)
    } else if urlString.hasPrefix("/") {
      fileUrl = URL(fileURLWithPath: urlString)
    } else {
      fileUrl = nil
    }
    guard let localUrl = fileUrl, localUrl.isFileURL else {
      return nil
    }
    artworkTask?.cancel()
    artworkTask = nil
    lastArtworkUrl = urlString
    guard let image = NSImage(contentsOf: localUrl) else {
      cachedArtwork = nil
      return nil
    }
    let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    cachedArtwork = artwork
    return artwork
  }

  private func fetchArtwork(for urlString: String) {
    artworkTask?.cancel()
    artworkTask = nil
    lastArtworkUrl = urlString
    cachedArtwork = nil

    guard let url = URL(string: urlString) else {
      lastArtworkUrl = nil
      return
    }
    let task = URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
      guard error == nil, let data = data, let image = NSImage(data: data) else {
        DispatchQueue.main.async { [weak self] in
          guard let self = self, self.lastArtworkUrl == urlString else { return }
          self.lastArtworkUrl = nil
          self.artworkTask = nil
        }
        return
      }
      let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
      DispatchQueue.main.async { [weak self] in
        guard let self = self, self.lastArtworkUrl == urlString else { return }
        self.artworkTask = nil
        self.cachedArtwork = artwork
        let center = MPNowPlayingInfoCenter.default()
        if var current = center.nowPlayingInfo {
          current[MPMediaItemPropertyArtwork] = artwork
          center.nowPlayingInfo = current
        }
      }
    }
    artworkTask = task
    task.resume()
  }

  private func clearNowPlaying() {
    artworkTask?.cancel()
    artworkTask = nil
    lastArtworkUrl = nil
    cachedArtwork = nil
    let remoteCenter = MPRemoteCommandCenter.shared()
    remoteCenter.changeShuffleModeCommand.currentShuffleType = .off
    remoteCenter.changeRepeatModeCommand.currentRepeatType = .off
    remoteCenter.likeCommand.isActive = false
    let center = MPNowPlayingInfoCenter.default()
    center.nowPlayingInfo = nil
    center.playbackState = .stopped
  }
}
