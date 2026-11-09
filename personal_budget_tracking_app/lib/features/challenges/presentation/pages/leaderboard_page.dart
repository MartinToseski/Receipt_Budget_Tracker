import 'package:flutter/material.dart';

import '../../challenge_store.dart';

class LeaderboardPage extends StatelessWidget {
  const LeaderboardPage({
    super.key,
    required this.challengeId,
  });

  final String challengeId;

  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);
  static const danger = Color(0xFFD14343);
  static const dangerSoft = Color(0xFFFDECEC);

  @override
  Widget build(BuildContext context) {
    final challenge = ChallengeStore.getById(challengeId);
    final participants = challenge != null
        ? List<Participant>.from(challenge.participants)
        : <Participant>[];

    participants.sort((a, b) => b.points.compareTo(a.points));

    final rank1 = participants.isNotEmpty ? participants[0] : null;
    final rank2 = participants.length > 1 ? participants[1] : null;
    final rank3 = participants.length > 2 ? participants[2] : null;

    final remainingParticipants = participants.length > 2
        ? participants.sublist(2)
        : participants;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const SizedBox(width: 4),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Leaderboard',
                        style: TextStyle(
                          color: dark,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (challenge != null)
                        Text(
                          '${challenge.title} · Day ${challenge.currentDay ?? 4} of ${challenge.totalDays ?? 7}',
                          style: const TextStyle(
                            color: muted,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    // Podium View
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Rank 2 (Left)
                        if (rank2 != null)
                          _buildPodiumColumn(
                            rank: 2,
                            participant: rank2,
                            barHeight: 90,
                            barColor: greenSoft,
                            textColor: green,
                          )
                        else
                          const SizedBox(width: 90),

                        const SizedBox(width: 12),

                        // Rank 1 (Center)
                        if (rank1 != null)
                          _buildPodiumColumn(
                            rank: 1,
                            participant: rank1,
                            barHeight: 130,
                            barColor: green,
                            textColor: Colors.white,
                          )
                        else
                          const SizedBox(width: 100),

                        const SizedBox(width: 12),

                        // Rank 3 (Right)
                        if (rank3 != null)
                          _buildPodiumColumn(
                            rank: 3,
                            participant: rank3,
                            barHeight: 70,
                            barColor: greenSoft,
                            textColor: green,
                          )
                        else
                          const SizedBox(width: 90),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Remaining List
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: border.withValues(alpha: 0.6)),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: remainingParticipants.length,
                        separatorBuilder: (context, index) => const Divider(
                          color: Color(0xFFF0F4F2),
                          height: 1,
                          indent: 16,
                          endIndent: 16,
                        ),
                        itemBuilder: (context, index) {
                          final p = remainingParticipants[index];
                          final rankNumber = participants.indexOf(p) + 1;
                          return _buildLeaderboardRow(rankNumber, p);
                        },
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Privacy Note
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock_outline, size: 16, color: muted),
                        SizedBox(width: 6),
                        Text(
                          'Only points are shared — your purchases stay private.',
                          style: TextStyle(
                            color: muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPodiumColumn({
    required int rank,
    required Participant participant,
    required double barHeight,
    required Color barColor,
    required Color textColor,
  }) {
    return Column(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: participant.avatarColor,
          child: Text(
            participant.avatarLetter,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          participant.name,
          style: const TextStyle(
            color: dark,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        Text(
          '${participant.points} pts',
          style: const TextStyle(
            color: muted,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: 90,
          height: barHeight,
          decoration: BoxDecoration(
            color: barColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$rank',
            style: TextStyle(
              color: textColor,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardRow(int rank, Participant p) {
    final isUser = p.isCurrentUser;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isUser ? const Color(0xFFDCEDE5).withValues(alpha: 0.6) : Colors.transparent,
        borderRadius: isUser ? BorderRadius.circular(16) : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$rank',
              style: const TextStyle(
                color: muted,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 18,
            backgroundColor: p.avatarColor,
            child: Text(
              p.avatarLetter,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Text(
                  isUser ? '${p.name} (you)' : p.name,
                  style: TextStyle(
                    color: dark,
                    fontWeight: isUser ? FontWeight.bold : FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                if (p.isBrokeRule) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: dangerSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.outlined_flag, color: danger, size: 13),
                        SizedBox(width: 3),
                        Text(
                          'Broke rule',
                          style: TextStyle(
                            color: danger,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '${p.points}',
            style: const TextStyle(
              color: dark,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}
