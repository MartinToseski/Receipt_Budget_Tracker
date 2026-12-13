import 'package:flutter/material.dart';

import '../../challenge_store.dart';

class ParticipantsPage extends StatefulWidget {
  const ParticipantsPage({super.key, required this.challengeId});

  final String challengeId;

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

  late Challenge? challenge;
  final TextEditingController _searchController = TextEditingController();
  bool filterFlaggedOnly = false;
  final Set<String> selectedParticipantIds = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    challenge = ChallengeStore.getById(widget.challengeId);
    if (challenge != null) {
      for (final p in challenge!.participants) {
        if (p.isSelected) {
          selectedParticipantIds.add(p.id);
        }
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Participant> get filteredParticipants {
    if (challenge == null) return [];
    final query = _searchController.text.trim().toLowerCase();
    return challenge!.participants.where((p) {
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
    setState(() {
      if (selectedParticipantIds.contains(id)) {
        selectedParticipantIds.remove(id);
      } else {
        selectedParticipantIds.add(id);
      }
    });
  }

  void _removeSelected() {
    if (selectedParticipantIds.isEmpty) return;
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            'Remove ${selectedParticipantIds.length} participant(s)?',
          ),
          content: const Text(
            'Selected participants will be removed from this challenge.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                ChallengeStore.removeParticipants(
                  widget.challengeId,
                  selectedParticipantIds.toList(),
                );
                setState(() {
                  selectedParticipantIds.clear();
                  _loadData();
                });
              },
              child: const Text('Remove', style: TextStyle(color: danger)),
            ),
          ],
        );
      },
    );
  }

  void _sendWarning() {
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
    if (challenge == null) {
      return Scaffold(
        backgroundColor: background,
        appBar: AppBar(backgroundColor: background),
        body: const Center(child: Text('Challenge not found')),
      );
    }

    final c = challenge!;
    final participants = filteredParticipants;
    final flaggedCount = c.participants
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
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const SizedBox(width: 4),
                  Column(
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
                        '${c.title} · ${c.participantsCount} people',
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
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
                            'All ${c.participants.length}',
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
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
                      return _buildParticipantRow(p, isSelected);
                    },
                  ),
                ),
              ),
            ),

            // Sticky Bottom Action Bar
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
                        onPressed: _sendWarning,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        icon: const Icon(
                          Icons.warning_amber_rounded,
                          color: dark,
                          size: 20,
                        ),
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: selectedParticipantIds.isEmpty
                            ? null
                            : _removeSelected,
                        style: FilledButton.styleFrom(
                          backgroundColor: danger,
                          disabledBackgroundColor: danger.withValues(
                            alpha: 0.4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          size: 20,
                        ),
                        label: Text(
                          selectedParticipantIds.isEmpty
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

  Widget _buildParticipantRow(Participant p, bool isSelected) {
    return InkWell(
      onTap: () => _toggleSelection(p.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // Checkbox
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
                    '${p.points} pts · joined ${p.joinedDate}',
                    style: const TextStyle(color: muted, fontSize: 13),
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
