/// What the voice does now. See `AiReadAlong.state`.
enum ReadAlongState {
  /// Nothing was read yet, or the reading was stopped.
  idle,

  /// The voice starts soon, or it waits for more text of a stream.
  preparing,

  /// The voice reads.
  speaking,

  /// The reading waits, after `pause` or because of a phone call.
  paused,

  /// The voice has read everything.
  completed,

  /// The voice could not read. `AiReadAlong.error` says why.
  failed;

  /// True while the voice reads or starts to read. Use it to choose between a
  /// play and a pause button.
  bool get isReading => this == preparing || this == speaking;
}
