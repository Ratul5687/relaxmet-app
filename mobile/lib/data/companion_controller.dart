import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'ai_companion_service.dart';
import 'local_store.dart';

enum CompanionAuthor { user, companion }

@immutable
class CompanionMessage {
  const CompanionMessage({
    required this.id,
    required this.author,
    required this.text,
    required this.createdAt,
    this.crisis = false,
    this.offline = false,
  });

  final String id;
  final CompanionAuthor author;
  final String text;
  final DateTime createdAt;

  /// A companion reply that carries emergency guidance.
  final bool crisis;
  final bool offline;

  bool get isUser => author == CompanionAuthor.user;

  Map<String, dynamic> toJson() => {
    'id': id,
    'author': author.name,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'crisis': crisis,
    'offline': offline,
  };

  static CompanionMessage? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final text = value['text'];
    if (id is! String || text is! String || text.isEmpty) return null;
    final author = value['author'] == CompanionAuthor.user.name
        ? CompanionAuthor.user
        : CompanionAuthor.companion;
    return CompanionMessage(
      id: id,
      author: author,
      text: text,
      createdAt:
          DateTime.tryParse(value['createdAt'] as String? ?? '') ??
          DateTime.now(),
      crisis: value['crisis'] == true,
      offline: value['offline'] != false,
    );
  }
}

enum CompanionAvailability {
  offlineOnly,
  checking,
  consentRequired,
  available,
  setupRequired,
  disabled,
  maintenance,
  unavailable,
}

typedef AiCompanionServiceLoader = Future<AiCompanionGateway> Function();

class CompanionController extends ChangeNotifier {
  CompanionController({
    required LocalStore store,
    DateTime Function()? clock,
    AiCompanionGateway? service,
    AiCompanionServiceLoader? serviceLoader,
    Future<bool> Function()? profileResetter,
  }) : _store = store,
       _clock = clock ?? DateTime.now,
       _service = service,
       _serviceLoader = serviceLoader,
       _profileResetter = profileResetter;

  factory CompanionController.preview({
    LocalStore? store,
    DateTime Function()? clock,
  }) {
    final controller = CompanionController(
      store: store ?? MemoryStore(),
      clock: clock,
    );
    controller._isLoading = false;
    return controller;
  }

  static const storageKey = 'companion_messages_v1';
  static const conversationKey = 'companion_conversation_v1';
  static const consentKey = 'ai_cloud_consent_v1';
  static const maxMessages = 200;

  final LocalStore _store;
  final DateTime Function() _clock;
  final AiCompanionServiceLoader? _serviceLoader;
  final Future<bool> Function()? _profileResetter;
  final List<CompanionMessage> _messages = [];
  final List<AiConversationSummary> _conversations = [];

  AiCompanionGateway? _service;
  AiAvailability? _availability;
  CompanionAvailability _status = CompanionAvailability.offlineOnly;
  bool _isLoading = true;
  bool _isSending = false;
  bool _historyLoading = false;
  bool _persistenceFailed = false;
  bool _cloudConsent = false;
  String _conversationId = '';
  String? _lastError;
  String? _recommendedAudioCategory;
  String? _recommendedAudioId;
  int _turn = 0;
  int _sequence = 0;

  bool get isLoading => _isLoading;
  bool get isSending => _isSending;
  bool get isHistoryLoading => _historyLoading;
  bool get persistenceFailed => _persistenceFailed;
  bool get hasRemoteService => _service != null || _serviceLoader != null;

  /// Cloud chat, memory, and voice stay off until the user explicitly agrees.
  bool get cloudConsent => _cloudConsent;
  bool get canUseVoice =>
      _cloudConsent && _availability?.voiceAvailable == true;
  bool get audioRecommendationsEnabled =>
      _availability?.audioRecommendationsEnabled == true;
  int get maxVoiceDurationSeconds =>
      _availability?.maxVoiceDurationSeconds ?? 300;
  String get activeConversationId => _conversationId;
  String? get lastError => _lastError;
  String? get recommendedAudioCategory => _recommendedAudioCategory;

  /// A real published track id resolved by the backend from the live catalog.
  String? get recommendedAudioId => _recommendedAudioId;
  CompanionAvailability get availability => _status;
  AiCompanionGateway? get aiService => _service;
  List<CompanionMessage> get messages => List.unmodifiable(_messages);
  List<AiConversationSummary> get conversations =>
      List.unmodifiable(_conversations);
  bool get isEmpty => _messages.isEmpty;
  bool get hasCrisisWarning => _messages.any((message) => message.crisis);

  Future<void> initialize() async {
    final raw = _store.getString(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _messages
            ..clear()
            ..addAll(
              decoded
                  .map(CompanionMessage.fromJson)
                  .whereType<CompanionMessage>(),
            );
        }
      } catch (_) {
        _messages.clear();
      }
    }
    _conversationId = _store.getString(conversationKey) ?? '';
    _cloudConsent = _store.getString(consentKey) == 'true';
    _isLoading = false;
    notifyListeners();
    if (hasRemoteService) {
      await _resetForNewProfile();
      await refreshAvailability();
    }
  }

  /// Drops the previous local profile's chat when the signed-in profile differs,
  /// so one profile never sees another profile's private cloud conversation.
  Future<void> _resetForNewProfile() async {
    final resetter = _profileResetter;
    if (resetter == null) return;
    try {
      if (!await resetter()) return;
      _messages.clear();
      _conversationId = '';
      _recommendedAudioId = null;
      _recommendedAudioCategory = null;
      await _persist();
      notifyListeners();
    } catch (_) {
      // Never block the companion on a local identity check.
    }
  }

  Future<AiCompanionGateway?> _ensureService() async {
    final existing = _service;
    if (existing != null) return existing;
    final loader = _serviceLoader;
    if (loader == null) return null;
    _service = await loader();
    return _service;
  }

  Future<void> refreshAvailability() async {
    if (!hasRemoteService) return;
    _status = CompanionAvailability.checking;
    _lastError = null;
    notifyListeners();
    try {
      final service = await _ensureService();
      final value = await service!.getAvailability();
      _availability = value;
      _status = _statusFor(value);
      await _loadConversationList();
    } on AiCompanionFailure catch (failure) {
      _status = switch (failure.kind) {
        AiFailureKind.setupRequired => CompanionAvailability.setupRequired,
        AiFailureKind.disabled => CompanionAvailability.disabled,
        AiFailureKind.maintenance => CompanionAvailability.maintenance,
        _ => CompanionAvailability.unavailable,
      };
      _lastError = failure.detail;
    } catch (_) {
      _status = CompanionAvailability.unavailable;
    }
    notifyListeners();
  }

  CompanionAvailability _statusFor(AiAvailability value) {
    if (value.maintenanceMode) return CompanionAvailability.maintenance;
    if (!value.configured) return CompanionAvailability.setupRequired;
    if (!value.textAvailable) return CompanionAvailability.disabled;
    return _cloudConsent
        ? CompanionAvailability.available
        : CompanionAvailability.consentRequired;
  }

  /// Grants consent for cloud replies, private message history, and memory.
  Future<void> grantCloudConsent() async {
    _cloudConsent = true;
    try {
      await _store.setString(consentKey, 'true');
    } catch (_) {
      // Consent still applies to this session; the prompt returns next launch.
    }
    final value = _availability;
    _status = value == null
        ? CompanionAvailability.checking
        : _statusFor(value);
    notifyListeners();
    if (value == null) await refreshAvailability();
  }

  /// Revokes consent. Existing cloud history is untouched but no longer used.
  Future<void> revokeCloudConsent() async {
    _cloudConsent = false;
    try {
      await _store.remove(consentKey);
    } catch (_) {
      // The in-session revocation is still enforced.
    }
    if (_status == CompanionAvailability.available) {
      _status = CompanionAvailability.consentRequired;
    }
    notifyListeners();
  }

  Future<void> refreshHistory() async {
    try {
      await _ensureService();
      await _loadConversationList();
    } on AiCompanionFailure catch (failure) {
      _lastError = failure.detail;
      _historyLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadConversationList() async {
    final service = _service;
    if (service == null) return;
    _historyLoading = true;
    notifyListeners();
    try {
      final items = await service.listConversations();
      _conversations
        ..clear()
        ..addAll(items);
    } on AiCompanionFailure catch (failure) {
      _lastError = failure.detail;
    } finally {
      _historyLoading = false;
      notifyListeners();
    }
  }

  Future<void> openConversation(String conversationId) async {
    if (_isSending || conversationId.isEmpty) return;
    final service = await _ensureService();
    if (service == null) return;
    _isLoading = true;
    _lastError = null;
    notifyListeners();
    try {
      final stored = await service.loadConversation(conversationId);
      _messages
        ..clear()
        ..addAll(
          stored.map(
            (message) => CompanionMessage(
              id: message.id,
              author: message.isUser
                  ? CompanionAuthor.user
                  : CompanionAuthor.companion,
              text: message.text,
              createdAt: message.createdAt,
            ),
          ),
        );
      _conversationId = conversationId;
      _recommendedAudioCategory = null;
      _recommendedAudioId = _latestStoredAudioId(stored);
      await _persist();
    } on AiCompanionFailure catch (failure) {
      _lastError = failure.detail;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> startNewConversation() async {
    if (_isSending) return;
    _messages.clear();
    _conversationId = '';
    _turn = 0;
    _recommendedAudioCategory = null;
    _recommendedAudioId = null;
    _lastError = null;
    notifyListeners();
    await _persist();
  }

  /// Uses the authenticated Gemini backend when available. The prepared guide
  /// remains an explicitly labelled fallback for offline or disabled states.
  Future<void> send(String text, {required bool bengali}) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isSending) return;
    final limited = trimmed.length > 4000
        ? trimmed.substring(0, 4000)
        : trimmed;
    _isSending = true;
    _lastError = null;
    _recommendedAudioCategory = null;
    _recommendedAudioId = null;

    try {
      _append(
        CompanionMessage(
          id: _nextId(),
          author: CompanionAuthor.user,
          text: limited,
          createdAt: _clock(),
        ),
      );
      notifyListeners();

      var answeredByAi = false;
      if (!isCrisisText(limited) &&
          _status == CompanionAvailability.available) {
        try {
          final service = await _ensureService();
          final response = await service!.send(
            message: limited,
            conversationId: _conversationId.isEmpty ? null : _conversationId,
          );
          _conversationId = response.conversationId;
          _recommendedAudioId = response.audioTrackId;
          _append(
            CompanionMessage(
              id: _nextId(),
              author: CompanionAuthor.companion,
              text: response.reply,
              createdAt: _clock(),
            ),
          );
          answeredByAi = true;
        } on AiCompanionFailure catch (failure) {
          _lastError = failure.detail;
          _status = switch (failure.kind) {
            AiFailureKind.setupRequired => CompanionAvailability.setupRequired,
            AiFailureKind.disabled => CompanionAvailability.disabled,
            AiFailureKind.maintenance => CompanionAvailability.maintenance,
            _ => CompanionAvailability.unavailable,
          };
        }
      }

      if (!answeredByAi) {
        final reply = _replyFor(limited, bengali);
        _append(
          CompanionMessage(
            id: _nextId(),
            author: CompanionAuthor.companion,
            text: reply.text,
            createdAt: _clock(),
            crisis: reply.crisis,
            offline: true,
          ),
        );
      }
      if (!answeredByAi && !isCrisisText(limited)) {
        _recommendedAudioCategory = _audioCategoryFor(_topicFor(limited));
      }
      _turn++;
      notifyListeners();
      await _persist();
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  Future<void> clearHistory() async {
    if (_isSending) return;
    final conversationId = _conversationId;
    try {
      if (conversationId.isNotEmpty) {
        final service = await _ensureService();
        await service?.deleteConversation(conversationId);
        _conversations.removeWhere((item) => item.id == conversationId);
      }
      await _store.remove(storageKey);
      await _store.remove(conversationKey);
      _persistenceFailed = false;
      _messages.clear();
      _conversationId = '';
      _turn = 0;
      _recommendedAudioCategory = null;
      _recommendedAudioId = null;
      _lastError = null;
    } on AiCompanionFailure catch (failure) {
      _lastError = failure.detail;
    } catch (_) {
      _persistenceFailed = true;
    }
    notifyListeners();
  }

  static String? _latestStoredAudioId(List<AiStoredMessage> stored) {
    for (final message in stored.reversed) {
      if (!message.isUser && message.audioTrackId != null) {
        return message.audioTrackId;
      }
    }
    return null;
  }

  String _audioCategoryFor(_Topic topic) => switch (topic) {
    _Topic.sleep => 'sleep',
    _Topic.study => 'focus',
    _Topic.stress || _Topic.anger => 'overthinking',
    _Topic.happy || _Topic.thanks => 'motivation',
    _ => 'relaxation',
  };

  void _append(CompanionMessage message) {
    _messages.add(message);
    if (_messages.length > maxMessages) {
      _messages.removeRange(0, _messages.length - maxMessages);
    }
  }

  String _nextId() {
    _sequence++;
    return '${_clock().microsecondsSinceEpoch}-$_sequence';
  }

  Future<void> _persist() async {
    try {
      await _store.setString(
        storageKey,
        jsonEncode(_messages.map((message) => message.toJson()).toList()),
      );
      if (_conversationId.isEmpty) {
        await _store.remove(conversationKey);
      } else {
        await _store.setString(conversationKey, _conversationId);
      }
      _persistenceFailed = false;
    } catch (_) {
      // Keep the current session usable and make the unsaved state visible.
      _persistenceFailed = true;
    }
  }

  _Reply _replyFor(String text, bool bengali) {
    if (isCrisisText(text)) {
      return _Reply(_crisisCopy.pick(bengali, 0), crisis: true);
    }
    final topic = _topicFor(text);
    return _Reply(_copyFor(topic).pick(bengali, _turn));
  }

  static _TopicCopy _copyFor(_Topic topic) {
    switch (topic) {
      case _Topic.greeting:
        return _greetingCopy;
      case _Topic.thanks:
        return _thanksCopy;
      case _Topic.stress:
        return _stressCopy;
      case _Topic.loneliness:
        return _lonelinessCopy;
      case _Topic.sleep:
        return _sleepCopy;
      case _Topic.study:
        return _studyCopy;
      case _Topic.relationship:
        return _relationshipCopy;
      case _Topic.sadness:
        return _sadnessCopy;
      case _Topic.anger:
        return _angerCopy;
      case _Topic.selfWorth:
        return _selfWorthCopy;
      case _Topic.happy:
        return _happyCopy;
      case _Topic.open:
        return _openCopy;
    }
  }
}

class _Reply {
  const _Reply(this.text, {this.crisis = false});

  final String text;
  final bool crisis;
}

class _TopicCopy {
  const _TopicCopy(this.bn, this.en);

  final List<String> bn;
  final List<String> en;

  String pick(bool bengali, int variant) {
    final list = bengali ? bn : en;
    return list[variant % list.length];
  }
}

enum _Topic {
  greeting,
  thanks,
  stress,
  loneliness,
  sleep,
  study,
  relationship,
  sadness,
  anger,
  selfWorth,
  happy,
  open,
}

/// Emergency phrases checked before anything else. Safety comes first, even
/// when a phrase could be figurative.
bool isCrisisText(String text) {
  final lower = text.toLowerCase();
  for (final phrase in const [
    'আত্মহত্যা',
    'সুইসাইড',
    'নিজেকে শেষ',
    'নিজেকে মেরে',
    'মরে যেতে চাই',
    'মরে যাব',
    'বাঁচতে চাই না',
    'বাঁচতে ইচ্ছে করে না',
    'বাঁচতে ইচ্ছা করে না',
    'আর বাঁচতে চাই না',
    'জীবন শেষ করে',
    'আত্মক্ষতি',
    'নিজেকে কাটতে',
    'নিজের ক্ষতি',
    'suicide',
    'suicidal',
    'kill myself',
    'end my life',
    'end it all',
    'want to die',
    "don't want to live",
    'dont want to live',
    'no reason to live',
    'self harm',
    'self-harm',
    'cut myself',
    'hurt myself',
    'better off dead',
  ]) {
    if (lower.contains(phrase)) return true;
  }
  return false;
}

_Topic _topicFor(String text) {
  final lower = text.toLowerCase();
  bool has(List<String> words) => words.any(lower.contains);

  if (text.trim().length <= 24 &&
      has(const ['হ্যালো', 'হাই', 'সালাম', 'আসসালাম', 'hello', 'hi', 'hey'])) {
    return _Topic.greeting;
  }
  if (has(const ['ধন্যবাদ', 'thanks', 'thank you'])) return _Topic.thanks;
  if (has(const ['একা', 'একাকী', 'lonely', 'alone', 'no one'])) {
    return _Topic.loneliness;
  }
  if (has(const [
    'ঘুম',
    'নিদ্রা',
    'ইনসোমনিয়া',
    'sleep',
    'insomnia',
    'awake',
  ])) {
    return _Topic.sleep;
  }
  if (has(const [
    'পড়া',
    'পড়াশোনা',
    'পরীক্ষা',
    'এক্সাম',
    'চাকরি',
    'অফিস',
    'কাজের চাপ',
    'study',
    'exam',
    'job',
    'deadline',
    'work',
  ])) {
    return _Topic.study;
  }
  if (has(const [
    'প্রেম',
    'ব্রেকআপ',
    'সম্পর্ক',
    'স্ত্রী',
    'স্বামী',
    'প্রেমিক',
    'প্রেমিকা',
    'relationship',
    'breakup',
    'girlfriend',
    'boyfriend',
    'wife',
    'husband',
  ])) {
    return _Topic.relationship;
  }
  if (has(const [
    'দুঃখ',
    'কাঁদ',
    'কান্না',
    'মন খারাপ',
    'sad',
    'cry',
    'upset',
    'depress',
  ])) {
    return _Topic.sadness;
  }
  if (has(const ['রাগ', 'বিরক্ত', 'anger', 'angry', 'frustrat', 'irritat'])) {
    return _Topic.anger;
  }
  if (has(const [
    'নিজেকে',
    'অপদার্থ',
    'ব্যর্থ',
    'কিছুই না',
    'worthless',
    'failure',
    'not good enough',
    'hate myself',
  ])) {
    return _Topic.selfWorth;
  }
  if (has(const [
    'খুশি',
    'আনন্দ',
    'ভালো লাগছে',
    'happy',
    'good news',
    'proud',
    'grateful',
  ])) {
    return _Topic.happy;
  }
  if (has(const [
    'চাপ',
    'টেনশন',
    'দুশ্চিন্তা',
    'উদ্বেগ',
    'প্যানিক',
    'stress',
    'anxious',
    'anxiety',
    'panic',
    'overthink',
    'ভয়',
  ])) {
    return _Topic.stress;
  }
  return _Topic.open;
}

const _crisisCopy = _TopicCopy(
  [
    'আপনি এখন যে কষ্টে আছেন, সেটিকে আমি হালকা করছি না — এটা সত্যিই গুরুত্বপূর্ণ। আমি একটি অ্যাপ, তাই এই মুহূর্তে আপনার পাশে একজন মানুষের দরকার।\n\nদয়া করে এখনই:\n• বাংলাদেশে জরুরি সেবা: ৯৯৯ (২৪ ঘণ্টা)\n• কান পেতে রই (মানসিক সহায়তা): ০৯৬১২ ১১৯৯১১\n• আপনার বিশ্বস্ত কাউকে এখনই কল বা মেসেজ করুন — একা থাকবেন না।\n\nযদি ইতিমধ্যে নিজের ক্ষতি হয়ে থাকে, নিকটস্থ হাসপাতালের জরুরি বিভাগে যান বা ৯৯৯-এ কল করুন। আমি এখানেই আছি, তবে নিরাপত্তার জন্য একজন মানুষকে জানানোই সবচেয়ে জরুরি।',
  ],
  [
    'What you are carrying right now matters, and I am not brushing past it. I am an app, so in this moment you need a real person beside you.\n\nPlease do this now:\n• Bangladesh emergency service: 999 (24 hours)\n• Kaan Pete Roi emotional support: 09612 119911\n• Call or message someone you trust right now — please do not stay alone.\n\nIf you have already harmed yourself, go to the nearest hospital emergency department or call 999. I am still here, but telling a person who can sit with you matters most.',
  ],
);

const _greetingCopy = _TopicCopy(
  [
    'আসসালামু আলাইকুম। আজ কেমন লাগছে? যা লিখতে চান, নির্দ্বিধায় লিখুন — আমি শুনছি।',
    'আসসালামু আলাইকুম। আমি এখানেই আছি। আজকের দিনটা কেমন কাটছে?',
  ],
  [
    'Hello. How are you feeling today? Write whatever is on your mind — I am listening.',
    'Hello, I am here. How has today been for you?',
  ],
);

const _thanksCopy = _TopicCopy(
  [
    'ধন্যবাদ আপনাকে, বিশ্বাস করার জন্য। আপনি চাইলে আজকের অনুভূতিটা আরেকটু খুলে বলতে পারেন — আমি শুনতে প্রস্তুত।',
    'আপনার কথাগুলো গুরুত্বপূর্ণ। এই মুহূর্তে নিজের জন্য ছোট একটা যত্নের কাজ করতে পারেন — এক গ্লাস পানি, একটু জানালার আলো।',
  ],
  [
    'Thank you for trusting me with this. If you want, tell me a little more about how today felt.',
    'What you said matters. For now, one small act of care for yourself can help — a glass of water, a minute of daylight.',
  ],
);

const _stressCopy = _TopicCopy(
  [
    'শুনছি — চাপটা এখন সত্যিই বেশি লাগছে। এটা দুর্বলতা নয়, অনেক কিছু একসাথে সামলানোর স্বাভাবিক প্রতিক্রিয়া।\n\nএকটা ছোট চেষ্টা করুন: ৪ সেকেন্ড শ্বাস নিন, ৬ সেকেন্ডে ছাড়ুন — পাঁচবার। তারপর ভাবুন, এই মুহূর্তে সবচেয়ে জরুরি একটিই কাজ কী।\n\nকোন বিষয়টা সবচেয়ে ভারী লাগছে — পড়া, কাজ, নাকি মানুষের প্রত্যাশা?',
    'আপনি যা অনুভব করছেন, সেটা বাস্তব। দুশ্চিন্তা যখন একসাথে অনেক আসে, শরীরও সাড়া দেয়।\n\nচেষ্টা করুন: দুপায়ে মাটি অনুভব করুন, আশপাশের তিনটি জিনিস দেখুন, দুটি শব্দ শুনুন। এতে মন বর্তমানে ফেরে।\n\nএই দুশ্চিন্তার মধ্যে কোনটা আপনার হাতে আছে, আর কোনটা আপনার হাতে নেই?',
  ],
  [
    'That sounds like a lot right now. Feeling stretched is not weakness — it is a normal response when too many things demand you at once.\n\nTry one small step: breathe in for 4 seconds, out for 6, five times. Then ask: what is the single most important thing in this moment?\n\nWhich part feels heaviest — studies, work, or other people\'s expectations?',
    'What you feel is real. When worry arrives all at once, the body responds too.\n\nTry this: feel your feet on the floor, notice three things you can see and two sounds you can hear. That brings the mind back to now.\n\nOf these worries, which are actually in your hands, and which are not?',
  ],
);

const _lonelinessCopy = _TopicCopy(
  [
    'একা লাগা কঠিন, আর আপনি এটা বলে সাহস দেখিয়েছেন। একা থাকা মানে এই নয় যে আপনি কারো কাছে গুরুত্বপূর্ণ নন।\n\nআজ কেউ কি এমন আছেন — বন্ধু, সহপাঠী, পরিবারের কেউ — যাকে একটা ছোট মেসেজ করা যায়? বড় কিছু না, শুধু "কেমন আছো?"\n\nকখন একা লাগা বেশি হয় — সন্ধ্যায়, নাকি ভিড়ের মধ্যেও?',
    'একাকিত্বের অনুভূতি সত্যিই ভারী। আপনি এখন যা লিখছেন, সেটাই একটা সংযোগের শুরু।\n\nনিজেকে একটু জিজ্ঞেস করুন: কোন মানুষটির সাথে কথা বললে আপনি একটু হালকা বোধ করেন? আজ তাকেই একটা ছোট বার্তা পাঠান।\n\nআপনার কাছে "আপনার মানুষ" বলে কেউ আছে কি?',
  ],
  [
    'Feeling alone is hard, and saying it out loud takes courage. Being alone does not mean you do not matter to anyone.\n\nIs there one person — a friend, a classmate, a family member — you could send a small message to today? Not a big conversation, just "how are you?"\n\nWhen does the loneliness get strongest — evenings, or even in a crowd?',
    'Loneliness is genuinely heavy. Writing it here is already a first step toward connection.\n\nAsk yourself: who is one person you feel a little lighter around? Send them a short message today.\n\nIs there someone you would call "your person"?',
  ],
);

const _sleepCopy = _TopicCopy(
  [
    'ঘুম না আসা বিরক্তিকর, আর সারাদিনের ক্লান্তি সেটাকে আরও বাড়ায়।\n\nআজ রাতে একটু চেষ্টা করুন: ঘুমানোর এক ঘণ্টা আগে স্ক্রিন বন্ধ, ঘর অন্ধকার, শ্বাস ধীরে — ৪ সেকেন্ড নিন, ৬ সেকেন্ডে ছাড়ুন।\n\nকত দিন ধরে ঘুমের সমস্যা হচ্ছে? দিনের বেলা ঘুমিয়ে পূরণ করছেন কি?',
    'শুয়ে থেকেও ঘুম না আসলে মন আরও ব্যস্ত হয়ে যায়। এটা খুব সাধারণ।\n\nচেষ্টা করুন: বিছানায় না ঘুমিয়ে উঠে পড়ুন, কম আলোয় কিছুক্ষণ বসুন, ক্লান্তি ফিরলে আবার শুতে যান। ঘড়ি বারবার দেখা বন্ধ রাখুন।\n\nরাতে ঘুম ভেঙে গেলে মনে কী সবচেয়ে বেশি আসে?',
  ],
  [
    'Not being able to sleep is exhausting, and the tiredness makes it harder the next night.\n\nTry this tonight: no screens an hour before bed, a dark room, slow breathing — in for 4, out for 6.\n\nHow long has sleep been difficult? Are you compensating by sleeping during the day?',
    'Lying awake makes the mind busier. That is very common.\n\nTry: get out of bed, sit somewhere dim for a while, and return only when sleepy. Stop checking the clock.\n\nWhen you wake at night, what is usually on your mind?',
  ],
);

const _studyCopy = _TopicCopy(
  [
    'পড়া বা কাজের চাপে মনে হতে পারে পিছিয়ে পড়ছেন — কিন্তু অনুভূতি আর বাস্তবতা এক নয়।\n\nআজ একটাই ছোট লক্ষ্য নিন: ২৫ মিনিট মন দিয়ে, তারপর ৫ মিনিট বিরতি। ফোন অন্য ঘরে রাখুন।\n\nএখন সবচেয়ে বড় বাধা কী — সময়, মনোযোগ, নাকি ভয়?',
    'প্রতিযোগিতা আর প্রত্যাশার চাপ সত্যিই ক্লান্তিকর। আপনি একা নন।\n\nকাজটাকে ছোট ভাগ করুন: প্রথমে ১০ মিনিট শুধু শুরু করুন, শেষ করার কথা ভাববেন না। শুরু করলেই অর্ধেক হয়ে যায়।\n\nপরীক্ষা বা ডেডলাইন কত দূরে?',
  ],
  [
    'Study or work pressure can make it feel like you are falling behind — but a feeling is not a fact.\n\nPick one small goal today: 25 focused minutes, then a 5-minute break. Keep the phone in another room.\n\nWhat is the biggest blocker right now — time, focus, or fear?',
    'Competition and expectations are genuinely tiring. You are not alone in this.\n\nBreak the task down: start with just 10 minutes, without thinking about finishing. Starting is half of it.\n\nHow far away is the exam or deadline?',
  ],
);

const _relationshipCopy = _TopicCopy(
  [
    'সম্পর্কের কথা বলতে গেলে অনেক অনুভূতি একসাথে আসে। আপনার কষ্টটা গুরুত্বপূর্ণ।\n\nএকটু ভাবুন: এই সম্পর্কে আপনি কী চান — বোঝাপড়া, দূরত্ব, নাকি স্পষ্ট কিছু কথা? নিজের চাহিদাটা পরিষ্কার হলে কথা বলা সহজ হয়।\n\nএখন সবচেয়ে বেশি কষ্ট দিচ্ছে কোন বিষয়টা?',
    'সম্পর্কের টানাপোড়েনে নিজেকে দোষ দেওয়া সহজ, কিন্তু একা কেউ দায়ী থাকে না।\n\nআপনি চাইলে আজ একটা সীমা ঠিক করুন — কোন কথাটা আপনার জন্য গ্রহণযোগ্য নয়। সীমা রাখা স্বার্থপরতা নয়, নিজের যত্ন।\n\nআপনি কি এখন কথা বলতে চান, নাকি একটু সময় নিতে চান?',
  ],
  [
    'Relationships bring many feelings at once. Your pain matters.\n\nAsk yourself: what do you actually want here — understanding, distance, or a clear conversation? Clarity about your need makes talking easier.\n\nWhat hurts the most right now?',
    'In relationship strain it is easy to blame yourself, but it is rarely one person alone.\n\nIf you can, name one boundary: what is no longer acceptable to you. Boundaries are self-care, not selfishness.\n\nDo you want to talk it through now, or take a little time first?',
  ],
);

const _sadnessCopy = _TopicCopy(
  [
    'মন খারাপ লাগছে — এটা স্বীকার করাটাই সাহসের কাজ। দুঃখকে তাড়াতে হবে না, প্রথমে শুধু জায়গা দিতে হয়।\n\nআজ একটু ছোট যত্ন: এক গ্লাস পানি, একটু আলো-বাতাস, কারো সাথে দুটি বাক্য।\n\nএই দুঃখটা কি কোনো নির্দিষ্ট ঘটনার সাথে জড়িত, নাকি ধীরে ধীরে জমেছে?',
    'আপনি কাঁদতে চাইলে কাঁদুন — চেপে রাখা কষ্ট কমায় না। আমি এখানে আছি।\n\nএকটা কথা মনে রাখুন: এই অনুভূতি চিরস্থায়ী নয়, যদিও এখন খুব বড় লাগছে।\n\nকেউ কি জানে আপনি আজ এমন অনুভব করছেন?',
  ],
  [
    'Admitting you feel low takes courage. Sadness does not need to be chased away; first it needs room.\n\nSmall care today: a glass of water, some air and light, two sentences with someone.\n\nIs this sadness tied to something specific, or has it built up slowly?',
    'If you need to cry, let it out — holding it in does not make it smaller. I am here.\n\nOne thing to hold on to: this feeling is not permanent, even though it feels huge right now.\n\nDoes anyone know you are feeling this way today?',
  ],
);

const _angerCopy = _TopicCopy(
  [
    'রাগ একটা বৈধ অনুভূতি — এটি বলে দেয় কিছু একটা আপনার জন্য গুরুত্বপূর্ণ বা অন্যায্য হয়েছে।\n\nকিন্তু রাগের মুহূর্তে সিদ্ধান্ত নেওয়া কঠিন। আগে শরীর শান্ত করুন: ১০ গুনে শ্বাস নিন, কাঁধ ছেড়ে দিন, তারপর কথা বলুন।\n\nকোন জিনিসটা সবচেয়ে অন্যায্য লাগছে?',
  ],
  [
    'Anger is a valid feeling — it tells you something mattered or felt unfair.\n\nBut decisions made in anger are hard to undo. Calm the body first: ten slow breaths, drop your shoulders, then speak.\n\nWhat feels most unfair right now?',
  ],
);

const _selfWorthCopy = _TopicCopy(
  [
    'আপনি নিজেকে অপদার্থ ভাবছেন — কিন্তু একটা কঠিন দিন বা একটা ব্যর্থতা আপনার পুরো মূল্য নির্ধারণ করে না।\n\nএকটা ছোট প্রশ্ন: গত এক সপ্তাহে এমন কী একটা কাজ করেছেন, যা আপনার পক্ষে সহজ ছিল না? সেটাই প্রমাণ আপনি চেষ্টা করছেন।\n\nনিজের সম্পর্কে সবচেয়ে কঠিন কথাটা কে বলেছিল — আপনি নিজে, নাকি অন্য কেউ?',
    'নিজেকে ছোট ভাবা একটা অভ্যাস হয়ে যেতে পারে, সত্যি নয় বলে তা বন্ধ হয় না।\n\nআজ একটাই কাজ করুন: নিজের সাথে সেভাবে কথা বলুন, যেভাবে প্রিয় বন্ধুর সাথে বলতেন।\n\nআপনার কাছে "ভালো হওয়া" মানে কী?',
  ],
  [
    'You are calling yourself worthless, but one hard day or one failure does not set your whole value.\n\nA small question: what did you do this week that was not easy for you? That is evidence you are still trying.\n\nThe harshest thing you believe about yourself — whose voice does it sound like?',
    'Thinking little of yourself can become a habit, and habits do not stop just because they are untrue.\n\nOne task today: speak to yourself the way you would to a close friend.\n\nWhat does "being good enough" mean to you?',
  ],
);

const _happyCopy = _TopicCopy(
  [
    'এটা শুনে ভালো লাগল। ভালো লাগার মুহূর্তগুলো মন দিয়ে অনুভব করুন — এগুলোও আপনার শক্তির অংশ।\n\nআজকের এই ভালো লাগার পেছনে কে বা কী ভূমিকা রেখেছে?',
  ],
  [
    'That is good to hear. Let yourself feel the good moments fully — they are part of your strength too.\n\nWho or what made today feel better?',
  ],
);

const _openCopy = _TopicCopy(
  [
    'আমি শুনছি। আপনি যা বলেছেন, সেটা আপনার কাছে গুরুত্বপূর্ণ — তাই আমি তাড়াহুড়ো করে উপদেশ দিতে চাই না।\n\nএকটু আর বলবেন? এই অনুভূতিটা কখন শুরু হয়েছিল, আর তখন কী হচ্ছিল?',
    'আপনার কথাগুলো পড়লাম। কখনো কখনো অনুভূতির নাম দিতে না পারলেও সেটা ভারী হয়।\n\nএই মুহূর্তে সবচেয়ে বেশি কী দরকার বলে মনে হচ্ছে — কাউকে বলার জায়গা, একটু বিশ্রাম, নাকি পরিষ্কার পরামর্শ?',
    'ধন্যবাদ খুলে বলার জন্য। আমি কোনো রোগ নির্ণয় করতে পারি না, তবে আপনার কথা মন দিয়ে শুনতে পারি।\n\nআজকের দিনে কোন একটা মুহূর্ত সবচেয়ে কষ্ট দিয়েছে?',
  ],
  [
    'I am listening. What you said matters to you, so I will not rush into advice.\n\nCan you say a little more? When did this feeling start, and what was happening then?',
    'I read what you wrote. Sometimes a feeling is heavy even before it has a name.\n\nWhat would help most right now — a place to say it, some rest, or clear practical advice?',
    'Thank you for explaining. I cannot diagnose anything, but I can listen carefully.\n\nWhich moment of today was hardest?',
  ],
);
