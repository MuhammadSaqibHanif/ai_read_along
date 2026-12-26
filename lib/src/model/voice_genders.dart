import '../messages.g.dart' show VoiceGender;
import 'phone_voice.dart';

// Android does not tell if a voice is male or female. So we listened to the
// voices of Google's speech engine on a real phone. Only add a voice after you
// have heard it: for some apps, a wrong answer is worse than no answer.
const _heard = {
  // Arabic
  'ar-xa-x-arc': VoiceGender.female,
  'ar-xa-x-ard': VoiceGender.male,
  'ar-xa-x-are': VoiceGender.male,
  'ar-xa-x-arz': VoiceGender.female,
  // Urdu
  'ur-in-x-urb': VoiceGender.male,
  'ur-in-x-urc': VoiceGender.female,
  'ur-pk-x-cfn': VoiceGender.female,
  // American English
  'en-us-x-iob': VoiceGender.female,
  'en-us-x-iog': VoiceGender.female,
  'en-us-x-iol': VoiceGender.male,
  'en-us-x-iom': VoiceGender.male,
  'en-us-x-sfg': VoiceGender.female,
  'en-us-x-tpc': VoiceGender.female,
  'en-us-x-tpd': VoiceGender.male,
  'en-us-x-tpf': VoiceGender.female,
};

// Each speaker has two voices: one on the phone and one online.
final _place = RegExp(r'-(local|network)$');

/// The gender of a voice of Google's speech engine, or null.
VoiceGender? genderOfGoogleVoice(String id) =>
    _heard[id.replaceFirst(_place, '')];

/// Finds the best voice in [all] for [languageTag] and [gender], or null.
PhoneVoice? findVoice(
  List<PhoneVoice> all, {
  required String languageTag,
  required VoiceGender gender,
}) {
  final tag = languageTag.toLowerCase();
  final language = tag.split('-').first;
  bool isHere(PhoneVoice v) => v.languageTag.toLowerCase() == tag;
  final good = [
    for (final v in all)
      if (v.isInstalled &&
          v.gender == gender &&
          v.languageTag.toLowerCase().split('-').first == language &&
          // The voice for Hong Kong speaks Cantonese, not Mandarin.
          (language != 'zh' || isHere(v)))
        v,
  ]..sort((a, b) {
      // An American text needs an American voice, if there is one.
      final country = (isHere(a) ? 0 : 1) - (isHere(b) ? 0 : 1);
      if (country != 0) return country;
      final fun = (_isForFun(a) ? 1 : 0) - (_isForFun(b) ? 1 : 0);
      if (fun != 0) return fun;
      final internet = (a.needsInternet ? 1 : 0) - (b.needsInternet ? 1 : 0);
      if (internet != 0) return internet;
      if (a.quality != b.quality) return b.quality - a.quality;
      return a.id.compareTo(b.id); // always the same voice
    });
  return good.isEmpty ? null : good.first;
}

// iPhones also have robot voices and joke voices, for example "Bells".
bool _isForFun(PhoneVoice voice) =>
    voice.id.startsWith('com.apple.eloquence.') ||
    voice.id.startsWith('com.apple.speech.synthesis.voice.');
