import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'create_expense_page.dart';
import 'expense_ui.dart';
import 'review_receipt_page.dart';

/// 08 Scan receipt
/// Camera is simulated: a mock receipt sits in the viewfinder and the
/// shutter button goes straight to the review screen.
class ScanReceiptPage extends StatefulWidget {
  const ScanReceiptPage({super.key});

  @override
  State<ScanReceiptPage> createState() => _ScanReceiptPageState();
}

class _ScanReceiptPageState extends State<ScanReceiptPage>
    with SingleTickerProviderStateMixin {
  static const _cameraBackground = Color(0xFF16201C);
  static const _scanGreen = Color(0xFF4FD1A1);

  late final AnimationController _scanLine = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  bool _flashOn = false;

  @override
  void dispose() {
    _scanLine.dispose();
    super.dispose();
  }

  void _capture() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ReviewReceiptPage()),
    );
  }

  void _openManual() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const CreateExpensePage()),
    );
  }

  void _upload() {
    showDemoSnackBar(
      context,
      'Gallery upload is not connected in this UI demo.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _cameraBackground,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 0.72,
                      child: _buildViewfinder(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Hold steady — receipt detected',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _CameraAction(
                    icon: Icons.image_outlined,
                    label: 'Upload',
                    onTap: _upload,
                  ),
                  _ShutterButton(onTap: _capture),
                  _CameraAction(
                    icon: Icons.edit_outlined,
                    label: 'Manual',
                    onTap: _openManual,
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
          const Expanded(
            child: Text(
              'Scan receipt',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: _flashOn ? 'Flash on' : 'Flash off',
            onPressed: () => setState(() => _flashOn = !_flashOn),
            icon: Icon(
              Icons.flash_on,
              color: _flashOn ? const Color(0xFFFFD54F) : Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildViewfinder() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _scanGreen, width: 2.5),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            clipBehavior: Clip.none,
            children: [
              const Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: _MockReceipt(),
                ),
              ),
              AnimatedBuilder(
                animation: _scanLine,
                builder: (context, child) => Positioned(
                  left: -14,
                  right: -14,
                  top: constraints.maxHeight * _scanLine.value,
                  child: child!,
                ),
                child: Container(
                  height: 2,
                  decoration: BoxDecoration(
                    color: _scanGreen,
                    boxShadow: [
                      BoxShadow(
                        color: _scanGreen.withValues(alpha: 0.6),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MockReceipt extends StatelessWidget {
  const _MockReceipt();

  static const _lines = [
    ('Pienas 2.5% 1L x2', '2.38'),
    ('Vištienos filė', '7.37'),
    ('Indų ploviklis', '2.49'),
    ('Duona', '1.29'),
    ('Obuoliai 1kg', '1.89'),
    ('Sūris', '4.59'),
    ('Kava malta', '6.99'),
    ('Bananai', '1.68'),
    ('Jogurtas', '5.49'),
  ];

  static const _text = TextStyle(
    fontSize: 8,
    color: Color(0xFF2B2B2B),
    fontFamily: 'monospace',
    fontFamilyFallback: ['Courier'],
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 230,
      height: 320,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F4F0),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'MAXIMA',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: Color(0xFF222222),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Savanorių pr. 255, Kaunas',
            textAlign: TextAlign.center,
            style: _text.copyWith(fontSize: 7, color: Colors.grey),
          ),
          const SizedBox(height: 8),
          Container(height: 4, color: const Color(0xFFDDDDDD)),
          const SizedBox(height: 8),
          for (final (name, price) in _lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(name, style: _text)),
                  Text(price, style: _text),
                ],
              ),
            ),
          const Spacer(),
          Container(height: 3, color: const Color(0xFFDDDDDD)),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                'IŠ VISO',
                style: _text.copyWith(fontSize: 10, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                '34.17',
                style: _text.copyWith(fontSize: 10, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '2026-11-08 12:41',
            textAlign: TextAlign.center,
            style: _text.copyWith(fontSize: 7, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

class _CameraAction extends StatelessWidget {
  const _CameraAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: const Color(0x26FFFFFF),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 76,
        height: 76,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 4),
        ),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}