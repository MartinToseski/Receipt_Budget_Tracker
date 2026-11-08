import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import 'scan_receipt_page.dart';

class CreateExpensePage extends StatelessWidget {
  const CreateExpensePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add expense'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Record a new expense',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 7),

                  const Text(
                    'Enter the details below or scan your receipt.',
                    style: TextStyle(color: Color(0xFF718078)),
                  ),

                  const SizedBox(height: 26),

                  const AppTextField(
                    label: 'Expense title',
                    hint: 'e.g. Weekly groceries',
                    prefixIcon: Icons.receipt_long_outlined,
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Amount',
                    hint: '0.00',
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    prefixIcon: Icons.euro,
                  ),

                  const SizedBox(height: 18),

                  const _StaticDropdown(
                    label: 'Category',
                    value: 'Select category',
                    icon: Icons.category_outlined,
                  ),

                  const SizedBox(height: 18),

                  const _StaticDropdown(
                    label: 'Payment method',
                    value: 'Select payment method',
                    icon: Icons.credit_card_outlined,
                  ),

                  const SizedBox(height: 18),

                  const _StaticDropdown(
                    label: 'Date',
                    value: '08 November 2026',
                    icon: Icons.calendar_today_outlined,
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Notes (optional)',
                    hint: 'Add a short note',
                    prefixIcon: Icons.notes_outlined,
                    maxLines: 3,
                  ),

                  const SizedBox(height: 28),

                  AppButton(
                    label: 'Save expense',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Visual demo only — expense is not saved.',
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  AppButton(
                    label: 'Scan a receipt instead',
                    icon: Icons.document_scanner_outlined,
                    isOutlined: true,
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScanReceiptPage(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StaticDropdown extends StatelessWidget {
  const _StaticDropdown({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),

        const SizedBox(height: 8),

        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE2E9E5)),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF718078)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(color: Color(0xFF89958F)),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down,
                color: Color(0xFF718078),
              ),
            ],
          ),
        ),
      ],
    );
  }
}