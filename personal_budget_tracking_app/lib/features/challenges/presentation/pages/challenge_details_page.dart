import 'package:flutter/material.dart';

import '../../challenge_store.dart';
import 'edit_challenge_page.dart';
import 'leaderboard_page.dart';
import 'participants_page.dart';

class ChallengeDetailsPage extends StatefulWidget {
  const ChallengeDetailsPage({super.key, required this.challengeId});

  final String challengeId;

  @override
  State<ChallengeDetailsPage> createState() => _ChallengeDetailsPageState();
}

class _ChallengeDetailsPageState extends State<ChallengeDetailsPage> {
  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);
  static const danger = Color(0xFFD14343);
  static const dangerSoft = Color(0xFFFDECEC);

  late Challenge? challenge;

  @override
  void initState() {
    super.initState();
    _loadChallenge();
  }

  void _loadChallenge() {
    challenge = ChallengeStore.getById(widget.challengeId);
  }

  void _showWithdrawDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: dangerSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.logout, color: danger, size: 26),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Withdraw from challenge?',
                  style: TextStyle(
                    color: dark,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                const Text(
                  'You’ll be removed from the participant list and the leaderboard. You can sign up again before it starts.',
                  style: TextStyle(color: muted, fontSize: 14, height: 1.4),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Stay',
                            style: TextStyle(
                              color: dark,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.pop(context); // close dialog
                            ChallengeStore.withdrawChallenge(
                              widget.challengeId,
                            );
                            Navigator.pop(context); // back to list
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: danger,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Withdraw',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showDeleteDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: dangerSoft,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: danger,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Delete this challenge?',
                  style: TextStyle(
                    color: dark,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'All ${challenge?.participantsCount ?? 41} participants will be withdrawn and the leaderboard will be lost. This can’t be undone.',
                  style: const TextStyle(
                    color: muted,
                    fontSize: 14,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              color: dark,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: () {
                            Navigator.pop(context); // close dialog
                            ChallengeStore.deleteChallenge(widget.challengeId);
                            Navigator.pop(context); // back to list
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: danger,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: const Text(
                            'Delete',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openLeaderboard() {
    if (challenge == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LeaderboardPage(challengeId: challenge!.id),
      ),
    );
  }

  void _openParticipants() async {
    if (challenge == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ParticipantsPage(challengeId: challenge!.id),
      ),
    );
    setState(() {
      _loadChallenge();
    });
  }

  void _openEdit() async {
    if (challenge == null) return;
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditChallengePage(challenge: challenge!),
      ),
    );
    if (updated == true) {
      setState(() {
        _loadChallenge();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (challenge == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(backgroundColor: background),
        body: const Center(child: Text('Challenge not found')),
      );
    }

    final c = challenge!;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            // Header bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const Spacer(),
                  if (c.isOrganiser)
                    IconButton(
                      onPressed: _showDeleteDialog,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: danger,
                        size: 24,
                      ),
                    ),
                ],
              ),
            ),

            // Scrollable Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title & Icon Header
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: c.iconBgColor,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(c.icon, color: c.iconColor, size: 28),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.title,
                                style: const TextStyle(
                                  color: dark,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _buildTag(
                                    c.status,
                                    const Color(0xFFE3EDFB),
                                    const Color(0xFF3B7DD8),
                                  ),
                                  const SizedBox(width: 8),
                                  _buildTag(
                                    c.type,
                                    const Color(0xFFEBEFEF),
                                    muted,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Signed Up Banner
                    if (c.isJoined) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDF2EA),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.emoji_events_outlined,
                              color: green,
                              size: 22,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                c.startsInDays != null
                                    ? 'You’re signed up · starts in ${c.startsInDays} days'
                                    : 'You’re signed up for this challenge',
                                style: const TextStyle(
                                  color: green,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Organiser & Dates Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: border.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline,
                                color: muted,
                                size: 20,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Organiser',
                                style: TextStyle(color: muted, fontSize: 14),
                              ),
                              const Spacer(),
                              CircleAvatar(
                                radius: 14,
                                backgroundColor: const Color(0xFFD6577F),
                                child: Text(
                                  c.organiserAvatar,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                c.organiserName,
                                style: const TextStyle(
                                  color: dark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Divider(color: border, height: 1),
                          ),
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                color: muted,
                                size: 18,
                              ),
                              const SizedBox(width: 10),
                              const Text(
                                'Dates',
                                style: TextStyle(color: muted, fontSize: 14),
                              ),
                              const Spacer(),
                              Text(
                                '${c.startDate} – ${c.endDate}',
                                style: const TextStyle(
                                  color: dark,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // About Section
                    const Text(
                      'About',
                      style: TextStyle(
                        color: dark,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      c.description,
                      style: const TextStyle(
                        color: dark,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Rules & points Section
                    const Text(
                      'Rules & points',
                      style: TextStyle(
                        color: dark,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...c.rules.map((rule) => _buildRuleRow(rule)),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),

            // Bottom Actions Area
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(color: background),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: _openLeaderboard,
                    icon: const Icon(
                      Icons.bar_chart_outlined,
                      color: green,
                      size: 20,
                    ),
                    label: const Text(
                      'View leaderboard',
                      style: TextStyle(
                        color: green,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (c.isOrganiser)
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 52,
                            child: OutlinedButton.icon(
                              onPressed: _openParticipants,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(26),
                                ),
                              ),
                              icon: const Icon(
                                Icons.people_outline,
                                color: dark,
                                size: 20,
                              ),
                              label: const Text(
                                'Participants',
                                style: TextStyle(
                                  color: dark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              onPressed: _openEdit,
                              style: FilledButton.styleFrom(
                                backgroundColor: green,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(26),
                                ),
                              ),
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                              label: const Text(
                                'Edit',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (c.isJoined)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: _showWithdrawDialog,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFBEAEA),
                          foregroundColor: danger,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        icon: const Icon(Icons.logout, color: danger, size: 20),
                        label: const Text(
                          'Withdraw from challenge',
                          style: TextStyle(
                            color: danger,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () {
                          setState(() {
                            ChallengeStore.joinChallenge(c.id);
                            _loadChallenge();
                          });
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: const Text(
                          'Join challenge',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildRuleRow(ChallengeRule rule) {
    Widget icon;
    if (rule.type == RuleType.success) {
      icon = const Icon(Icons.check, color: green, size: 18);
    } else if (rule.type == RuleType.penalty) {
      icon = const Icon(Icons.close, color: danger, size: 18);
    } else {
      icon = const Icon(Icons.emoji_events_outlined, color: green, size: 18);
    }

    final pointsColor = rule.points > 0 ? green : danger;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              rule.description,
              style: const TextStyle(color: dark, fontSize: 14),
            ),
          ),
          Text(
            rule.formattedPoints,
            style: TextStyle(
              color: pointsColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
