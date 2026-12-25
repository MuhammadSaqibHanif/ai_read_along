/// What the voice does when the user leaves the app or locks the phone.
/// See `AiReadAlong.whenInBackground`.
enum ReadAlongBackground {
  /// The package does nothing, so the voice reads on if the phone allows it.
  ///
  /// iOS allows it only if your app has the background mode "Audio". From
  /// Android 17, your app needs a foreground service.
  keepReading,

  /// The voice pauses. It stays paused until you call `resume`.
  pause,

  /// The voice stops.
  stop,
}
