import 'package:flutter/material.dart';

enum RuleType { success, penalty, bonus }

class ChallengeRule {
  ChallengeRule({
    required this.description,
    required this.points,
    required this.type,
  });

  final String description;
  final int points;
  final RuleType type;

  String get formattedPoints => points > 0 ? '+$points' : '$points';
}

class Participant {
  Participant({
    required this.id,
    required this.name,
    required this.avatarLetter,
    required this.avatarColor,
    required this.points,
    required this.joinedDate,
    this.breaksCount = 0,
    this.isBrokeRule = false,
    this.isCurrentUser = false,
    this.isSelected = false,
  });

  final String id;
  final String name;
  final String avatarLetter;
  final Color avatarColor;
  int points;
  final String joinedDate;
  int breaksCount;
  bool isBrokeRule;
  final bool isCurrentUser;
  bool isSelected;
}

class Challenge {
  Challenge({
    required this.id,
    required this.title,
    required this.type,
    required this.dateRange,
    required this.status,
    required this.isJoined,
    required this.isOrganiser,
    required this.organiserName,
    required this.organiserAvatar,
    required this.participantsCount,
    required this.icon,
    required this.iconBgColor,
    required this.iconColor,
    this.currentDay,
    this.totalDays,
    this.startsInDays,
    required this.description,
    this.trackedCategory = 'Groceries',
    this.limitAmount = '€50.00',
    this.pointsPerDay = 10,
    this.startDate = '16 Nov 2026',
    this.endDate = '22 Nov 2026',
    required this.rules,
    required this.participants,
  });

  final String id;
  String title;
  String type; // 'No-spend', 'Budget limit', 'Category cut'
  String dateRange;
  String status; // 'Active', 'Upcoming', 'Finished'
  bool isJoined;
  bool isOrganiser;
  String organiserName;
  String organiserAvatar;
  int participantsCount;
  IconData icon;
  Color iconBgColor;
  Color iconColor;
  int? currentDay;
  int? totalDays;
  int? startsInDays;
  String description;
  String trackedCategory;
  String limitAmount;
  int pointsPerDay;
  String startDate;
  String endDate;
  List<ChallengeRule> rules;
  List<Participant> participants;
}

class ChallengeStore {
  ChallengeStore._();

  static final List<Challenge> challenges = _seed();

  static void reset() {
    challenges
      ..clear()
      ..addAll(_seed());
  }

  static Challenge? getById(String id) {
    for (final c in challenges) {
      if (c.id == id) return c;
    }
    return null;
  }

  static void addChallenge(Challenge challenge) {
    challenges.insert(0, challenge);
  }

  static void updateChallenge(Challenge updated) {
    final index = challenges.indexWhere((c) => c.id == updated.id);
    if (index >= 0) {
      challenges[index] = updated;
    }
  }

  static void deleteChallenge(String id) {
    challenges.removeWhere((c) => c.id == id);
  }

  static void withdrawChallenge(String id) {
    final c = getById(id);
    if (c != null) {
      c.isJoined = false;
      if (c.participantsCount > 0) {
        c.participantsCount--;
      }
      c.participants.removeWhere((p) => p.isCurrentUser);
    }
  }

  static void joinChallenge(String id) {
    final c = getById(id);
    if (c != null) {
      c.isJoined = true;
      c.participantsCount++;
      if (!c.participants.any((p) => p.isCurrentUser)) {
        c.participants.add(
          Participant(
            id: 'user',
            name: 'Sasha',
            avatarLetter: 'S',
            avatarColor: const Color(0xFF9A5BE3),
            points: 60,
            joinedDate: 'Today',
            isCurrentUser: true,
          ),
        );
      }
    }
  }

  static void removeParticipants(
    String challengeId,
    List<String> participantIds,
  ) {
    final c = getById(challengeId);
    if (c != null) {
      c.participants.removeWhere((p) => participantIds.contains(p.id));
      c.participantsCount = c.participants.length;
    }
  }

  static List<Challenge> _seed() {
    return [
      Challenge(
        id: '1',
        title: 'No coffee to go',
        type: 'No-spend',
        dateRange: '4–10 Nov',
        status: 'Active',
        isJoined: true,
        isOrganiser: false,
        organiserName: 'Milda K.',
        organiserAvatar: 'M',
        participantsCount: 23,
        icon: Icons.coffee_outlined,
        iconBgColor: const Color(0xFFF9EFE6),
        iconColor: const Color(0xFF9C6B3E),
        currentDay: 4,
        totalDays: 7,
        description: 'Skip buying coffee to go for a full week. Make coffee at home or at the office instead to save money and cut waste.',
        rules: [
          ChallengeRule(
            description: 'Each day without coffee purchase',
            points: 10,
            type: RuleType.success,
          ),
          ChallengeRule(
            description: 'Bought coffee to go',
            points: -5,
            type: RuleType.penalty,
          ),
          ChallengeRule(
            description: 'Finish all 7 days clean',
            points: 30,
            type: RuleType.bonus,
          ),
        ],
        participants: [
          Participant(
            id: 'j1',
            name: 'Jonas',
            avatarLetter: 'J',
            avatarColor: const Color(0xFFF39A43),
            points: 80,
            joinedDate: '1 Nov',
          ),
          Participant(
            id: 'r1',
            name: 'Rūta',
            avatarLetter: 'R',
            avatarColor: const Color(0xFF4386D9),
            points: 70,
            joinedDate: '1 Nov',
          ),
          Participant(
            id: 's1',
            name: 'Sasha',
            avatarLetter: 'S',
            avatarColor: const Color(0xFF9A5BE3),
            points: 60,
            joinedDate: '2 Nov',
            isCurrentUser: true,
          ),
          Participant(
            id: 't1',
            name: 'Tomas',
            avatarLetter: 'T',
            avatarColor: const Color(0xFF20A477),
            points: 55,
            joinedDate: '4 Nov',
          ),
          Participant(
            id: 'i1',
            name: 'Ieva',
            avatarLetter: 'I',
            avatarColor: const Color(0xFFD6577F),
            points: 50,
            joinedDate: '2 Nov',
          ),
          Participant(
            id: 'l1',
            name: 'Lukas',
            avatarLetter: 'L',
            avatarColor: const Color(0xFF5B6B7A),
            points: 40,
            joinedDate: '3 Nov',
          ),
          Participant(
            id: 'g1',
            name: 'Greta',
            avatarLetter: 'G',
            avatarColor: const Color(0xFF9C6B3E),
            points: 25,
            joinedDate: '2 Nov',
            breaksCount: 3,
            isBrokeRule: true,
            isSelected: true,
          ),
          Participant(
            id: 'm1',
            name: 'Mantas',
            avatarLetter: 'M',
            avatarColor: const Color(0xFF9A5BE3),
            points: 20,
            joinedDate: '3 Nov',
            breaksCount: 3,
            isBrokeRule: true,
          ),
        ],
      ),
      Challenge(
        id: '2',
        title: '€50 grocery week',
        type: 'Budget limit',
        dateRange: '16–22 Nov',
        startDate: '16 Nov 2026',
        endDate: '22 Nov 2026',
        status: 'Upcoming',
        startsInDays: 8,
        isJoined: true,
        isOrganiser: true,
        organiserName: 'Milda K.',
        organiserAvatar: 'M',
        participantsCount: 41,
        icon: Icons.shopping_cart_outlined,
        iconBgColor: const Color(0xFFDCEDE5),
        iconColor: const Color(0xFF20A477),
        description: 'Spend no more than €50 on groceries over 7 days. Plan your meals, track expenses, and skip impulse buys.',
        trackedCategory: 'Groceries',
        limitAmount: '€50.00',
        pointsPerDay: 10,
        rules: [
          ChallengeRule(
            description: 'Each day under €8 in groceries',
            points: 10,
            type: RuleType.success,
          ),
          ChallengeRule(
            description: 'Grocery expense over daily limit',
            points: -5,
            type: RuleType.penalty,
          ),
          ChallengeRule(
            description: 'Finish under €50 total',
            points: 30,
            type: RuleType.bonus,
          ),
        ],
        participants: [
          Participant(
            id: 'm2',
            name: 'Milda K.',
            avatarLetter: 'M',
            avatarColor: const Color(0xFFD6577F),
            points: 0,
            joinedDate: '10 Nov',
          ),
          Participant(
            id: 's2',
            name: 'Sasha',
            avatarLetter: 'S',
            avatarColor: const Color(0xFF9A5BE3),
            points: 0,
            joinedDate: '11 Nov',
            isCurrentUser: true,
          ),
        ],
      ),
      Challenge(
        id: '3',
        title: 'Walk, don’t ride',
        type: 'No-spend',
        dateRange: '18–30 Nov',
        status: 'Upcoming',
        startsInDays: 10,
        isJoined: true,
        isOrganiser: false,
        organiserName: 'Tomas V.',
        organiserAvatar: 'T',
        participantsCount: 12,
        icon: Icons.directions_bus_outlined,
        iconBgColor: const Color(0xFFE1EAF4),
        iconColor: const Color(0xFF4386D9),
        description: 'Walk or cycle instead of paying for public transport or ride shares. Save money and stay active!',
        rules: [
          ChallengeRule(
            description: 'Zero transport expenses per day',
            points: 10,
            type: RuleType.success,
          ),
          ChallengeRule(
            description: 'Paid for ride or transport',
            points: -5,
            type: RuleType.penalty,
          ),
          ChallengeRule(
            description: 'Walked/cycled all 12 days',
            points: 40,
            type: RuleType.bonus,
          ),
        ],
        participants: [
          Participant(
            id: 's3',
            name: 'Sasha',
            avatarLetter: 'S',
            avatarColor: const Color(0xFF9A5BE3),
            points: 0,
            joinedDate: '12 Nov',
            isCurrentUser: true,
          ),
        ],
      ),
      Challenge(
        id: '4',
        title: 'Subscription detox',
        type: 'Category cut',
        dateRange: '1–31 Oct',
        status: 'Finished',
        isJoined: false,
        isOrganiser: false,
        organiserName: 'Laura B.',
        organiserAvatar: 'L',
        participantsCount: 58,
        icon: Icons.music_note_outlined,
        iconBgColor: const Color(0xFFECE3F7),
        iconColor: const Color(0xFF9A5BE3),
        description: 'Audit and cancel unused streaming or app subscriptions for the month of October.',
        rules: [
          ChallengeRule(
            description: 'Reduced category total by 20%',
            points: 20,
            type: RuleType.success,
          ),
          ChallengeRule(
            description: 'Cancelled at least 1 subscription',
            points: 50,
            type: RuleType.bonus,
          ),
        ],
        participants: [],
      ),
    ];
  }
}
