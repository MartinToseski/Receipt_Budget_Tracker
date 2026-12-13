import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../challenge_store.dart';

class CreateChallengePage extends StatefulWidget {
  const CreateChallengePage({super.key});

  @override
  State<CreateChallengePage> createState() => _CreateChallengePageState();
}

class _CreateChallengePageState extends State<CreateChallengePage> {
  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);

  final _titleController = TextEditingController(text: '€50 grocery week');
  final _descriptionController = TextEditingController(
    text: 'Spend no more than €50 on groceries over 7 days.',
  );
  final _startDateController = TextEditingController(text: '16 Nov 2026');
  final _endDateController = TextEditingController(text: '22 Nov 2026');
  final _limitController = TextEditingController(text: '€50.00');
  final _pointsController = TextEditingController(text: '+10');

  String selectedType = 'Budget limit';
  String selectedCategory = 'Groceries';

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    _limitController.dispose();
    _pointsController.dispose();
    super.dispose();
  }

  void _publishChallenge() {
    final newChallenge = Challenge(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleController.text.trim().isEmpty
          ? 'New Challenge'
          : _titleController.text.trim(),
      type: selectedType,
      dateRange: '16–22 Nov',
      startDate: _startDateController.text,
      endDate: _endDateController.text,
      status: 'Upcoming',
      startsInDays: 8,
      isJoined: true,
      isOrganiser: true,
      organiserName: 'Milda K.',
      organiserAvatar: 'M',
      participantsCount: 1,
      icon: _getCategoryIcon(selectedCategory),
      iconBgColor: greenSoft,
      iconColor: green,
      description: _descriptionController.text,
      trackedCategory: selectedCategory,
      limitAmount: _limitController.text,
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
          id: 'milda',
          name: 'Milda K.',
          avatarLetter: 'M',
          avatarColor: const Color(0xFFD6577F),
          points: 0,
          joinedDate: 'Today',
          isCurrentUser: true,
        ),
      ],
    );

    ChallengeStore.addChallenge(newChallenge);
    Navigator.pop(context);
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Groceries':
        return Icons.shopping_cart_outlined;
      case 'Transport':
        return Icons.directions_bus_outlined;
      case 'Coffee':
        return Icons.coffee_outlined;
      default:
        return Icons.emoji_events_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Column(
          children: [
            // Header Bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'New challenge',
                    style: TextStyle(
                      color: dark,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Form content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    _buildFieldLabel('Title'),
                    _buildTextField(
                      controller: _titleController,
                      hint: 'Challenge title',
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Description'),
                    _buildTextField(
                      controller: _descriptionController,
                      hint: 'Challenge description',
                      maxLines: 3,
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Challenge type'),
                    Row(
                      children: [
                        _buildTypeChip('No-spend'),
                        const SizedBox(width: 8),
                        _buildTypeChip('Budget limit'),
                        const SizedBox(width: 8),
                        _buildTypeChip('Category cut'),
                      ],
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Starts'),
                              _buildDateField(_startDateController),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Ends'),
                              _buildDateField(_endDateController),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Tracked category'),
                    _buildCategoryDropdown(),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Limit'),
                              _buildTextField(controller: _limitController),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Points per day'),
                              _buildTextField(controller: _pointsController),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),

            // Publish Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: AppButton(
                label: 'Publish challenge',
                onPressed: _publishChallenge,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          color: muted,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    String? hint,
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(
          color: dark,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: muted, fontSize: 14),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildTypeChip(String type) {
    final isSelected = selectedType == type;
    return GestureDetector(
      onTap: () => setState(() => selectedType = type),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? green : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: isSelected ? null : Border.all(color: border),
        ),
        child: Text(
          type,
          style: TextStyle(
            color: isSelected ? Colors.white : dark,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildDateField(TextEditingController controller) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_today_outlined, size: 18, color: muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              controller.text,
              style: const TextStyle(
                color: dark,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          const Icon(Icons.label_outlined, size: 20, color: muted),
          const SizedBox(width: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: greenSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: green,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  selectedCategory,
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const Icon(Icons.keyboard_arrow_down, color: muted, size: 22),
        ],
      ),
    );
  }
}
