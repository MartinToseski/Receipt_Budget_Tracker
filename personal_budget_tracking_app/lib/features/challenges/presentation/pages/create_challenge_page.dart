import 'package:flutter/material.dart';

import '../../../categories/data/category_service.dart';
import '../../challenge_store.dart';
import '../../data/challenge_service.dart';

class CreateChallengePage extends StatefulWidget {
  const CreateChallengePage({
    super.key,
    this.currentUsername,
  });

  final String? currentUsername;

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
  static const danger = Color(0xFFD14343);

  final ChallengeService _challengeService = ChallengeService();
  final CategoryService _categoryService = CategoryService();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _limitController = TextEditingController(text: '50');
  final _maxStrikesController = TextEditingController(text: '2');

  DateTime _startDate = DateTime.now().add(const Duration(days: 1));
  DateTime _endDate = DateTime.now().add(const Duration(days: 8));

  String selectedType = 'Budget limit';
  int? selectedCategoryId;
  String selectedCategoryName = 'Groceries';
  List _categories = const [];
  bool _loadingCategories = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _limitController.dispose();
    _maxStrikesController.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
      try {
        final result = await _categoryService.list();
        if (!mounted) return;
        final items = [
          for (final c in result.categories)
            if (c.id != null) {'id': c.id!, 'name': c.name},
        ];

        Map<String, dynamic>? matched;
        if (items.isNotEmpty) {
          final targetName = selectedCategoryName.trim().toLowerCase();
          for (final item in items) {
            if ((item['name'] as String).trim().toLowerCase() == targetName) {
              matched = item;
              break;
            }
          }
          matched ??= items.first;
        }

        setState(() {
          _categories = items;
          if (matched != null) {
            selectedCategoryId = matched['id'] as int;
            selectedCategoryName = matched['name'] as String;
          }
          _loadingCategories = false;
        });
      } catch (_) {
        if (mounted) {
          setState(() => _loadingCategories = false);
        }
      }
    }

  String _formatApiDate(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  String _formatDisplayDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(primary: green),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate.add(const Duration(days: 7));
        }
      } else {
        _endDate = picked;
      }
    });
  }

  String _backendChallengeType() {
    switch (selectedType) {
      case 'Budget limit':
      case 'Category cut':
        return 'Budget_Cap';
      case 'No-spend':
      default:
        return 'Zero_Spend';
    }
  }

  Future<void> _publishChallenge() async {
    if (_isSubmitting) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a challenge title.')),
      );
      return;
    }

    if (_endDate.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('End date must be on or after start date.')),
      );
      return;
    }

    final backendType = _backendChallengeType();
    final parsedBudget = int.tryParse(_limitController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    final parsedStrikes = int.tryParse(_maxStrikesController.text.trim()) ?? 2;

    if (backendType == 'Budget_Cap' && (parsedBudget == null || parsedBudget <= 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid positive budget limit.')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final payload = <String, dynamic>{
      'title': title,
      'description': _descriptionController.text.trim(),
      'challenge_type': backendType,
      'start_date': _formatApiDate(_startDate),
      'end_date': _formatApiDate(_endDate),
      'max_budget': backendType == 'Budget_Cap' ? parsedBudget : null,
      'max_strikes': parsedStrikes < 0 ? 0 : parsedStrikes,
      'is_active': true,
      if (selectedCategoryId != null) 'category_ids': [selectedCategoryId],
    };

    try {
      final created = await _challengeService.createChallenge(
        payload,
        currentUsername: widget.currentUsername,
      );
      created.trackedCategory = selectedCategoryName;
      created.trackedCategoryNames = [selectedCategoryName];
      ChallengeStore.updateChallenge(created);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBudgetCap = _backendChallengeType() == 'Budget_Cap';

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
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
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
                      hint: 'e.g., €50 grocery week',
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Description'),
                    _buildTextField(
                      controller: _descriptionController,
                      hint: 'Describe the challenge goal and rules',
                      maxLines: 3,
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Challenge type'),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildTypeChip('No-spend'),
                          const SizedBox(width: 8),
                          _buildTypeChip('Budget limit'),
                          const SizedBox(width: 8),
                          _buildTypeChip('Category cut'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Starts'),
                              _buildDatePickerField(
                                displayText: _formatDisplayDate(_startDate),
                                onTap: () => _pickDate(isStart: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Ends'),
                              _buildDatePickerField(
                                displayText: _formatDisplayDate(_endDate),
                                onTap: () => _pickDate(isStart: false),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Tracked category'),
                    _buildCategorySelector(),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel(isBudgetCap ? 'Max budget (€)' : 'Budget cap (N/A)'),
                              _buildTextField(
                                controller: _limitController,
                                hint: '50',
                                enabled: isBudgetCap && !_isSubmitting,
                                keyboardType: TextInputType.number,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildFieldLabel('Max strikes'),
                              _buildTextField(
                                controller: _maxStrikesController,
                                hint: '2',
                                enabled: !_isSubmitting,
                                keyboardType: TextInputType.number,
                              ),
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
              child: _isSubmitting
                  ? const SizedBox(
                      height: 52,
                      child: Center(child: CircularProgressIndicator(color: green)),
                    )
                  : SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _publishChallenge,
                        style: FilledButton.styleFrom(
                          backgroundColor: green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: const Text(
                          'Publish challenge',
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
    bool enabled = true,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: enabled ? Colors.white : const Color(0xFFEBF0ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        enabled: enabled,
        keyboardType: keyboardType,
        style: TextStyle(
          color: enabled ? dark : muted,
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
      onTap: _isSubmitting ? null : () => setState(() => selectedType = type),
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

  Widget _buildDatePickerField({
    required String displayText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _isSubmitting ? null : onTap,
      child: Container(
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
                displayText,
                style: const TextStyle(
                  color: dark,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategorySelector() {
    if (_loadingCategories) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: green),
            ),
            SizedBox(width: 10),
            Text('Loading categories...', style: TextStyle(color: muted, fontSize: 14)),
          ],
        ),
      );
    }

    if (_categories.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: const Text(
          'No categories available',
          style: TextStyle(color: danger, fontSize: 14),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: selectedCategoryId,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: muted, size: 22),
          items: _categories.map((cat) {
            final id = cat['id'] as int;
            final name = cat['name'] as String;
            return DropdownMenuItem<int>(
              value: id,
              child: Row(
                children: [
                  const Icon(Icons.label_outlined, size: 18, color: muted),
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
                          name,
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: _isSubmitting
              ? null
              : (value) {
                  if (value == null) return;
                  final match = _categories.firstWhere((c) => c['id'] == value);
                  setState(() {
                    selectedCategoryId = value;
                    selectedCategoryName = match['name'] as String;
                  });
                },
        ),
      ),
    );
  }
}