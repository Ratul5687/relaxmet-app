import 'package:flutter/foundation.dart';

import 'voice_call_controller.dart' show VoiceSpeech, DeviceVoiceSpeech;

/// Google-keyboard style dictation for the chat composer.
///
/// Speech is recognised on the device with a Bangla locale when the app is in
/// Bangla (falling back to English locales otherwise), and the text is handed
/// back to the caller so it can be edited before sending. It never sends a
/// message by itself.
class ChatDictation extends ChangeNotifier {
  ChatDictation({VoiceSpeech? speech}) : _speech = speech ?? DeviceVoiceSpeech();

  final VoiceSpeech _speech;

  bool _ready = false;
  bool _listening = false;
  String _partial = '';
  String? _error;
  String _locale = '';
  String _delivered = '';
  void Function(String text)? _onText;

  bool get isListening => _listening;
  String get partial => _partial;
  String? get error => _error;
  String get locale => _locale;

  static const _bnLocales = <String>['bn-BD', 'bn-IN', 'bn'];
  static const _enLocales = <String>['en-US', 'en-GB', 'en'];

  Future<String> _pickLocale(bool bengali) async {
    final preferred = bengali ? _bnLocales : _enLocales;
    try {
      final available = await _speech.locales();
      for (final candidate in preferred) {
        for (final locale in available) {
          if (locale.toLowerCase().replaceAll('_', '-') ==
              candidate.toLowerCase()) {
            return locale;
          }
        }
      }
      final prefix = bengali ? 'bn' : 'en';
      for (final locale in available) {
        if (locale.toLowerCase().startsWith(prefix)) return locale;
      }
    } catch (_) {
      // Locale listing is optional; the system default still works.
    }
    // Bengali devices always recognise Bangla when the app itself is Bangla.
    return bengali ? 'bn-BD' : '';
  }

  /// Starts dictation. [onText] receives the growing transcript so the composer
  /// can show it live inside the editable field.
  Future<bool> start({
    required bool bengali,
    required void Function(String text) onText,
  }) async {
    if (_listening) return true;
    _error = null;
    _partial = '';
    _delivered = '';
    _onText = onText;
    try {
      if (!_ready) {
        _ready = await _speech.initialize(
          onStatus: _handleStatus,
          onError: _handleError,
        );
      }
      if (!_ready) {
        _error = 'micDenied';
        notifyListeners();
        return false;
      }
      _locale = await _pickLocale(bengali);
      _listening = true;
      notifyListeners();
      await _speech.listen(
        onResult: (words, finalResult) {
          final heard = words.trim();
          if (heard.isEmpty) return;
          _partial = heard;
          _onText?.call(heard);
          if (finalResult) {
            _delivered = heard;
            _listening = false;
            notifyListeners();
          } else {
            notifyListeners();
          }
        },
        localeId: _locale.isEmpty ? null : _locale,
      );
      return true;
    } catch (_) {
      _listening = false;
      _error = 'speechUnsupported';
      notifyListeners();
      return false;
    }
  }

  Future<void> stop() async {
    if (!_listening) return;
    _listening = false;
    final heard = _partial.trim();
    if (heard.isNotEmpty && heard != _delivered) {
      _delivered = heard;
      _onText?.call(heard);
    }
    notifyListeners();
    await _speech.cancel();
  }

  void _handleStatus(String status) {
    if (status == 'listening') return;
    if (status != 'done' && status != 'notListening') return;
    if (!_listening) return;
    _listening = false;
    final heard = _partial.trim();
    if (heard.isNotEmpty && heard != _delivered) {
      _delivered = heard;
      _onText?.call(heard);
    }
    notifyListeners();
  }

  void _handleError(String message) {
    final value = message.toLowerCase();
    _listening = false;
    if (value.contains('permission') || value.contains('denied')) {
      _error = 'micDenied';
    } else if (value.contains('network') || value.contains('server')) {
      _error = 'unavailable';
    } else if (_partial.trim().isEmpty) {
      _error = 'noSpeech';
    }
    notifyListeners();
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }
}
