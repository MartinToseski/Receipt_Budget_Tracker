import 'package:flutter/material.dart';

import '../../../../core/widgets/user_profile_avatar.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../../../categories/presentation/pages/categories_page.dart';
import '../../../expense_input/presentation/pages/expense_list_page.dart';
import '../../../expense_input/presentation/pages/scan_receipt_page.dart';
import '../../../insights/presentation/pages/insights_page.dart';
import '../../challenge_store.dart';
import '../../data/challenge_service.dart';
import 'challenge_details_page.dart';
import 'create_challenge_page.dart';
import '../../../../core/widgets/app_bottom_nav.dart';

class ChallengesPage extends StatefulWidget {
  const ChallengesPage({
    super.key,
    this.currentUsername,
    this.isOrganiser = false,
  });

  final String? currentUsername;
  final bool isOrganiser;

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);

  final ChallengeService _challengeService = ChallengeService();

  String selectedFilter = 'All';
  String? selectedStatus;
  String? selectedType;
  String? _searchQuery;
  bool _isSearching = false;
  bool _isLoading = true;
  String? _errorMessage;

  final TextEditingController _searchController = TextEditingController();

  String? get _effectiveUsername =>
      widget.currentUsername ??
      LoginPage.currentUsername ??
      LoginPage.currentEmail;

  bool get _canCreateChallenge =>
      widget.isOrganiser ||
      LoginPage.isOrganiser ||
      ChallengeStore.challenges.any((c) => c.isOrganiser);

  @override
  void initState() {
    super.initState();
    _loadChallenges();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String? _apiStatusFilter() {
    switch (selectedStatus) {
      case 'Upcoming':
        return 'upcoming';
      case 'Active':
        return 'active';
      case 'Finished':
        return 'past';
      default:
        return null;
    }
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return _dateOnly(value);
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    return parsed != null ? _dateOnly(parsed) : null;
  }

  String _computedStatus(Challenge c) {
    final today = _dateOnly(DateTime.now());
    final start = _parseDate(c.startDate);
    final end = _parseDate(c.endDate);

    if (start != null && today.isBefore(start)) {
      return 'Upcoming';
    }
    if (end != null && today.isAfter(end)) {
      return 'Finished';
    }
    return 'Active';
  }

  String _normalizedTypeKey(String? rawType) {
    final normalized = (rawType ?? '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s_-]+'), '');

    switch (normalized) {
      case 'nospend':
      case 'zerospend':
        return 'zero_spend';
      case 'budgetlimit':
      case 'budgetcap':
        return 'budget_cap';
      default:
        return normalized;
    }
  }

  bool _matchesTypeFilter(Challenge c, String filterLabel) {
    return _normalizedTypeKey(c.type) == _normalizedTypeKey(filterLabel);
  }

  Future<void> _loadChallenges({bool showSpinnerIfEmpty = true}) async {
    if (showSpinnerIfEmpty && ChallengeStore.challenges.isEmpty) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    } else {
      setState(() => _errorMessage = null);
    }

    try {
      await _challengeService.listChallenges(
        status: _apiStatusFilter(),
        currentUsername: _effectiveUsername,
      );
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          if (ChallengeStore.challenges.isEmpty) {
            _errorMessage = e.toString();
          }
        });
      }
    }
  }

  List<Challenge> get filteredChallenges {
    return ChallengeStore.challenges.where((c) {
      if (selectedFilter == 'Joined' && !c.isJoined) {
        return false;
      }
      if (selectedStatus != null && _computedStatus(c) != selectedStatus) {
        return false;
      }
      if (selectedType != null && !_matchesTypeFilter(c, selectedType!)) {
        return false;
      }
      if (_searchQuery != null && _searchQuery!.trim().isNotEmpty) {
        final q = _searchQuery!.trim().toLowerCase();
        final matchesTitle = c.title.toLowerCase().contains(q);
        final matchesDesc = c.description.toLowerCase().contains(q);
        final matchesOrganiser = c.organiserName.toLowerCase().contains(q);
        if (!matchesTitle && !matchesDesc && !matchesOrganiser) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _openCreateChallenge() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateChallengePage(currentUsername: _effectiveUsername),
      ),
    );
    await _loadChallenges(showSpinnerIfEmpty: false);
  }

  void _openDetails(Challenge challenge) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChallengeDetailsPage(
          challengeId: challenge.id,
          currentUsername: _effectiveUsername,
        ),
      ),
    );
    await _loadChallenges(showSpinnerIfEmpty: false);
  }

  @override
  Widget build(BuildContext context) {
    final challenges = filteredChallenges;

    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_isSearching)
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                          hintText: 'Search challenges...',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: const BorderSide(color: border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: const BorderSide(color: border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: const BorderSide(color: green),
                          ),
                        ),
                      ),
                    )
                  else
                    const Text(
                      'Challenges',
                      style: TextStyle(
                        color: dark,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _isSearching = !_isSearching;
                            if (!_isSearching) {
                              _searchQuery = null;
                              _searchController.clear();
                            }
                          });
                        },
                        icon: Icon(
                          _isSearching ? Icons.close : Icons.search,
                          color: dark,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const UserProfileAvatar(),
                    ],
                  ),
                ],
              ),
            ),

            // Filter Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _filterChip(
                    label: 'All',
                    isSelected: selectedFilter == 'All' && selectedStatus == null && selectedType == null,
                    onTap: () {
                      setState(() {
                        selectedFilter = 'All';
                        selectedStatus = null;
                        selectedType = null;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  _filterChip(
                    label: 'Joined',
                    isSelected: selectedFilter == 'Joined',
                    onTap: () => setState(() {
                      selectedFilter = selectedFilter == 'Joined'
                          ? 'All'
                          : 'Joined';
                    }),
                  ),
                  const SizedBox(width: 8),
                  _dropdownFilterChip(
                    label: selectedStatus ?? 'Status',
                    isSelected: selectedStatus != null,
                    options: const ['Active', 'Upcoming', 'Finished'],
                    onSelected: (val) {
                      setState(() => selectedStatus = val);
                    },
                  ),
                  const SizedBox(width: 8),
                  _dropdownFilterChip(
                    label: selectedType ?? 'Type',
                    isSelected: selectedType != null,
                    options: const ['No-spend', 'Budget limit'],
                    onSelected: (val) => setState(() => selectedType = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // List of Challenges
            Expanded(
              child: RefreshIndicator(
                color: green,
                onRefresh: () => _loadChallenges(showSpinnerIfEmpty: false),
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator(color: green))
                    : _errorMessage != null && challenges.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 120),
                              Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 24),
                                  child: Column(
                                    children: [
                                      const Icon(Icons.wifi_off_outlined, size: 44, color: muted),
                                      const SizedBox(height: 12),
                                      Text(
                                        _errorMessage!,
                                        style: const TextStyle(color: muted, fontSize: 14),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 16),
                                      FilledButton(
                                        onPressed: () => _loadChallenges(),
                                        style: FilledButton.styleFrom(backgroundColor: green),
                                        child: const Text('Retry'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : challenges.isEmpty
                            ? ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: const [
                                  SizedBox(height: 140),
                                  Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.emoji_events_outlined, size: 48, color: muted),
                                        SizedBox(height: 12),
                                        Text(
                                          'No challenges found',
                                          style: TextStyle(color: muted, fontSize: 16),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            : ListView.builder(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                itemCount: challenges.length,
                                itemBuilder: (context, index) {
                                  return _buildChallengeCard(challenges[index]);
                                },
                              ),
              ),
            ),
          ],
        ),
      ),

      // FAB
      floatingActionButton: _canCreateChallenge
          ? Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton.extended(
                onPressed: _openCreateChallenge,
                backgroundColor: const Color(0xFFDDF2EA),
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                icon: const Icon(Icons.add, color: green, size: 22),
                label: const Text(
                  'Create',
                  style: TextStyle(
                    color: green,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            )
          : null,

      bottomNavigationBar: const AppBottomNav(current: AppTab.challenges),
    );
  }

  Widget _filterChip({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
                  color: isSelected ? green : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: isSelected ? null : Border.all(color: border),
                ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : dark,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _dropdownFilterChip({
    required String label,
    required bool isSelected,
    required List<String> options,
    required ValueChanged<String?> onSelected,
  }) {
    return PopupMenuButton<String>(
      onSelected: (val) {
        if (label == val) {
          onSelected(null);
        } else {
          onSelected(val);
        }
      },
      itemBuilder: (context) {
        return options.map((opt) {
          return PopupMenuItem<String>(value: opt, child: Text(opt));
        }).toList();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? greenSoft : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? green : border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.keyboard_arrow_down,
              size: 18,
              color: isSelected ? green : dark,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? green : dark,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChallengeCard(Challenge challenge) {
    final status = _computedStatus(challenge);

    return GestureDetector(
      onTap: () => _openDetails(challenge),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border.withValues(alpha: 0.6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: challenge.iconBgColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    challenge.icon,
                    color: challenge.iconColor,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        challenge.title,
                        style: const TextStyle(
                          color: dark,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${challenge.type} · ${challenge.dateRange}',
                        style: const TextStyle(color: muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _buildStatusChip(status),
                if (challenge.isJoined) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check, color: Colors.white, size: 14),
                        SizedBox(width: 4),
                        Text(
                          'Joined',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                Row(
                  children: [
                    const Icon(Icons.people_outline, size: 16, color: muted),
                    const SizedBox(width: 4),
                    Text(
                      '${challenge.participantsCount}',
                      style: const TextStyle(
                        color: muted,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (status == 'Active' &&
                challenge.currentDay != null &&
                challenge.totalDays != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: challenge.currentDay! / challenge.totalDays!,
                  backgroundColor: const Color(0xFFF0F4F2),
                  valueColor: const AlwaysStoppedAnimation<Color>(green),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Day ${challenge.currentDay} of ${challenge.totalDays}',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(String status) {
    Color bg;
    Color fg;
    if (status == 'Active') {
      bg = const Color(0xFFDCEDE5);
      fg = green;
    } else if (status == 'Upcoming') {
      bg = const Color(0xFFE3EDFB);
      fg = const Color(0xFF3B7DD8);
    } else {
      bg = const Color(0xFFEBEFEF);
      fg = muted;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        status,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE8EDE9)),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          InkWell(
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => ExpenseListPage(),
              ),
            ),
            child: _navItem(Icons.receipt_long_outlined, 'Expenses'),
          ),
          InkWell(
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => CategoryIndex()),
            ),
            child: _navItem(Icons.sell_outlined, 'Categories'),
          ),
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => ScanReceiptPage()),
            ),
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: green,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: green.withValues(alpha: 0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.crop_free,
                color: Colors.white,
                size: 27,
              ),
            ),
          ),
          InkWell(
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => InsightsPage()),
            ),
            child: _navItem(Icons.bar_chart_outlined, 'Insights'),
          ),
          _navItem(Icons.emoji_events_outlined, 'Challenges', active: true),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, {bool active = false}) {
    final color = active ? green : muted;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 56,
          height: 30,
          decoration: BoxDecoration(
            color: active ? const Color(0xFFDDF2EA) : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, color: color, size: 22),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }
}