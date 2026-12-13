import 'package:flutter/material.dart';

import '../../../categories/category_store.dart';
import '../../../categories/data/category_service.dart';
import '../../challenge_store.dart';
import '../../data/challenge_service.dart';
import 'edit_challenge_page.dart';
import 'leaderboard_page.dart';
import 'participants_page.dart';

class ChallengeDetailsPage extends StatefulWidget {
  const ChallengeDetailsPage({
    super.key,
    required this.challengeId,
    this.currentUsername,
  });

  final String challengeId;
  final String? currentUsername;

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

  final ChallengeService _challengeService = ChallengeService();
  final CategoryService _categoryService = CategoryService();

  Challenge? challenge;
  bool _isLoading = true;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _loadChallenge();
  }

  Future<void> _loadChallenge() async {
    setState(() {
      challenge = ChallengeStore.getById(widget.challengeId);
      _isLoading = challenge == null;
    });

    try {
      final fetched = await _challengeService.getChallenge(
        widget.challengeId,
        currentUsername: widget.currentUsername,
      );
      if (mounted && fetched != null) {
        setState(() {
          challenge = fetched;
          _isLoading = false;
        });
      }
    } catch (_) {
      // Keep cached store state if offline or request fails
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showJoinTrackedCategoriesDialog(Challenge c) async {
    List<Category> categories = [];
    bool loadingCats = true;
    String? errorText;
    final selectedIds = <int?>{};
    final suggestedNames = c.trackedCategoryNames.map((e) => e.trim().toLowerCase()).toSet();

    await showDialog<void>(
      context: context,
      barrierDismissible: !_isBusy,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            if (loadingCats) {
              _categoryService.list().then((result) {
                if (!context.mounted) return;
                for (final cat in result.categories) {
                  if (suggestedNames.contains(cat.name.trim().toLowerCase())) {
                    selectedIds.add(cat.id);
                  }
                }
                setDialogState(() {
                  categories = result.categories;
                  loadingCats = false;
                });
              }).catchError((err) {
                if (!context.mounted) return;
                setDialogState(() {
                  errorText = err.toString();
                  loadingCats = false;
                });
              });
            }

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              backgroundColor: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          color: greenSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.category_outlined,
                          color: green,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Center(
                      child: Text(
                        'Select tracked categories',
                        style: TextStyle(
                          color: dark,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Center(
                      child: Text(
                        'Choose which of your categories count toward this challenge.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 14,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 240),
                      child: loadingCats
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: CircularProgressIndicator(color: green),
                              ),
                            )
                          : errorText != null
                              ? Center(
                                  child: Text(
                                    errorText!,
                                    style: const TextStyle(color: danger, fontSize: 13),
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : categories.isEmpty
                                  ? const Center(
                                      child: Text(
                                        'No categories available.',
                                        style: TextStyle(color: muted, fontSize: 13),
                                      ),
                                    )
                                  : ListView.separated(
                                      shrinkWrap: true,
                                      itemCount: categories.length,
                                      separatorBuilder: (_, __) => const Divider(color: border, height: 1),
                                      itemBuilder: (context, index) {
                                        final cat = categories[index];
                                        final checked = selectedIds.contains(cat.id);

                                        return InkWell(
                                          borderRadius: BorderRadius.circular(12),
                                          onTap: () {
                                            setDialogState(() {
                                              if (checked) {
                                                selectedIds.remove(cat.id);
                                              } else {
                                                selectedIds.add(cat.id);
                                              }
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    cat.name,
                                                    style: const TextStyle(
                                                      color: dark,
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  width: 22,
                                                  height: 22,
                                                  decoration: BoxDecoration(
                                                    color: checked ? green : Colors.white,
                                                    borderRadius: BorderRadius.circular(6),
                                                    border: Border.all(
                                                      color: checked ? green : border,
                                                      width: 1.5,
                                                    ),
                                                  ),
                                                  child: checked
                                                      ? const Icon(Icons.check, color: Colors.white, size: 15)
                                                      : null,
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: OutlinedButton(
                              onPressed: _isBusy ? null : () => Navigator.pop(dialogContext),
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
                              onPressed: _isBusy || selectedIds.whereType<int>().isEmpty
                                  ? null
                                  : () async {
                                      Navigator.pop(dialogContext);
                                      await _submitJoin(
                                        c,
                                        selectedIds.whereType<int>().toList(),
                                        categories,
                                      );
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: green,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
                                ),
                              ),
                              child: const Text(
                                'Join',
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
      },
    );
  }

  Future<void> _submitJoin(
    Challenge c,
    List<int> selectedIds,
    List<Category> categories,
  ) async {
    setState(() => _isBusy = true);
    final selectedNames = categories
        .where((cat) => selectedIds.contains(cat.id))
        .map((cat) => cat.name.trim())
        .where((name) => name.isNotEmpty)
        .toList();

    try {
      await _challengeService.joinChallenge(
        c.id,
        trackedCategoryIds: selectedIds,
        trackedCategoryNames: selectedNames,
      );
      await _loadChallenge();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Joined challenge.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showWithdrawDialog() {
    showDialog(
      context: context,
      builder: (dialogContext) {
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
                          onPressed: () => Navigator.pop(dialogContext),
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
                                              onPressed: _isBusy
                                                  ? null
                                                  : () async {
                                                      Navigator.pop(dialogContext);
                                                      setState(() => _isBusy = true);
                                                      try {
                                                        await _challengeService.withdrawChallenge(widget.challengeId);
                                                        if (mounted) Navigator.pop(context, true);
                                                      } catch (e) {
                                                        if (mounted) {
                                                          setState(() => _isBusy = false);
                                                          ScaffoldMessenger.of(context).showSnackBar(
                                                            SnackBar(content: Text(e.toString())),
                                                          );
                                                        }
                                                      }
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
    if (challenge?.isOrganiser != true) return;
    showDialog(
      context: context,
      builder: (dialogContext) {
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
                  'All ${challenge?.participantsCount ?? 0} participants will be withdrawn and the leaderboard will be lost. This can’t be undone.',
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
                          onPressed: () => Navigator.pop(dialogContext),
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
                          onPressed: _isBusy
                              ? null
                              : () async {
                                  Navigator.pop(dialogContext);
                                  setState(() => _isBusy = true);
                                  try {
                                    await _challengeService.deleteChallenge(widget.challengeId);
                                    if (mounted) Navigator.pop(context, true);
                                  } catch (e) {
                                    if (mounted) {
                                      setState(() => _isBusy = false);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(e.toString())),
                                      );
                                    }
                                  }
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
    if (challenge == null || !challenge!.isOrganiser) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ParticipantsPage(challengeId: challenge!.id),
      ),
    );
    _loadChallenge();
  }

  void _openEdit() async {
    if (challenge == null || !challenge!.isOrganiser) return;
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => EditChallengePage(
          challenge: challenge!,
          currentUsername: widget.currentUsername,
        ),
      ),
    );
    if (updated == true) {
      _loadChallenge();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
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

    return Scaffold(
          backgroundColor: background,
          body: SafeArea(
            child: Column(
              children: [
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
                          onPressed: _isBusy ? null : _showDeleteDialog,
                          icon: const Icon(Icons.delete_outline, color: danger, size: 24),
                        ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                                c.dateRange,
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
                            height: 48,
                            child: OutlinedButton(
                              onPressed: _openLeaderboard,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: border),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(24),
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
                        if (c.isOrganiser) ...[
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton(
                                onPressed: _openParticipants,
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: border),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(24),
                                  ),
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
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (c.isOrganiser)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _isBusy ? null : _openEdit,
                          style: FilledButton.styleFrom(
                            backgroundColor: green,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text(
                            'Edit Challenge',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      )
                    else if (c.isJoined)
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton(
                          onPressed: _isBusy ? null : _showWithdrawDialog,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: danger),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text(
                            'Withdraw',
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
                        height: 50,
                        child: FilledButton(
                          onPressed: _isBusy ? null : () => _showJoinTrackedCategoriesDialog(c),
                          style: FilledButton.styleFrom(
                            backgroundColor: green,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text(
                            'Join Challenge',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    if (c.description.isNotEmpty) ...[
                      const Text(
                        'About',
                        style: TextStyle(
                          color: dark,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        c.description,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (c.rules.isNotEmpty) ...[
                      const Text(
                        'Rules',
                        style: TextStyle(
                          color: dark,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ...c.rules.map(_buildRuleRow),
                      const SizedBox(height: 24),
                    ],
                  ],
                ),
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
    final isSuccess = rule.type == RuleType.success;
    final badgeBg = isSuccess ? greenSoft : dangerSoft;
    final badgeFg = isSuccess ? green : danger;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border.withValues(alpha: 0.6)),
      ),
      child: Row(
        children: [
          Icon(
            isSuccess ? Icons.check_circle_outline : Icons.warning_amber_rounded,
            color: badgeFg,
            size: 22,
          ),
          const SizedBox(width: 12),
Expanded(
          child: Text(
            rule.description,
            style: const TextStyle(color: dark, fontSize: 14),
          ),
        ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              rule.formattedPoints,
              style: TextStyle(
                color: badgeFg,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}