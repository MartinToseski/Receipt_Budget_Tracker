import 'package:flutter/material.dart';

import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';

class ReviewReceiptPage extends StatelessWidget {
  const ReviewReceiptPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review receipt'),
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
                    'Check extracted details',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Review the sample information below before saving.',
                    style: TextStyle(color: Color(0xFF718078)),
                  ),

                  const SizedBox(height: 22),

                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EE),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          color: Color(0xFF08785C),
                          size: 28,
                        ),

                        SizedBox(width: 12),

                        Expanded(
                          child: Text(
                            'Receipt scanned successfully',
                            style: TextStyle(
                              color: Color(0xFF075C47),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  const AppTextField(
                    label: 'Merchant',
                    hint: 'Green Market',
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Total amount',
                    hint: '24.80',
                    keyboardType: TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    prefixIcon: Icons.euro,
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Date',
                    hint: '08 November 2026',
                    prefixIcon: Icons.calendar_today_outlined,
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Category',
                    hint: 'Groceries',
                    prefixIcon: Icons.category_outlined,
                  ),

                  const SizedBox(height: 18),

                  const AppTextField(
                    label: 'Notes',
                    hint: 'Optional notes',
                    prefixIcon: Icons.notes_outlined,
                    maxLines: 2,
                  ),

                  const SizedBox(height: 26),

                  AppButton(
                    label: 'Approve and save',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Visual demo only — receipt is not saved.',
                          ),
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 12),

                  AppButton(
                    label: 'Discard receipt',
                    isOutlined: true,
                    onPressed: () {
                      Navigator.popUntil(
                        context,
                        (route) => route.isFirst,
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