import 'package:flutter/material.dart';

import '../../../../../../core/widgets/app_button.dart';
import 'review_receipt_page.dart';

class ScanReceiptPage extends StatelessWidget {
  const ScanReceiptPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan receipt'),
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
                    'Add a receipt',
                    style: TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Upload an image or take a photo. We’ll prepare the information for your review.',
                    style: TextStyle(
                      color: Color(0xFF718078),
                      height: 1.5,
                    ),
                  ),

                  const SizedBox(height: 28),

                  Container(
                    height: 270,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF3EE),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: const Color(0xFFBBD9CA),
                      ),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 76,
                          color: Color(0xFF08785C),
                        ),

                        SizedBox(height: 16),

                        Text(
                          'Receipt preview',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),

                        SizedBox(height: 6),

                        Text(
                          'Your selected image will appear here',
                          style: TextStyle(color: Color(0xFF718078)),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  AppButton(
                    label: 'Take a photo',
                    icon: Icons.camera_alt_outlined,
                    onPressed: () => _showDemoMessage(context),
                  ),

                  const SizedBox(height: 12),

                  AppButton(
                    label: 'Upload from device',
                    icon: Icons.upload_file_outlined,
                    isOutlined: true,
                    onPressed: () => _showDemoMessage(context),
                  ),

                  const SizedBox(height: 24),

                  AppButton(
                    label: 'Continue to review',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ReviewReceiptPage(),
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

  void _showDemoMessage(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Camera and file upload are not connected in this UI demo.',
        ),
      ),
    );
  }
}