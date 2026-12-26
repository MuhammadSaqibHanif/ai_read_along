import AVFoundation

// All sound of one app shares one "audio session" on iOS.
// We borrow it before reading, and give it back at the end.
// Everything here runs on the queue of the plugin. Only onLost and onBack are
// called on the main thread.
final class SoundSession: NSObject {
  // Something else needs the sound, for example a phone call.
  var onLost: () -> Void = {}
  // It is over, and iOS says that we may go on.
  var onBack: () -> Void = {}

  private let queue: DispatchQueue
  private let session = AVAudioSession.sharedInstance()
  // What we asked iOS for. nil = we do not have the sound now.
  private var mode: ReadAlongAudioMode?
  // The settings that the app had before us.
  private var appSettings:
    (
      category: AVAudioSession.Category, mode: AVAudioSession.Mode,
      options: AVAudioSession.CategoryOptions
    )?
  // Changes on every take and release, so a late give back can see it is old.
  private var turn = 0

  init(queue: DispatchQueue) {
    self.queue = queue
    super.init()
    NotificationCenter.default.addObserver(
      self, selector: #selector(interrupted(_:)),
      name: AVAudioSession.interruptionNotification, object: session)
  }

  // False = we cannot read now, because of a phone call.
  func take(_ newMode: ReadAlongAudioMode) -> Bool {
    turn += 1
    if mode == newMode { return true }
    if newMode == .manual {
      giveBack()
      return true
    }
    if appSettings == nil {
      appSettings = (session.category, session.mode, session.categoryOptions)
    }
    do {
      // .playback = the voice also plays when the phone is in silent mode.
      try session.setCategory(.playback, mode: .spokenAudio, options: options(newMode))
      try session.setActive(true)
      mode = newMode
      return true
    } catch {
      // During a phone call iOS answers "insufficient priority".
      // After other errors we still try to read.
      return (error as NSError).code
        != AVAudioSession.ErrorCode.insufficientPriority.rawValue
    }
  }

  private func options(_ mode: ReadAlongAudioMode) -> AVAudioSession.CategoryOptions {
    switch mode {
    case .duckOthers: return [.duckOthers]
    case .mixWithOthers: return [.mixWithOthers]
    default: return []
    }
  }

  // The voice needs a moment to end, and the app may read the next text at once.
  // So we wait a little before we give the sound back.
  func release() {
    turn += 1
    let myTurn = turn
    queue.asyncAfter(deadline: .now() + 0.5) { [weak self] in
      guard let self = self, self.turn == myTurn else { return }
      self.giveBack()
    }
  }

  func giveBack() {
    let wasActive = mode != nil
    mode = nil
    guard let old = appSettings else { return }
    appSettings = nil
    // The app has changed the settings after us: then the sound is not ours.
    guard session.category == .playback, session.mode == .spokenAudio else { return }
    if wasActive {
      // Tells other apps, for example music, that they can go on.
      try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
    try? session.setCategory(old.category, mode: old.mode, options: old.options)
  }

  @objc private func interrupted(_ notification: Notification) {
    guard let info = notification.userInfo,
      let number = info[AVAudioSessionInterruptionTypeKey] as? UInt,
      let type = AVAudioSession.InterruptionType(rawValue: number)
    else { return }
    let options = AVAudioSession.InterruptionOptions(
      rawValue: info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
    queue.async {
      if type == .began {
        self.mode = nil  // iOS has taken the sound, so we must ask again
        DispatchQueue.main.async { self.onLost() }
      } else if options.contains(.shouldResume) {
        DispatchQueue.main.async { self.onBack() }
      }
    }
  }
}
