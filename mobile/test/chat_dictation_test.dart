import 'package:flutter_test/flutter_test.dart';
import 'package:monerbondhu_wellness/data/chat_dictation.dart';
import 'package:monerbondhu_wellness/data/voice_call_controller.dart';

class _FakeSpeech implements VoiceSpeech {
  _FakeSpeech(this.localeIds);

  final List<String> localeIds;
  void Function(String words, bool finalResult)? _results;
  void Function(String status)? _status;
  bool initialized = false;
  int listenCalls = 0;
  String? usedLocale;
  String? lastError;

  @override
  Future<bool> initialize({
    required void Function(String status) onStatus,
    required void Function(String errorMessage) onError,
  }) async {
    _status = onStatus;
    initialized = true;
    return true;
  }

  @override
  Future<List<String>> locales() async => localeIds;

  @override
  Future<void> listen({
    required void Function(String words, bool finalResult) onResult,
    String? localeId,
  }) async {
    listenCalls++;
    usedLocale = localeId;
    _results = onResult;
    _status?.call('listening');
  }

  @override
  Future<void> cancel() async {}

  void say(String words, {bool finalResult = true}) =>
      _results?.call(words, finalResult);

  void finish() => _status?.call('done');
}

void main() {
  test('Bangla dictation uses a Bengali locale and returns Unicode text', () async {
    final speech = _FakeSpeech(<String>['en_US', 'bn_BD', 'bn_IN']);
    final dictation = ChatDictation(speech: speech);
    addTearDown(dictation.dispose);

    final received = <String>[];
    final started = await dictation.start(
      bengali: true,
      onText: received.add,
    );
    expect(started, isTrue);
    expect(dictation.locale, 'bn_BD');
    expect(speech.usedLocale, 'bn_BD');

    const spoken = 'আমার অনেক চাপ লাগছে, আমি কী করতে পারি?';
    speech.say(spoken);
    expect(dictation.partial, spoken);
    expect(received.last, spoken);
    expect(dictation.isListening, isFalse);

    // Finalising twice must not duplicate the sentence.
    speech.finish();
    expect(received.where((text) => text == spoken).length, 1);
  });

  test('English dictation prefers an English locale', () async {
    final speech = _FakeSpeech(<String>['bn_BD', 'en_US']);
    final dictation = ChatDictation(speech: speech);
    addTearDown(dictation.dispose);

    final received = <String>[];
    await dictation.start(bengali: false, onText: received.add);
    expect(dictation.locale, 'en_US');

    speech.say('I feel overwhelmed today');
    expect(received.last, 'I feel overwhelmed today');
  });

  test('Bengali is requested even when the device lists no locales', () async {
    final speech = _FakeSpeech(const <String>[]);
    final dictation = ChatDictation(speech: speech);
    addTearDown(dictation.dispose);

    await dictation.start(bengali: true, onText: (_) {});
    expect(dictation.locale, 'bn-BD');
  });

  test('stopping dictation keeps what was already spoken', () async {
    final speech = _FakeSpeech(<String>['bn_BD']);
    final dictation = ChatDictation(speech: speech);
    addTearDown(dictation.dispose);

    final received = <String>[];
    await dictation.start(bengali: true, onText: received.add);
    speech.say('আজ আমার মন', finalResult: false);
    expect(dictation.isListening, isTrue);

    await dictation.stop();
    expect(dictation.isListening, isFalse);
    expect(received.last, 'আজ আমার মন');
  });
}
