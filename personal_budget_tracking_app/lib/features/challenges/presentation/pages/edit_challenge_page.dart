import 'package:flutter/material.dart';

import '../../challenge_store.dart';
import '../../data/challenge_service.dart';

class EditChallengePage extends StatefulWidget {
  const EditChallengePage({
    super.key,
    required this.challenge,
    this.currentUsername,
  });

  final Challenge challenge;
  final String? currentUsername;

  @override
  State<EditChallengePage> createState() => _EditChallengePageState();
}

class _EditChallengePageState extends State<EditChallengePage> {
  static const green = Color(0xFF08785C);
  static const greenSoft = Color(0xFFDCEDE5);
  static const background = Color(0xFFF4F7F5);
  static const dark = Color(0xFF17231F);
  static const muted = Color(0xFF718078);
  static const border = Color(0xFFE2E9E5);

  final ChallengeService _challengeService = ChallengeService();

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late TextEditingController _limitController;
  late TextEditingController _maxStrikesController;

  late DateTime _startDate;
  late DateTime _endDate;
  late String selectedType;

  bool _isSaving = false;

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  bool get _hasStarted {
    final normalized = widget.challenge.status.trim().toLowerCase();
    if (normalized == 'finished') return true;

    final start = widget.challenge.startDate;
    if (start != null) {
      final today = _dateOnly(DateTime.now());
      final startDay = _dateOnly(start);
      return !startDay.isAfter(today);
    }

    return false;
  }

  String _normalizeInitialType(String rawType) {
    final compact = rawType.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    if (compact == 'budgetcap' || compact == 'budgetlimit' || compact == 'categorycut') {
      return 'Budget limit';
    }
    return 'No-spend';
  }

  @override
  void initState() {
    super.initState();
    final c = widget.challenge;
    _titleController = TextEditingController(text: c.title);
    _descriptionController = TextEditingController(text: c.description);

    final rawBudget = c.targetAmount != null
        ? c.targetAmount!.toStringAsFixed(c.targetAmount! % 1 == 0 ? 0 : 2)
        : c.limitAmount.replaceAll(RegExp(r'[^0-9.]'), '');
    _limitController = TextEditingController(text: rawBudget.isEmpty ? '50' : rawBudget);
    _maxStrikesController = TextEditingController(text: c.maxStrikes.toString());

    _startDate = c.startDate ?? DateTime.now();
    _endDate = c.endDate ?? _startDate.add(const Duration(days: 7));
    selectedType = _normalizeInitialType(c.type);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _limitController.dispose();
    _maxStrikesController.dispose();
    super.dispose();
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
    if (_hasStarted || _isSaving) return;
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
    return selectedType == 'Budget limit' ? 'Budget_Cap' : 'Zero_Spend';
  }

  Future<void> _saveChanges() async {
    if (_isSaving) return;

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title cannot be empty.')),
      );
      return;
    }

    final payload = <String, dynamic>{
      'title': title,
      'description': _descriptionController.text.trim(),
    };

    if (!_hasStarted) {
      if (_endDate.isBefore(_startDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('End date must be on or after start date.')),
        );
        return;
      }
      final backendType = _backendChallengeType();
      final parsedBudget = double.tryParse(_limitController.text.trim());
      final parsedStrikes = int.tryParse(_maxStrikesController.text.trim()) ?? widget.challenge.maxStrikes;

      if (backendType == 'Budget_Cap' && (parsedBudget == null || parsedBudget <= 0)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid positive budget limit.')),
        );
        return;
      }

      payload.addAll({
        'challenge_type': backendType,
        'start_date': _formatApiDate(_startDate),
        'end_date': _formatApiDate(_endDate),
        'max_budget': backendType == 'Budget_Cap' ? parsedBudget : null,
        'max_strikes': parsedStrikes < 0 ? 0 : parsedStrikes,
      });
    }

    setState(() => _isSaving = true);

    try {
      final updated = await _challengeService.updateChallenge(
        widget.challenge.id,
        payload,
        currentUsername: widget.currentUsername,
      );
      ChallengeStore.updateChallenge(updated);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBudgetCap = _backendChallengeType() == 'Budget_Cap';
    final canEditRules = !_hasStarted && !_isSaving;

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
                    onPressed: _isSaving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left, color: dark, size: 30),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Edit challenge',
                    style: TextStyle(
                      color: dark,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Form Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_hasStarted) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: greenSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'This challenge has already started. Only the title and description can be edited.',
                          style: TextStyle(
                            color: green,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    _buildFieldLabel('Title'),
                    _buildTextField(
                      controller: _titleController,
                      hint: 'Challenge title',
                      enabled: !_isSaving,
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Description'),
                    _buildTextField(
                      controller: _descriptionController,
                      hint: 'Challenge description',
                      maxLines: 3,
                      enabled: !_isSaving,
                    ),
                    const SizedBox(height: 20),

                    _buildFieldLabel('Challenge type'),
                    Row(
                      children: [
                        _buildTypeChip('No-spend', enabled: canEditRules),
                        const SizedBox(width: 8),
                        _buildTypeChip('Budget limit', enabled: canEditRules),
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
                              _buildDatePickerField(
                                displayText: _formatDisplayDate(_startDate),
                                enabled: canEditRules,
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
                                enabled: canEditRules,
                                onTap: () => _pickDate(isStart: false),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                                enabled: canEditRules && isBudgetCap,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                                enabled: canEditRules,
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

            // Save Button
            Padding(
              padding: const EdgeInsets.all(20),
              child: _isSaving
                  ? const SizedBox(
                      height: 52,
                      child: Center(child: CircularProgressIndicator(color: green)),
                    )
                  : SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _saveChanges,
                        style: FilledButton.styleFrom(
                          backgroundColor: green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: const Text(
                          'Save changes',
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

  Widget _buildTypeChip(String type, {required bool enabled}) {
    final isSelected = selectedType == type;
    return GestureDetector(
      onTap: enabled ? () => setState(() => selectedType = type) : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? (enabled ? green : muted)
              : (enabled ? Colors.white : const Color(0xFFEBF0ED)),
          borderRadius: BorderRadius.circular(20),
          border: isSelected ? null : Border.all(color: border),
        ),
        child: Text(
          type,
          style: TextStyle(
            color: isSelected ? Colors.white : (enabled ? dark : muted),
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildDatePickerField({
    required String displayText,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: enabled ? onTap : null,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: enabled ? Colors.white : const Color(0xFFEBF0ED),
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
                style: TextStyle(
                  color: enabled ? dark : muted,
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
}