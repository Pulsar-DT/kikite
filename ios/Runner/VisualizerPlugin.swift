import Accelerate
import AVFoundation
import Flutter
import Foundation
import MediaToolbox
import ObjectiveC
import os.lock

/// Native iOS real-time FFT audio visualizer backed by `MTAudioProcessingTap`
/// and `Accelerate` (`vDSP_fft_zrip` on a 1024-sample ring buffer).
///
/// Exposes:
/// - `MethodChannel("kikite/visualizer_ctrl")` with `start` / `stop`
/// - `EventChannel("kikite/visualizer")` streaming 64 log-spaced bands (`0.0..1.0`)
///
/// Attaches safely via a lightweight `AVPlayer.replaceCurrentItem(with:)` hook
/// for progressive HTTP streams & local files, and no-ops gracefully on HLS or
/// protected assets without ever interrupting playback.
final class VisualizerPlugin: NSObject, FlutterStreamHandler {
  static let shared = VisualizerPlugin()

  private static let ctrlChannelName = "kikite/visualizer_ctrl"
  private static let eventChannelName = "kikite/visualizer"
  private static let fftSize = 1024
  private static let log2n: vDSP_Length = 10
  private static let bandCount = 64
  private static let rawBandCount = 16
  private static let hannEnergyGain: Double = 0.375
  private static let silenceRmsGateDb: Double = -72.0
  private static let silencePeakGateDb: Double = -68.0
  private static let bandCentersHz: [Double] = [
    55.0, 80.0, 115.0, 165.0,
    240.0, 350.0, 510.0, 750.0,
    1100.0, 1600.0, 2350.0, 3450.0,
    5100.0, 7500.0, 11000.0, 14500.0,
  ]
  private static let bandTiltDb: [Double] = [
    0.0, 0.2, 0.4, 0.7,
    1.0, 1.3, 1.6, 1.9,
    2.2, 2.5, 2.8, 3.1,
    3.5, 3.8, 4.2, 4.5,
  ]

  private var envFloorDb: Double = -40.0
  private var envCeilDb: Double = -4.0
  private var envEmaRmsDb: Double = -24.0
  private var envInitialized: Bool = false

  private var methodChannel: FlutterMethodChannel?
  private var eventChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?

  private let analysisQueue = DispatchQueue(
    label: "com.pulsar.kikite.visualizer.fft",
    qos: .userInteractive
  )
  private var timer: DispatchSourceTimer?
  private var fftSetup: FFTSetup?
  private var hannWindow = [Float](repeating: 0, count: fftSize)
  private var scratchSamples = [Float](repeating: 0, count: fftSize)
  private var windowedSamples = [Float](repeating: 0, count: fftSize)
  private var realBuf = [Float](repeating: 0, count: fftSize / 2)
  private var imagBuf = [Float](repeating: 0, count: fftSize / 2)
  private var mags = [Float](repeating: 0, count: fftSize / 2)

  fileprivate let ringBuffer = VisualizerRingBuffer(capacity: 2048)
  private weak var lastObservedPlayer: AVPlayer?
  private weak var lastObservedItem: AVPlayerItem?
  private var currentItemObservation: NSKeyValueObservation?
  private var enabled = false
  private var swizzled = false

  private override init() {
    super.init()
    fftSetup = vDSP_create_fftsetup(Self.log2n, FFTRadix(kFFTRadix2))
    vDSP_hann_window(&hannWindow, vDSP_Length(Self.fftSize), Int32(vDSP_HANN_NORM))
  }

  deinit {
    currentItemObservation?.invalidate()
    currentItemObservation = nil
    stop()
    if let setup = fftSetup {
      vDSP_destroy_fftsetup(setup)
      fftSetup = nil
    }
  }

  func register(with messenger: FlutterBinaryMessenger) {
    installPlayerSwizzleIfNeeded()

    let method = FlutterMethodChannel(
      name: Self.ctrlChannelName,
      binaryMessenger: messenger
    )
    method.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      switch call.method {
      case "start":
        self.start()
        result(true)
      case "pause":
        self.pause()
        result(true)
      case "stop":
        self.stop()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    methodChannel = method

    let events = FlutterEventChannel(
      name: Self.eventChannelName,
      binaryMessenger: messenger
    )
    events.setStreamHandler(self)
    eventChannel = events
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    return nil
  }

  private func start() {
    enabled = true
    ringBuffer.setEnabled(true)
    installPlayerSwizzleIfNeeded()
    if let queuePlayer = lastObservedPlayer as? AVQueuePlayer {
      for item in queuePlayer.items() {
        attachTapIfSafe(to: item)
      }
    }
    if let item = lastObservedPlayer?.currentItem ?? lastObservedItem {
      attachTapIfSafe(to: item)
    }
    startTimerIfNeeded()
  }

  private func pause() {
    enabled = false
    ringBuffer.setEnabled(false)
    ringBuffer.reset()
    stopTimer()
  }

  private func stop() {
    enabled = false
    ringBuffer.setEnabled(false)
    ringBuffer.reset()
    envInitialized = false
    envFloorDb = -40.0
    envCeilDb = -4.0
    envEmaRmsDb = -24.0
    stopTimer()
  }

  private func installPlayerSwizzleIfNeeded() {
    guard !swizzled else { return }
    swizzled = true
    AVPlayer.kikiteInstallVisualizerSwizzle()
    AVQueuePlayer.kikiteInstallQueueVisualizerSwizzle()
  }

  private func observePlayerIfNeeded(_ player: AVPlayer) {
    guard lastObservedPlayer !== player else { return }
    currentItemObservation?.invalidate()
    lastObservedPlayer = player
    currentItemObservation = player.observe(\.currentItem, options: [.new]) { [weak self] _, change in
      let newItem = change.newValue ?? nil
      DispatchQueue.main.async {
        self?.handleCurrentItemUpdate(newItem)
      }
    }
  }

  private func handleCurrentItemUpdate(_ item: AVPlayerItem?) {
    lastObservedItem = item
    guard enabled, let item = item else { return }
    attachTapIfSafe(to: item)
  }

  fileprivate func onPlayerItemChanged(_ item: AVPlayerItem?, player: AVPlayer) {
    let work = { [weak self, weak item, weak player] in
      guard let self = self else { return }
      if let player = player {
        self.observePlayerIfNeeded(player)
      }
      self.handleCurrentItemUpdate(item)
    }
    if Thread.isMainThread {
      work()
    } else {
      DispatchQueue.main.async(execute: work)
    }
  }

  fileprivate func onQueuePlayerInserted(_ item: AVPlayerItem, player: AVQueuePlayer) {
    let work = { [weak self, weak item, weak player] in
      guard let self = self else { return }
      if let player = player {
        self.observePlayerIfNeeded(player)
        if let current = player.currentItem {
          self.lastObservedItem = current
        }
      }
      if let item = item {
        if self.lastObservedItem == nil {
          self.lastObservedItem = item
        }
        if self.enabled {
          self.attachTapIfSafe(to: item)
        }
      }
    }
    if Thread.isMainThread {
      work()
    } else {
      DispatchQueue.main.async(execute: work)
    }
  }

  private func attachTapIfSafe(to item: AVPlayerItem) {
    // Never overwrite an existing audioMix.
    guard item.audioMix == nil else { return }

    let asset = item.asset
    // Skip HLS / streaming playlists and protected content gracefully.
    if let urlAsset = asset as? AVURLAsset {
      let ext = urlAsset.url.pathExtension.lowercased()
      if ext == "m3u8" || ext == "m3u" {
        return
      }
    }
    if asset.hasProtectedContent {
      return
    }

    asset.loadValuesAsynchronously(forKeys: ["tracks"]) { [weak self, weak item] in
      guard let self = self, let item = item, self.enabled else { return }
      var err: NSError?
      let status = asset.statusOfValue(forKey: "tracks", error: &err)
      guard status == .loaded, err == nil else { return }
      let audioTracks = asset.tracks(withMediaType: .audio)
      guard let track = audioTracks.first, track.isPlayable else { return }

      DispatchQueue.main.async { [weak self, weak item] in
        guard let self = self, let item = item, self.enabled, item.audioMix == nil else {
          return
        }
        guard let tap = self.createProcessingTap() else { return }
        let params = AVMutableAudioMixInputParameters(track: track)
        params.audioTapProcessor = tap
        let mix = AVMutableAudioMix()
        mix.inputParameters = [params]
        item.audioMix = mix
      }
    }
  }

  private func createProcessingTap() -> MTAudioProcessingTap? {
    let context = VisualizerTapContext(ringBuffer: ringBuffer)
    let retainedContext = Unmanaged.passRetained(context)
    var callbacks = MTAudioProcessingTapCallbacks(
      version: kMTAudioProcessingTapCallbacksVersion_0,
      clientInfo: retainedContext.toOpaque(),
      init: { _, clientInfo, tapStorageOut in
        tapStorageOut.pointee = clientInfo
      },
      finalize: { tap in
        let storage = MTAudioProcessingTapGetStorage(tap)
        Unmanaged<VisualizerTapContext>.fromOpaque(storage).release()
      },
      prepare: { tap, _, processingFormat in
        let storage = MTAudioProcessingTapGetStorage(tap)
        let ctx = Unmanaged<VisualizerTapContext>.fromOpaque(storage).takeUnretainedValue()
        let asbd = processingFormat.pointee
        ctx.sampleRate = asbd.mSampleRate > 0 ? Float(asbd.mSampleRate) : 44100.0
        ctx.isFloat = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        ctx.isNonInterleaved = (asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved) != 0
        ctx.channels = max(1, Int(asbd.mChannelsPerFrame))
        ctx.ringBuffer.setSampleRate(ctx.sampleRate)
      },
      unprepare: nil,
      process: { tap, numberFrames, _, bufferListInOut, numberFramesOut, flagsOut in
        let status = MTAudioProcessingTapGetSourceAudio(
          tap,
          numberFrames,
          bufferListInOut,
          flagsOut,
          nil,
          numberFramesOut
        )
        guard status == noErr else { return }
        let frames = Int(numberFramesOut.pointee)
        guard frames > 0 else { return }

        let storage = MTAudioProcessingTapGetStorage(tap)
        let ctx = Unmanaged<VisualizerTapContext>.fromOpaque(storage).takeUnretainedValue()
        guard ctx.isFloat else { return }

        let abl = UnsafeMutableAudioBufferListPointer(bufferListInOut)
        guard !abl.isEmpty else { return }
        ctx.ringBuffer.pushAudioBuffers(
          abl,
          frameCount: frames,
          channels: ctx.channels,
          nonInterleaved: ctx.isNonInterleaved
        )
      }
    )

    var tapOut: MTAudioProcessingTap?
    let osStatus = MTAudioProcessingTapCreate(
      kCFAllocatorDefault,
      &callbacks,
      kMTAudioProcessingTapCreationFlag_PreEffects,
      &tapOut
    )
    guard osStatus == noErr, let created = tapOut else {
      retainedContext.release()
      return nil
    }
    return created
  }

  private func startTimerIfNeeded() {
    guard timer == nil else { return }
    let t = DispatchSource.makeTimerSource(queue: analysisQueue)
    t.schedule(deadline: .now() + .milliseconds(16), repeating: .milliseconds(16), leeway: .milliseconds(2))
    t.setEventHandler { [weak self] in
      self?.emitFftBands()
    }
    t.resume()
    timer = t
  }

  private func stopTimer() {
    timer?.cancel()
    timer = nil
  }

  private func emitFftBands() {
    guard enabled, let setup = fftSetup else { return }
    let sampleRate = ringBuffer.readLatest(into: &scratchSamples, count: Self.fftSize)
    guard sampleRate > 0 else { return }

    // True time-domain RMS and Peak from raw PCM samples.
    var waveRmsF: Float = 0.0
    var wavePeakF: Float = 0.0
    vDSP_rmsqv(scratchSamples, 1, &waveRmsF, vDSP_Length(Self.fftSize))
    vDSP_maxmgv(scratchSamples, 1, &wavePeakF, vDSP_Length(Self.fftSize))
    if waveRmsF < 1e-4 && wavePeakF < 2e-4 {
      envFloorDb += (-45.0 - envFloorDb) * 0.08
      envCeilDb += (-12.0 - envCeilDb) * 0.08
      envEmaRmsDb += (-55.0 - envEmaRmsDb) * 0.15
      let zeros = [Double](repeating: 0.0, count: Self.bandCount)
      DispatchQueue.main.async { [weak self] in
        guard let self = self, self.enabled else { return }
        self.eventSink?(zeros)
      }
      return
    }
    let trueRmsDb = 20.0 * log10(max(Double(waveRmsF), 1e-6))
    let truePeakDb = 20.0 * log10(max(Double(wavePeakF), 1e-6))

    // Apply Hann window into a separate output buffer to avoid Swift exclusivity trap.
    vDSP_vmul(scratchSamples, 1, hannWindow, 1, &windowedSamples, 1, vDSP_Length(Self.fftSize))

    let halfN = Self.fftSize / 2
    realBuf.withUnsafeMutableBufferPointer { realPtr in
      imagBuf.withUnsafeMutableBufferPointer { imagPtr in
        guard let rp = realPtr.baseAddress, let ip = imagPtr.baseAddress else { return }
        var splitComplex = DSPSplitComplex(realp: rp, imagp: ip)
        windowedSamples.withUnsafeBytes { rawBytes in
          let complexPtr = rawBytes.bindMemory(to: DSPComplex.self)
          if let base = complexPtr.baseAddress {
            vDSP_ctoz(base, 2, &splitComplex, 1, vDSP_Length(halfN))
          }
        }
        vDSP_fft_zrip(setup, &splitComplex, 1, Self.log2n, FFTDirection(FFT_FORWARD))
        vDSP_zvmags(&splitComplex, 1, &mags, 1, vDSP_Length(halfN))
      }
    }

    let nyquist = Double(sampleRate) * 0.5
    let binHz = nyquist / Double(halfN)
    // vDSP_fft_zrip scales forward output by 2x, so |X_vdsp|^2 = 4*|X_dft|^2.
    // One-sided Parseval power: P_k = mags[k] / (2 * N^2 * hannEnergyGain).
    let powerScale = 1.0 / (2.0 * Double(Self.fftSize * Self.fftSize) * Self.hannEnergyGain)
    let maxBinDouble = Double(halfN - 1)

    var rawBandDb = [Double?](repeating: nil, count: Self.rawBandCount)
    var rawBandCrest = [Double](repeating: 0.0, count: Self.rawBandCount)
    var maxBandDb = -120.0
    var sumBandDb = 0.0
    var activeBands = 0

    for b in 0..<Self.rawBandCount {
      let fCenter = min(Self.bandCentersHz[b], nyquist * 0.96)
      let fLo = b == 0
        ? fCenter * 0.68
        : sqrt(Self.bandCentersHz[b - 1] * Self.bandCentersHz[b])
      let fHi = b == Self.rawBandCount - 1
        ? min(nyquist * 0.98, fCenter * 1.32)
        : sqrt(Self.bandCentersHz[b] * Self.bandCentersHz[b + 1])

      let binCenter = min(max(fCenter / binHz, 1.0), maxBinDouble)
      let binLo = min(max(fLo / binHz, 1.0), binCenter)
      let binHi = min(max(fHi / binHz, binCenter), maxBinDouble)

      let leftSpan = max(binCenter - binLo, 1.0)
      let rightSpan = max(binHi - binCenter, 1.0)
      let kLo = max(1, min(halfN - 1, Int(floor(binCenter - leftSpan))))
      let kHi = max(kLo, min(halfN - 1, Int(ceil(binCenter + rightSpan))))

      var weightedPowerSum = 0.0
      var weightSum = 0.0
      var maxBinPower = 0.0
      for k in kLo...kHi {
        let dist = Double(k) - binCenter
        let w = dist < 0.0 ? (1.0 + dist / leftSpan) : (1.0 - dist / rightSpan)
        if w <= 0.0 { continue }
        let p = max(0.0, Double(mags[k]) * powerScale)
        weightedPowerSum += w * p
        weightSum += w
        let wp = w * p
        if wp > maxBinPower { maxBinPower = wp }
      }
      if weightSum <= 0.0 { continue }

      let bandWidthBins = max(0.5, binHi - binLo)
      let bandPower = (weightedPowerSum / weightSum) * bandWidthBins
      let bandPeakPower = max(bandPower, maxBinPower * 1.5)
      if bandPower <= 1e-12 && bandPeakPower <= 1e-12 { continue }

      let rmsDb = 10.0 * log10(max(bandPower, 1e-12))
      let peakDb = 10.0 * log10(max(bandPeakPower, 1e-12))
      if rmsDb <= Self.silenceRmsGateDb && peakDb <= Self.silencePeakGateDb {
        continue
      }

      let blendedDb = rmsDb * 0.78 + peakDb * 0.22 + Self.bandTiltDb[b]
      rawBandDb[b] = blendedDb
      rawBandCrest[b] = min(max((peakDb - rmsDb - 3.0) / 14.0, 0.0), 1.0)
      if blendedDb > maxBandDb { maxBandDb = blendedDb }
      sumBandDb += blendedDb
      activeBands += 1
    }

    var bands = [Double](repeating: 0.0, count: Self.bandCount)
    if activeBands > 0 {
      let avgBandDb = sumBandDb / Double(activeBands)
      let refPeak = maxBandDb
      if !envInitialized {
        envInitialized = true
        envEmaRmsDb = avgBandDb
        envFloorDb = max(-55.0, avgBandDb - 14.0)
        envCeilDb = min(0.0, max(refPeak, avgBandDb + 6.0))
      }
      let deltaDb = avgBandDb - envEmaRmsDb
      let onset = min(max(deltaDb / 4.5, 0.0), 1.0)
      envEmaRmsDb += deltaDb * (deltaDb > 0.0 ? 0.28 : 0.14)
      let targetFloor = max(-55.0, avgBandDb - 11.0)
      envFloorDb += (targetFloor - envFloorDb) * (targetFloor < envFloorDb ? 0.25 : 0.035)
      let targetCeil = min(0.0, max(refPeak, avgBandDb + 4.0))
      envCeilDb += (targetCeil - envCeilDb) * (targetCeil > envCeilDb ? 0.45 : 0.025)
      if envCeilDb - envFloorDb < 10.0 {
        envFloorDb = max(-58.0, envCeilDb - 10.0)
      }

      let ceilDb = max(-28.0, max(envCeilDb, maxBandDb + 0.5))
      let loudnessFactor = min(max((maxBandDb + 50.0) / 36.0, 0.0), 1.0)
      let agcFloor = min(max(ceilDb - 24.0, -62.0), -26.0)
      let floorDb = min(max(-68.0 + (agcFloor - (-68.0)) * (0.35 + 0.65 * loudnessFactor), -68.0), -26.0)
      let span = max(18.0, ceilDb - floorDb)

      var rawLevels = [Double](repeating: 0.0, count: Self.rawBandCount)
      for b in 0..<Self.rawBandCount {
        guard let db = rawBandDb[b] else { continue }
        let norm = min(max((db - floorDb) / span, 0.0), 1.0)
        let curved = pow(norm, 1.35)
        let transientBoost = rawBandCrest[b] * 0.08 + onset * (b <= 3 ? 0.09 : 0.03)
        rawLevels[b] = min(max(curved + transientBoost * norm, 0.0), 1.0)
      }

      for i in 0..<Self.bandCount {
        let norm = Double(i) / Double(Self.bandCount - 1)
        let pos = norm * Double(Self.rawBandCount - 1)
        let idx = max(0, min(Self.rawBandCount - 1, Int(pos)))
        let t = pos - Double(idx)
        let p0 = rawLevels[max(0, min(Self.rawBandCount - 1, idx - 1))]
        let p1 = rawLevels[idx]
        let p2 = rawLevels[max(0, min(Self.rawBandCount - 1, idx + 1))]
        let p3 = rawLevels[max(0, min(Self.rawBandCount - 1, idx + 2))]
        let t2 = t * t
        let t3 = t2 * t
        let interp = 0.5 * (
          (2.0 * p1)
            + (-p0 + p2) * t
            + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
            + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
        )
        bands[i] = min(max(interp, 0.0), 1.0)
      }
    }

    DispatchQueue.main.async { [weak self] in
      guard let self = self, self.enabled else { return }
      self.eventSink?(bands)
    }
  }
}

private final class VisualizerTapContext {
  let ringBuffer: VisualizerRingBuffer
  var sampleRate: Float = 44100.0
  var isFloat: Bool = true
  var isNonInterleaved: Bool = true
  var channels: Int = 2

  init(ringBuffer: VisualizerRingBuffer) {
    self.ringBuffer = ringBuffer
  }
}

/// Realtime-safe PCM ring buffer: the audio render thread uses `os_unfair_lock_trylock`
/// so it never blocks if the analysis thread is reading.
private final class VisualizerRingBuffer {
  private let capacity: Int
  private let mask: Int
  private var buffer: [Float]
  private var writeHead: Int = 0
  private var hasData: Bool = false
  private var sampleRate: Float = 44100.0
  private var enabledFlag: Bool = false
  private let lock: UnsafeMutablePointer<os_unfair_lock>

  init(capacity: Int) {
    self.capacity = capacity
    self.mask = capacity - 1
    self.buffer = [Float](repeating: 0.0, count: capacity)
    self.lock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
    self.lock.initialize(to: os_unfair_lock())
  }

  deinit {
    lock.deinitialize(count: 1)
    lock.deallocate()
  }

  func setEnabled(_ value: Bool) {
    os_unfair_lock_lock(lock)
    enabledFlag = value
    os_unfair_lock_unlock(lock)
  }

  func setSampleRate(_ rate: Float) {
    os_unfair_lock_lock(lock)
    sampleRate = rate > 0 ? rate : 44100.0
    os_unfair_lock_unlock(lock)
  }

  func reset() {
    os_unfair_lock_lock(lock)
    writeHead = 0
    hasData = false
    for i in 0..<capacity {
      buffer[i] = 0.0
    }
    os_unfair_lock_unlock(lock)
  }

  func pushAudioBuffers(
    _ abl: UnsafeMutableAudioBufferListPointer,
    frameCount: Int,
    channels: Int,
    nonInterleaved: Bool
  ) {
    guard os_unfair_lock_trylock(lock) else { return }
    defer { os_unfair_lock_unlock(lock) }
    guard enabledFlag else { return }

    if nonInterleaved {
      let bufCount = abl.count
      guard bufCount >= 1, let ch0Raw = abl[0].mData else { return }
      let ch0 = ch0Raw.assumingMemoryBound(to: Float.self)
      if bufCount >= 2, let ch1Raw = abl[1].mData {
        let ch1 = ch1Raw.assumingMemoryBound(to: Float.self)
        for i in 0..<frameCount {
          buffer[writeHead] = (ch0[i] + ch1[i]) * 0.5
          writeHead = (writeHead + 1) & mask
        }
      } else {
        for i in 0..<frameCount {
          buffer[writeHead] = ch0[i]
          writeHead = (writeHead + 1) & mask
        }
      }
    } else {
      guard let raw = abl[0].mData else { return }
      let ptr = raw.assumingMemoryBound(to: Float.self)
      let stride = max(1, channels)
      for i in 0..<frameCount {
        let base = i * stride
        let sample = stride >= 2 ? (ptr[base] + ptr[base + 1]) * 0.5 : ptr[base]
        buffer[writeHead] = sample
        writeHead = (writeHead + 1) & mask
      }
    }
    hasData = true
  }

  func readLatest(into dest: inout [Float], count: Int) -> Float {
    os_unfair_lock_lock(lock)
    defer { os_unfair_lock_unlock(lock) }
    guard hasData else { return 0 }
    let start = (writeHead - count) & mask
    for i in 0..<count {
      dest[i] = buffer[(start + i) & mask]
    }
    return sampleRate
  }
}

private extension AVPlayer {
  static func kikiteInstallVisualizerSwizzle() {
    let originalSelector = #selector(AVPlayer.replaceCurrentItem(with:))
    let swizzledSelector = #selector(AVPlayer.kikite_replaceCurrentItem(with:))
    guard
      let originalMethod = class_getInstanceMethod(AVPlayer.self, originalSelector),
      let swizzledMethod = class_getInstanceMethod(AVPlayer.self, swizzledSelector)
    else {
      return
    }
    method_exchangeImplementations(originalMethod, swizzledMethod)
  }

  @objc func kikite_replaceCurrentItem(with item: AVPlayerItem?) {
    // Calls original replaceCurrentItem(with:) after swizzle.
    self.kikite_replaceCurrentItem(with: item)
    VisualizerPlugin.shared.onPlayerItemChanged(item, player: self)
  }
}

private extension AVQueuePlayer {
  static func kikiteInstallQueueVisualizerSwizzle() {
    let originalSelector = #selector(AVQueuePlayer.insert(_:after:))
    let swizzledSelector = #selector(AVQueuePlayer.kikite_insert(_:after:))
    guard
      let originalMethod = class_getInstanceMethod(AVQueuePlayer.self, originalSelector),
      let swizzledMethod = class_getInstanceMethod(AVQueuePlayer.self, swizzledSelector)
    else {
      return
    }
    method_exchangeImplementations(originalMethod, swizzledMethod)
  }

  @objc func kikite_insert(_ item: AVPlayerItem, after afterItem: AVPlayerItem?) {
    // Calls original insert(_:after:) after swizzle.
    self.kikite_insert(item, after: afterItem)
    VisualizerPlugin.shared.onQueuePlayerInserted(item, player: self)
  }
}
