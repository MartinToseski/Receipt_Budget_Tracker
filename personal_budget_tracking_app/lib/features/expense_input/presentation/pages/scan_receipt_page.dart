import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/receipt_service.dart';
import 'review_receipt_page.dart';

class ScanReceiptPage extends StatefulWidget {
  const ScanReceiptPage({super.key});

  @override
  State<ScanReceiptPage> createState() => _ScanReceiptPageState();
}

class _ScanReceiptPageState extends State<ScanReceiptPage> {
  final ImagePicker _picker = ImagePicker();

  bool _isProcessing = false;

  Future<void> _selectImage(ImageSource source) async {
    if (_isProcessing) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 90,
        maxWidth: 2200,
      );

      if (picked == null || !mounted) return;

      setState(() => _isProcessing = true);

      // Upload the selected XFile to the backend.
      final result = await ReceiptService.uploadImage(picked);

      if (!mounted) return;

      // Open the receipt review page with the extracted data.
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReviewReceiptPage(receiptData: result),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not process receipt: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF16201C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16201C),
        foregroundColor: Colors.white,
        title: const Text('Scan receipt'),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    color: Color(0xFF4FD1A1),
                    size: 88,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Add a receipt',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Take a photo or choose an existing image. '
                    'We will extract the merchant, date, total and items '
                    'for you to review.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, height: 1.5),
                  ),
                  const SizedBox(height: 36),
                  if (_isProcessing) ...[
                    const CircularProgressIndicator(color: Color(0xFF4FD1A1)),
                    const SizedBox(height: 16),
                    const Text(
                      'Uploading and reading receipt...',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ] else ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _selectImage(ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: const Text('Take photo'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF4FD1A1),
                          foregroundColor: const Color(0xFF16201C),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _selectImage(ImageSource.gallery),
                        icon: const Icon(Icons.image_outlined),
                        label: const Text('Choose from gallery'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white54),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
