import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/receipt_service.dart';
import '../../models/expense_model.dart';
import '../../models/recurring_expense_model.dart';
import 'create_expense_page.dart';
import 'expense_details_page.dart';
import 'expense_ui.dart';
import 'receipt_crop_page.dart';
import 'review_receipt_page.dart';

class ScanReceiptPage extends StatefulWidget {
  const ScanReceiptPage({
    super.key,
    this.onCategorised,
    this.onScheduleCreated,
    this.pickImage,
  });

  final VoidCallback? onCategorised;
  final ValueChanged<RecurringExpenseRecord>? onScheduleCreated;
  final Future<XFile?> Function(ImageSource)? pickImage;

  @override
  State<ScanReceiptPage> createState() => _ScanReceiptPageState();
}

class _ScanReceiptPageState extends State<ScanReceiptPage> {
  final ImagePicker _picker = ImagePicker();
  final ReceiptService _receiptService = ReceiptService();

  bool _isProcessing = false;
  XFile? _image;
  Map<String, dynamic>? _draft;
  String? _error;

  int? get _draftId => _draft?['receipt_id'] as int?;

  Future<void> _run(Future<void> Function() action) async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _openManualExpense() => _run(() async {
    final saved = await Navigator.push<CreatedExpense>(
      context,
      MaterialPageRoute(
        builder: (_) => CreateExpensePage(
          receiptId: _draftId,
          initialMerchant: _draft?['merchant']?.toString(),
        ),
      ),
    );
    if (saved == null || !mounted) return;
    if (saved.expense case final expense?) {
      await _showSavedExpense(expense);
    } else if (saved.schedule case final schedule?) {
      showDemoSnackBar(context, 'Recurring expense scheduled.');
      widget.onScheduleCreated?.call(schedule);
      Navigator.pop(context, true);
    }
  });

  Future<void> _selectImage(ImageSource source) => _run(() async {
    final photo =
        await (widget.pickImage?.call(source) ??
            _picker.pickImage(
              source: source,
              imageQuality: 90,
              maxWidth: 2200,
            ));
    if (photo == null || !mounted) return;
    final selected = await Navigator.push<XFile>(
      context,
      MaterialPageRoute(builder: (_) => ReceiptCropPage(photo: photo)),
    );
    if (selected == null || !mounted) return;
    _image = selected;
    await _reviewResult(await _receiptService.uploadImage(selected));
  });

  Future<void> _retryDraft() => _run(() async {
    await _reviewResult(await _receiptService.retryDraft(_draftId!));
  });

  Future<void> _reviewResult(Map<String, dynamic> result) async {
    if (!mounted) return;
    setState(() => _draft = result);

    if (result['can_review_manually'] == true) return;

    final saved = await Navigator.push<ExpenseRecord>(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewReceiptPage(receiptData: result, image: _image),
      ),
    );
    if (!mounted) return;
    if (saved == null) {
      await _discardAndClose();
    } else {
      await _showSavedExpense(saved);
    }
  }

  Future<void> _discardAndClose() async {
    final id = _draftId;
    if (id != null) await _receiptService.discardDraft(id);
    if (mounted) Navigator.pop(context, false);
  }

  Future<void> _showSavedExpense(ExpenseRecord expense) async {
    setState(() => _draft = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          expense.source == 'receipt' ? 'Receipt saved.' : 'Expense saved.',
        ),
      ),
    );
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ExpenseDetailsPage(
          expense: expense,
          watchCategorisation: true,
          onCategorised: widget.onCategorised,
        ),
      ),
    );
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final error = _error ?? _draft?['error']?.toString();
    return PopScope<bool>(
      canPop: !_isProcessing && _draftId == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isProcessing) _run(_discardAndClose);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF16201C),
        appBar: AppBar(
          backgroundColor: const Color(0xFF16201C),
          foregroundColor: Colors.white,
          title: const Text('Scan receipt'),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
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
                    const SizedBox(height: 10),
                    const Text(
                      'Tips: Keep the receipt flat and well lit. Include the store, date and every item with its price. You can crop the photo before scanning.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 36),
                    if (error != null && !_isProcessing) ...[
                      Text(
                        error,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_isProcessing) ...[
                      const CircularProgressIndicator(color: Color(0xFF4FD1A1)),
                      const SizedBox(height: 16),
                      const Text(
                        'Uploading and reading receipt...',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ] else ...[
                      if (_draftId != null)
                        FilledButton.icon(
                          onPressed: _retryDraft,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry OCR'),
                        )
                      else ...[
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
                      TextButton(
                        onPressed: _openManualExpense,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Add expense manually'),
                      ),
                      TextButton(
                        onPressed: () => _run(_discardAndClose),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFFF9F9F),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
