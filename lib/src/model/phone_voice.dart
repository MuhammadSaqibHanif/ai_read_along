import '../messages.g.dart' show VoiceGender;

/// One voice of the phone.
class PhoneVoice {
  /// Creates a voice.
  const PhoneVoice({
    required this.id,
    required this.name,
    required this.languageTag,
    required this.quality,
    required this.needsInternet,
    required this.isInstalled,
    this.gender,
  });

  /// The name that the phone uses inside, for example `ur-pk-x-urb-local`.
  final String id;

  /// A name for people, for example `Samantha`. On Android it is the same as
  /// [id], because Android has no better name.
  final String name;

  /// The language, for example `ur-PK`.
  final String languageTag;

  /// From 100 (very low) to 500 (very high). Normal is 300.
  final int quality;

  /// True if the text goes to a server of the phone's speech engine.
  /// Such a voice does not work offline.
  final bool needsInternet;

  /// False if the user must download the voice first. Always true on iOS.
  final bool isInstalled;

  /// Male or female, or null if nobody knows.
  ///
  /// Apple tells it. Android does not, so the package knows it only for the
  /// voices that we have listened to.
  final VoiceGender? gender;

  @override
  String toString() => 'PhoneVoice($id, $languageTag, quality: $quality, '
      'needsInternet: $needsInternet, isInstalled: $isInstalled, gender: ${gender?.name})';
}
