import 'package:flutter/material.dart';

import '../categories/category_store.dart' show categoryStyles;

enum RuleType { success, penalty }

class ChallengeApiException implements Exception {
  ChallengeApiException(this.message, [this.fieldErrors = const <String, String>{}]);

  final String message;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

class ChallengeRule {
  ChallengeRule({
    required this.title,
    required this.description,
    required this.type,
    this.points = 0,
  });

  final String title;
  final String description;
  final RuleType type;
  final int points;

  String get formattedPoints {
    if (points == 0) return '0 pts';
    return points > 0 ? '+$points pts' : '$points pts';
  }

  factory ChallengeRule.fromJson(Map<String, dynamic> json) {
    final rawType = (json['type'] ?? json['rule_type'] ?? '').toString().toLowerCase();
    final type = rawType == 'penalty' ? RuleType.penalty : RuleType.success;
    final rawPoints = json['points'];
    final points = rawPoints is int
        ? rawPoints
        : int.tryParse(rawPoints?.toString() ?? '') ?? 0;

    return ChallengeRule(
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      type: type,
      points: points,
    );
  }
}

class Participant {
  Participant({
    required this.id,
    required this.username,
    String? name,
    this.points = 0,
    this.status = 'active',
    this.isCurrentUser = false,
    this.breaksCount = 0,
    this.isSelected = false,
    this.joinedDate = '',
    List<String>? trackedCategories,
  })  : name = (name != null && name.isNotEmpty) ? name : username,
        trackedCategories = trackedCategories ?? <String>[];

  final String id;
  final String username;
  final String name;
  int points;
  String status;
  bool isCurrentUser;
  List<String> trackedCategories;
  int breaksCount;
  bool isSelected;
  String joinedDate;

  bool get isBrokeRule =>
      breaksCount > 0 ||
      status.toLowerCase() == 'broke_rule' ||
      status.toLowerCase() == 'flagged';

  String get avatarLetter {
    final source = name.trim().isNotEmpty ? name.trim() : username.trim();
    return source.isNotEmpty ? source[0].toUpperCase() : '?';
  }

  Color get avatarColor {
    final hash = username.codeUnits.fold<int>(0, (acc, c) => acc + c);
    const palette = <Color>[
      Color(0xFF1E88E5),
      Color(0xFF00897B),
      Color(0xFF8E24AA),
      Color(0xFFE53935),
      Color(0xFFFB8C00),
      Color(0xFF3949AB),
    ];
    return palette[hash % palette.length];
  }

  factory Participant.fromJson(
    Map<String, dynamic> json, {
    String? currentUsername,
  }) {
    final rawPoints = json['points'] ??
            json['score'] ??
            json['current_score'] ??
            json['calculated_score'];
    final points = rawPoints is int
        ? rawPoints
        : rawPoints is num
            ? rawPoints.round()
            : (double.tryParse(rawPoints?.toString() ?? '')?.round() ?? 0);

    final rawBreaks = json['strike_count'] ?? json['breaks_count'] ?? json['strikes'] ?? 0;
    final breaks = rawBreaks is int
        ? rawBreaks
        : int.tryParse(rawBreaks.toString()) ?? 0;

    final rawTracked = json['tracked_categories'];
    final tracked = rawTracked is List
        ? rawTracked.map((e) => e.toString()).toList()
        : <String>[];

    final username = (json['username'] ?? json['user'] ?? currentUsername ?? '').toString();
    final displayName = (json['display_name'] ?? json['name'] ?? username).toString();
    final isMe = json['is_current_user'] is bool
        ? json['is_current_user'] as bool
        : (currentUsername != null &&
            currentUsername.isNotEmpty &&
            username.toLowerCase() == currentUsername.toLowerCase());
    final rawUserId = json['user_id'] ??
            (json['user'] is Map ? json['user']['id'] : json['user']) ??
            json['id'] ??
            username;

    return Participant(
      id: rawUserId.toString(),
      username: username,
      name: displayName,
      points: points,
      status: (json['status'] ?? 'active').toString(),
      isCurrentUser: isMe,
      breaksCount: breaks,
      isSelected: json['is_selected'] == true,
      joinedDate: (json['joined_date'] ?? json['created_at'] ?? '').toString(),
      trackedCategories: tracked,
    );
  }
}

class Challenge {
  Challenge({
    required this.id,
    required this.title,
    this.description = '',
    this.status = 'active',
    this.type = 'Spending Limit',
    this.categoryName = '',
    String? trackedCategory,
    List<String>? trackedCategoryNames,
    String? organiserName,
    this.organiserAvatar = '',
    this.isOrganiser = false,
    this.isJoined = false,
    this.limitAmount = '',
    this.maxStrikes = 3,
    this.targetAmount,
    this.startDate,
    this.endDate,
    this.currentDay,
    this.totalDays,
    this.startsInDays,
    int? participantsCount,
    this.icon = Icons.flag_outlined,
    this.iconBgColor = const Color(0xFFE3F2FD),
    this.iconColor = const Color(0xFF1565C0),
    List<ChallengeRule>? rules,
    List<Participant>? participants,
  })  : rules = rules ?? <ChallengeRule>[],
        participants = participants ?? <Participant>[],
        organiserName = organiserName ?? '',
        trackedCategory = trackedCategory ??
            (trackedCategoryNames != null && trackedCategoryNames.isNotEmpty
                ? trackedCategoryNames.first
                : categoryName),
        trackedCategoryNames = trackedCategoryNames ??
            (trackedCategory != null && trackedCategory.isNotEmpty
                ? <String>[trackedCategory]
                : (categoryName.isNotEmpty ? <String>[categoryName] : <String>[])),
        _participantsCount = participantsCount;

  final String id;
  String title;
  String description;
  String status;
  String get statusLabel => switch (status.trim().toLowerCase()) {
    'upcoming' => 'Upcoming',
    'finished' || 'past' => 'Finished',
    'inactive' => 'Inactive',
    _ => 'Active',
  };
  String type;
  String categoryName;
  String trackedCategory;
  List<String> trackedCategoryNames;
  String organiserName;
  String organiserAvatar;
  bool isOrganiser;
  bool isJoined;
  String limitAmount;
  int maxStrikes;
  double? targetAmount;
  DateTime? startDate;
  DateTime? endDate;
  int? currentDay;
  int? totalDays;
  int? startsInDays;
  int? _participantsCount;
  IconData icon;
  Color iconBgColor;
  Color iconColor;
  List<ChallengeRule> rules;
  List<Participant> participants;

  int get participantsCount =>
      _participantsCount ?? participants.length;

  set participantsCount(int value) {
    _participantsCount = value;
  }

  String get dateRange {
    if (startDate == null && endDate == null) return 'Flexible dates';
    String fmt(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    if (startDate != null && endDate != null) {
      return '${fmt(startDate!)} → ${fmt(endDate!)}';
    }
    return startDate != null ? 'From ${fmt(startDate!)}' : 'Until ${fmt(endDate!)}';
  }

  factory Challenge.fromJson(
    Map<String, dynamic> json, {
    String? currentUsername,
  }) {
    final rawRules = json['rules'];
    final parsedRules = rawRules is List
        ? rawRules
            .whereType()
            .map((r) => ChallengeRule.fromJson(Map<String, dynamic>.from(r)))
            .toList()
        : <ChallengeRule>[];

    final rawParticipants = json['participants'];
    final parsedParticipants = rawParticipants is List
        ? rawParticipants
            .whereType()
            .map(
              (p) => Participant.fromJson(
                Map<String, dynamic>.from(p),
                currentUsername: currentUsername,
              ),
            )
            .toList()
        : <Participant>[];

    final organiserName =
        (json['organiser_username'] ?? json['created_by'] ?? json['organiser'] ?? '').toString();
    final isOrganiser = json['is_organiser'] is bool
        ? json['is_organiser'] as bool
        : (currentUsername != null &&
            currentUsername.isNotEmpty &&
            organiserName == currentUsername);

    final isJoined = json['is_joined'] is bool
        ? json['is_joined'] as bool
        : (json['is_participant'] is bool
            ? json['is_participant'] as bool
            : isOrganiser);

    final rawTarget = json['target_amount'] ?? json['max_budget'] ?? json['goal_amount'] ?? json['limit_amount'];
    final targetAmount = rawTarget is num
        ? rawTarget.toDouble()
        : double.tryParse(rawTarget?.toString() ?? '');

    final rawCount = json['participants_count'] ?? json['participant_count'];
    final parsedCount = rawCount is int
        ? rawCount
        : int.tryParse(rawCount?.toString() ?? '');

    final rawStrikes = json['max_strikes'];
    final parsedStrikes = rawStrikes is int
        ? rawStrikes
        : int.tryParse(rawStrikes?.toString() ?? '') ?? 3;

    final start = DateTime.tryParse((json['start_date'] ?? '').toString());
    final end = DateTime.tryParse((json['end_date'] ?? '').toString());
    final today = DateUtils.dateOnly(DateTime.now());
    final status = json['status'] ?? switch ((start, end)) {
      (_, final endDate?) when today.isAfter(DateUtils.dateOnly(endDate)) => 'Finished',
      _ when json['is_active'] == false => 'Inactive',
      (final startDate?, _) when today.isBefore(DateUtils.dateOnly(startDate)) => 'Upcoming',
      _ => 'Active',
    };

    final rawTrackedNames = json['tracked_category_names'] ?? json['tracked_categories'];
    final trackedNames = rawTrackedNames is List
        ? rawTrackedNames.map((e) => e.toString()).toList()
        : <String>[];

    final title = (json['title'] ?? json['name'] ?? '').toString();
    final topic = title.toLowerCase();
    final iconKey = switch (topic) {
      _ when topic.contains('grocery') || topic.contains('groceries') =>
        'shopping_cart',
      _ when topic.contains('coffee') => 'coffee',
      _ when topic.contains('subscription') => 'music_note',
      _ when topic.contains('transport') => 'directions_car',
      _ => null,
    };
    final iconStyle = categoryStyles[iconKey];

    return Challenge(
      id: (json['id'] ?? '').toString(),
      title: title,
      description: (json['description'] ?? '').toString(),
      status: status.toString(),
      type: (json['type'] ?? json['challenge_type'] ?? 'Spending Limit').toString(),
      categoryName: (json['category_name'] ?? json['category'] ?? '').toString(),
      trackedCategory: (json['tracked_category'] ?? '').toString(),
      trackedCategoryNames: trackedNames,
      organiserName: organiserName,
      organiserAvatar: (json['organiser_avatar'] ?? '').toString(),
      isOrganiser: isOrganiser,
      isJoined: isJoined,
      limitAmount: (json['limit_amount'] ?? rawTarget ?? '').toString(),
      maxStrikes: parsedStrikes,
      targetAmount: targetAmount,
      startDate: start,
      endDate: end,
      currentDay: json['current_day'] is int
          ? json['current_day'] as int
          : int.tryParse(json['current_day']?.toString() ?? ''),
      totalDays: json['total_days'] is int
          ? json['total_days'] as int
          : int.tryParse(json['total_days']?.toString() ?? ''),
      startsInDays: json['starts_in_days'] is int
          ? json['starts_in_days'] as int
          : int.tryParse(json['starts_in_days']?.toString() ?? ''),
      participantsCount: parsedCount,
      icon: iconStyle?.$1 ?? Icons.flag_outlined,
      iconColor: iconStyle?.$2 ?? const Color(0xFF1565C0),
      iconBgColor:
          iconStyle?.$2.withValues(alpha: 0.14) ?? const Color(0xFFE3F2FD),
      rules: parsedRules,
      participants: parsedParticipants,
    );
  }
}

class ChallengeStore {
  ChallengeStore._();

  static const String _genericError = 'Something went wrong. Please try again.';

  static final List<Challenge> challenges = <Challenge>[];

  static Challenge? getById(String id) {
    for (final c in challenges) {
      if (c.id == id) return c;
    }
    return null;
  }

  static void addChallenge(Challenge challenge) {
    final index = challenges.indexWhere((c) => c.id == challenge.id);
    if (index >= 0) {
      challenges[index] = challenge;
    } else {
      challenges.add(challenge);
    }
  }

  static void updateChallenge(Challenge challenge) {
    addChallenge(challenge);
  }

  static void upsertFromJson(
    Map<String, dynamic> json, {
    String? currentUsername,
  }) {
    final parsed = Challenge.fromJson(json, currentUsername: currentUsername);
    addChallenge(parsed);
  }

  static void deleteChallenge(String id) {
    challenges.removeWhere((c) => c.id == id);
  }

  static void joinChallenge(
    String id, {
    List<String> trackedCategoryNames = const [],
  }) {
    final challenge = getById(id);
    if (challenge == null) return;
    challenge.isJoined = true;
    if (trackedCategoryNames.isNotEmpty) {
      for (final p in challenge.participants) {
        p.trackedCategories = List<String>.from(trackedCategoryNames);
      }
    }
  }

  static dynamic handleResponse(
    int status,
    dynamic data, {
    String genericError = _genericError,
  }) {
    if (status >= 200 && status < 300) return data;
    if (status == 401) throw ChallengeApiException('Your session has expired. Please log in again.');
    if (status == 403) throw ChallengeApiException('You are not authorized to perform this action.');
    if (status == 404) throw ChallengeApiException('This item no longer exists. Refresh and try again.');

    final fieldErrors = <String, String>{};
    if (data is Map) {
      for (final entry in data.entries) {
        final value = entry.value;
        fieldErrors['${entry.key}'] = value is List ? value.join(' ') : '$value';
      }
    }
    final message = fieldErrors['detail'] ?? (fieldErrors.isEmpty ? genericError : fieldErrors.values.join('\n'));
    throw ChallengeApiException(message, fieldErrors);
  }

  static void withdrawChallenge(String id) {
    final challenge = getById(id);
    if (challenge == null) return;
    challenge.isJoined = false;
  }

  static void removeParticipants(String challengeId, Iterable<String> participantIds) {
    final challenge = getById(challengeId);
    if (challenge == null) return;
    final idSet = participantIds.toSet();
    challenge.participants.removeWhere(
      (p) => idSet.contains(p.id) || idSet.contains(p.username),
    );
    challenge.participantsCount = challenge.participants.length;
  }
}
