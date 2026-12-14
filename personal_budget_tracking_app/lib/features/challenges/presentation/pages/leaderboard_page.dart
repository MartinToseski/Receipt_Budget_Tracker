import 'package:flutter/material.dart';

import '../../../auth/presentation/pages/login_page.dart';
import '../../challenge_store.dart';
import '../../data/challenge_service.dart';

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
  static const warningAmber = Color(0xFFB45309);
  static const warningSoft = Color(0xFFFEF3C7);
  static const warningBorder = Color(0xFFF59E0B);

  final ChallengeService _challengeService = ChallengeService();

  Challenge? _challenge;
  List<Participant> _participants = const [];
  bool _isLoading = true;
  String? _errorMessage;

  String? get _effectiveUsername =>
      widget.currentUsername ??
      LoginPage.currentUsername ??
      LoginPage.currentEmail;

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
        currentUsername: _effectiveUsername,
      );
      final entries = await _challengeService.getLeaderboard(
        widget.challengeId,
        currentUsername: _effectiveUsername,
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

  int _strikesFor(Participant p) => p.breaksCount;

  bool _isFailed(Participant p) => p.status.trim().toLowerCase() == 'failed';

  bool _hasStrikeWarning(Participant p) => _isFailed(p) || _strikesFor(p) > 0;

  bool _isCurrentUserEntry(Participant p) {
    if (p.isCurrentUser) return true;
    final candidates = [
      widget.currentUsername,
      LoginPage.currentUsername,
      LoginPage.currentEmail,
    ]
        .whereType<String>()
        .map((s) => s.trim().toLowerCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    if (candidates.isEmpty) return false;
    return candidates.contains(p.name.trim().toLowerCase()) ||
        candidates.contains(p.username.trim().toLowerCase());
  }

  Participant? _findCurrentUserParticipant(List<Participant> entries) {
    for (final p in entries) {
      if (_isCurrentUserEntry(p)) return p;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final sorted = List<Participant>.from(_participants)
      ..sort((a, b) {
        final aFailed = _isFailed(a) ? 1 : 0;
        final bFailed = _isFailed(b) ? 1 : 0;
        if (aFailed != bFailed) return aFailed.compareTo(bFailed);
        return b.points.compareTo(a.points);
      });

    final rank1 = sorted.isNotEmpty ? sorted[0] : null;
    final rank2 = sorted.length > 1 ? sorted[1] : null;
    final rank3 = sorted.length > 2 ? sorted[2] : null;

    final currentUserEntry = _findCurrentUserParticipant(sorted);
    final showUserStrikeWarning =
        currentUserEntry != null && _hasStrikeWarning(currentUserEntry);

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
                            _challenge!.currentDay != null &&
                                    _challenge!.totalDays != null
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
                                      const Icon(
                                        Icons.leaderboard_outlined,
                                        size: 44,
                                        color: muted,
                                      ),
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
                                    if (showUserStrikeWarning) ...[
                                      const SizedBox(height: 8),
                                      _buildStrikeWarningBanner(currentUserEntry),
                                    ],
                                    const SizedBox(height: 12),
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
                                        border: Border.all(
                                          color: border.withValues(alpha: 0.6),
                                        ),
                                      ),
                                      child: ListView.separated(
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        itemCount: sorted.length,
                                        separatorBuilder: (context, index) => const Divider(
                                          color: Color(0xFFF0F4F2),
                                          height: 1,
                                          indent: 16,
                                          endIndent: 16,
                                        ),
                                        itemBuilder: (context, index) {
                                          return _buildLeaderboardRow(index + 1, sorted[index]);
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 24),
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

  Widget _buildStrikeWarningBanner(Participant user) {
    final strikes = _strikesFor(user);
    final maxStrikes = _challenge?.maxStrikes;
    final failed = _isFailed(user);
    final bg = failed ? dangerSoft : warningSoft;
    final fg = failed ? danger : warningAmber;
    final strikeLabel = strikes == 1 ? '1 strike' : '$strikes strikes';
    final limitText =
        maxStrikes != null && maxStrikes > 0 ? ' (max $maxStrikes)' : '';

    final String message;
    if (failed) {
      message = strikes > 0
          ? 'Challenge failed: You exceeded the strike limit with $strikeLabel$limitText.'
          : 'Challenge failed: This challenge is marked as failed.';
    } else if (maxStrikes != null && maxStrikes > 0 && strikes >= maxStrikes) {
      message =
          'Strike warning: You have $strikeLabel$limitText. One more violation after max strikes will fail the challenge.';
    } else {
      message = 'Strike warning: You currently have $strikeLabel$limitText.';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: failed
              ? danger.withValues(alpha: 0.45)
              : warningBorder.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            failed ? Icons.cancel_outlined : Icons.warning_amber_rounded,
            color: fg,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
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
    final failed = _isFailed(participant);

    return Column(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: failed ? danger : participant.avatarColor,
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
        if (failed) ...[
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: dangerSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Text(
              'Failed',
              style: TextStyle(
                color: danger,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ] else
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
            color: failed ? dangerSoft : barColor,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            '$rank',
            style: TextStyle(
              color: failed ? danger : textColor,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeaderboardRow(int rank, Participant p) {
    final isUser = _isCurrentUserEntry(p);
    final strikes = _strikesFor(p);
    final failed = _isFailed(p);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: failed
            ? dangerSoft.withValues(alpha: 0.45)
            : isUser
                ? const Color(0xFFDCEDE5).withValues(alpha: 0.6)
                : Colors.transparent,
        borderRadius: (isUser || failed) ? BorderRadius.circular(16) : null,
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
            backgroundColor: failed ? danger : p.avatarColor,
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
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Text(
                  isUser ? '${p.name} (you)' : p.name,
                  style: TextStyle(
                    color: dark,
                    fontWeight: isUser ? FontWeight.bold : FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                if (strikes > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: warningSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      strikes == 1 ? '1 strike' : '$strikes strikes',
                      style: const TextStyle(
                        color: warningAmber,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                if (failed)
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
                        Icon(Icons.cancel_outlined, color: danger, size: 13),
                        SizedBox(width: 3),
                        Text(
                          'Failed',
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
            ),
          ),
          Text(
            '${p.points}',
            style: TextStyle(
              color: failed ? danger : dark,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}