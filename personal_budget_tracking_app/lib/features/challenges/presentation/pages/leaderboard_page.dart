import 'package:flutter/material.dart';

import '../../challenge_store.dart';
import '../services/challenge_service.dart';

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({
    super.key,
    required this.challengeId,
    this.currentUsername,
  });

  final String challengeId;
  final String? currentUsername;

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);
  static const danger = Color(0xFFD14343);
  static const dangerSoft = Color(0xFFFDECEC);

  final ChallengeService _challengeService = ChallengeService();

  Challenge? _challenge;
  List<Participant> _participants = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLeaderboard(showSpinner: true);
  }

  Future<void> _loadLeaderboard({bool showSpinner = false}) async {
    final cachedChallenge = ChallengeStore.getById(widget.challengeId);
    final cachedList = cachedChallenge != null
        ? List<Participant>.from(cachedChallenge.participants)
        : <Participant>[];

    setState(() {
      _challenge = cachedChallenge;
      if (cachedList.isNotEmpty && _participants.isEmpty) {
        _participants = cachedList;
      }
      if (showSpinner && _participants.isEmpty) {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      await _challengeService.getChallenge(
        widget.challengeId,
        currentUsername: widget.currentUsername,
      );
      final entries = await _challengeService.getLeaderboard(
        widget.challengeId,
        currentUsername: widget.currentUsername,
      );
      if (mounted) {
        setState(() {
          _challenge = ChallengeStore.getById(widget.challengeId) ?? _challenge;
          _participants = entries;
          _isLoading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (_participants.isEmpty) {
            _errorMessage = e.toString();
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sorted = List<Participant>.from(_participants)
      ..sort((a, b) => b.points.compareTo(a.points));

    final rank1 = sorted.isNotEmpty ? sorted[0] : null;
    final rank2 = sorted.length > 1 ? sorted[1] : null;
    final rank3 = sorted.length > 2 ? sorted[2] : null;

    final remainingParticipants = sorted.length > 2
        ? sorted.sublist(2)
        : sorted;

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
                  Expanded(
                    child: Column(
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
                        if (_challenge != null)
                          Text(
                            _challenge!.currentDay != null && _challenge!.totalDays != null
                                ? '${_challenge!.title} · Day ${_challenge!.currentDay} of ${_challenge!.totalDays}'
                                : _challenge!.title,
                            style: const TextStyle(
                              color: muted,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: RefreshIndicator(
                color: green,
                onRefresh: () => _loadLeaderboard(showSpinner: false),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: green))
                    : _errorMessage != null && sorted.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 120),
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Column(
                                    children: [
                                      const Icon(Icons.leaderboard_outlined, size: 44, color: muted),
                                      const SizedBox(height: 12),
                                      Text(
                                        _errorMessage!,
                                        style: const TextStyle(color: muted, fontSize: 14),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton(
                                        onPressed: () => _loadLeaderboard(showSpinner: true),
                                        style: FilledButton.styleFrom(backgroundColor: green),
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : sorted.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 140),
                                  Center(
                                    child: Text(
                                      'No participants on the leaderboard yet.',
                                      style: TextStyle(color: muted, fontSize: 15),
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                child: Column(
                                  children: [
                                    const SizedBox(height: 12),
                                    // Podium View
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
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
                                          final rankNumber = sorted.indexOf(p) + 1;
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
          style: const TextStyle(color: muted, fontSize: 12),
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
        color: isUser
            ? const Color(0xFFDCEDE5).withValues(alpha: 0.6)
            : Colors.transparent,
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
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