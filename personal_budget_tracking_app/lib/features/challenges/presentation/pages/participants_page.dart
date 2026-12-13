import 'package:flutter/material.dart';

import '../../challenge_store.dart';
import '../../data/challenge_service.dart';

class ParticipantsPage extends StatefulWidget {
  const ParticipantsPage({
    super.key,
    required this.challengeId,
    this.currentUsername,
  });

  final String challengeId;
  final String? currentUsername;

  @override
  State<ParticipantsPage> createState() => _ParticipantsPageState();
}

class _ParticipantsPageState extends State<ParticipantsPage> {
  static const green = Color(0xFF08785C);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);
  static const danger = Color(0xFFD14343);
  static const dangerSoft = Color(0xFFFDECEC);

  final ChallengeService _challengeService = ChallengeService();
  final TextEditingController _searchController = TextEditingController();

  Challenge? challenge;
  List<Participant> _participants = [];
  bool filterFlaggedOnly = false;
  bool _isLoading = true;
  bool _isRemoving = false;
  String? _errorMessage;
  final Set<String> selectedParticipantIds = {};

  @override
  void initState() {
    super.initState();
    _loadData(showSpinner: true);
  }

  Future<void> _loadData({bool showSpinner = false}) async {
    final cached = ChallengeStore.getById(widget.challengeId);
    setState(() {
      challenge = cached;
      if (cached != null) {
        _participants = List<Participant>.from(cached.participants);
        for (final p in cached.participants) {
          if (p.isSelected) {
            selectedParticipantIds.add(p.id);
          }
        }
      }
      if (showSpinner && _participants.isEmpty) {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final refreshedChallenge = await _challengeService.getChallenge(
        widget.challengeId,
        currentUsername: widget.currentUsername,
      );
      final entries = await _challengeService.getLeaderboard(
        widget.challengeId,
        currentUsername: widget.currentUsername,
      );
      if (mounted) {
        setState(() {
          challenge = refreshedChallenge ?? challenge;
          _participants = entries;
          selectedParticipantIds.removeWhere(
            (id) => !entries.any((p) => p.id == id),
          );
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
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Participant> get filteredParticipants {
    final query = _searchController.text.trim().toLowerCase();
    return _participants.where((p) {
      if (filterFlaggedOnly && p.breaksCount == 0 && !p.isBrokeRule) {
        return false;
      }
      if (query.isNotEmpty && !p.name.toLowerCase().contains(query)) {
        return false;
      }
      return true;
    }).toList();
  }

  void _toggleSelection(String id) {
    if (challenge?.isOrganiser != true || _isRemoving) return;
    setState(() {
      if (selectedParticipantIds.contains(id)) {
        selectedParticipantIds.remove(id);
      } else {
        selectedParticipantIds.add(id);
      }
    });
  }

void _removeSelected() {
    if (challenge?.isOrganiser != true ||
        selectedParticipantIds.isEmpty ||
        _isRemoving) {
      return;
    }

    final idsToRemove = selectedParticipantIds.toList();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Remove ${idsToRemove.length} participant(s)?'),
          content: const Text(
            'Selected participants will be removed from this challenge.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                setState(() => _isRemoving = true);

                final removedIds = <String>[];
                String? failureMessage;

                for (final participantId in idsToRemove) {
                  Participant? match;
                  for (final p in _participants) {
                    if (p.id == participantId) {
                      match = p;
                      break;
                    }
                  }
                  final targetId = match?.id ?? participantId;
                  try {
                    await _challengeService.removeParticipant(
                      widget.challengeId,
                      targetId,
                    );
                    removedIds.add(participantId);
                  } catch (e) {
                    failureMessage = e
                        .toString()
                        .replaceFirst('ChallengeApiException: ', '');
                    break;
                  }
                }

                if (!mounted) return;

                final refreshedChallenge = await _challengeService
                    .getChallenge(
                      widget.challengeId,
                      currentUsername: widget.currentUsername,
                    )
                    .catchError((_) => challenge);

                if (!mounted) return;

                setState(() {
                  _isRemoving = false;
                  _participants.removeWhere((p) => removedIds.contains(p.id));
                  selectedParticipantIds.removeAll(removedIds);
                  if (refreshedChallenge != null) {
                    challenge = refreshedChallenge;
                  } else if (challenge != null) {
                    challenge!.participants
                      ..removeWhere((p) => removedIds.contains(p.id))
                      ..length;
                    challenge!.participantsCount = _participants.length;
                  }
                });

                if (failureMessage != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(failureMessage),
                      backgroundColor: danger,
                    ),
                  );
                } else if (removedIds.isNotEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Removed ${removedIds.length} participant(s).',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Remove', style: TextStyle(color: danger)),
            ),
          ],
        );
      },
    );
  }

  void _sendWarning() {
    if (challenge?.isOrganiser != true) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Warning sent to ${selectedParticipantIds.isEmpty ? "flagged participants" : "${selectedParticipantIds.length} participant(s)"}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && challenge == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(backgroundColor: background, elevation: 0),
        body: const Center(child: CircularProgressIndicator(color: green)),
      );
    }

    if (challenge == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(backgroundColor: background),
        body: const Center(child: Text('Challenge not found')),
      );
    }

    final c = challenge!;
    final isOrganiser = c.isOrganiser;
    final participants = filteredParticipants;
    final flaggedCount = _participants
        .where((p) => p.breaksCount > 0 || p.isBrokeRule)
        .length;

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
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
const Text(
                          'Participants',
                          style: TextStyle(
                            color: dark,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${c.title} · ${_participants.length} people',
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

            // Search Bar & Filter Chips
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Column(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Search participants',
                        hintStyle: TextStyle(color: muted, fontSize: 15),
                        prefixIcon: Icon(Icons.search, color: muted, size: 22),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => filterFlaggedOnly = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: !filterFlaggedOnly ? green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: !filterFlaggedOnly
                                ? null
                                : Border.all(color: border),
                          ),
                          child: Text(
                            'All ${_participants.length}',
                            style: TextStyle(
                              color: !filterFlaggedOnly ? Colors.white : dark,
                              fontWeight: !filterFlaggedOnly
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(() => filterFlaggedOnly = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: filterFlaggedOnly ? green : Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: filterFlaggedOnly
                                ? null
                                : Border.all(color: border),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.outlined_flag,
                                size: 16,
                                color: filterFlaggedOnly ? Colors.white : dark,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Flagged $flaggedCount',
                                style: TextStyle(
                                  color: filterFlaggedOnly
                                      ? Colors.white
                                      : dark,
                                  fontWeight: filterFlaggedOnly
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

// Participant List
            Expanded(
              child: RefreshIndicator(
                color: green,
                onRefresh: () => _loadData(showSpinner: false),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: green))
                    : _errorMessage != null && participants.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 100),
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Column(
                                    children: [
                                      Text(
                                        _errorMessage!,
                                        style: const TextStyle(color: muted, fontSize: 14),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      FilledButton(
                                        onPressed: () => _loadData(showSpinner: true),
                                        style: FilledButton.styleFrom(backgroundColor: green),
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : participants.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 120),
                                  Center(
                                    child: Text(
                                      'No participants found.',
                                      style: TextStyle(color: muted, fontSize: 15),
                                    ),
                                  ),
                                ],
                              )
                            : SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: border.withValues(alpha: 0.6)),
                                  ),
                                  child: ListView.separated(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemCount: participants.length,
                                    separatorBuilder: (context, index) => const Divider(
                                      color: Color(0xFFF0F4F2),
                                      height: 1,
                                      indent: 52,
                                      endIndent: 16,
                                    ),
                                    itemBuilder: (context, index) {
                                      final p = participants[index];
                                      final isSelected = selectedParticipantIds.contains(p.id);
                                      return _buildParticipantRow(p, isSelected, isOrganiser);
                                    },
                                  ),
                                ),
                              ),
              ),
            ),

// Sticky Bottom Action Bar (Organiser only)
            if (isOrganiser)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _isRemoving ? null : _sendWarning,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          icon: const Icon(Icons.warning_amber_rounded, color: dark, size: 20),
                          label: const Text(
                            'Send warning',
                            style: TextStyle(
                              color: dark,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
                  ),
const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: (selectedParticipantIds.isEmpty || _isRemoving)
                              ? null
                              : _removeSelected,
                          style: FilledButton.styleFrom(
                            backgroundColor: danger,
                            disabledBackgroundColor: danger.withValues(alpha: 0.4),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          icon: _isRemoving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.delete_outline, color: Colors.white, size: 20),
                          label: Text(
                            _isRemoving
                                ? 'Removing...'
                                : selectedParticipantIds.isEmpty
                                    ? 'Remove'
                                    : 'Remove ${selectedParticipantIds.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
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

  Widget _buildParticipantRow(Participant p, bool isSelected, bool isOrganiser) {
    return InkWell(
      onTap: isOrganiser ? () => _toggleSelection(p.id) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (isOrganiser) ...[
              GestureDetector(
                onTap: () => _toggleSelection(p.id),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: isSelected ? danger : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSelected ? danger : const Color(0xFFC8D3CE),
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 16)
                      : null,
                ),
              ),
              const SizedBox(width: 14),
            ],

            // Avatar
            CircleAvatar(
              radius: 20,
              backgroundColor: p.avatarColor,
              child: Text(
                p.avatarLetter,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Name & Points/Date
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    style: const TextStyle(
                      color: dark,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
const SizedBox(height: 2),
                  Text(
                    p.joinedDate.isNotEmpty
                        ? '${p.points} pts · joined ${p.joinedDate}'
                        : '${p.points} pts',
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),

            // Flag Tag if breaks
            if (p.breaksCount > 0)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: dangerSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.outlined_flag, color: danger, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${p.breaksCount} breaks',
                      style: const TextStyle(
                        color: danger,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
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
}