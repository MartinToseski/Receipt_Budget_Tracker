import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:personal_budget_tracking_app/core/widgets/app_text_field.dart';
import 'package:personal_budget_tracking_app/features/expense_input/models/expense_model.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_details_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/expense_list_page.dart';
import 'package:personal_budget_tracking_app/features/expense_input/presentation/pages/scan_receipt_page.dart';

Future<void> waitForWidget(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    final timeout = Stopwatch()..start();
    while (finder.evaluate().isEmpty &&
        timeout.elapsed < const Duration(seconds: 5)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
  expect(
    finder,
    findsOneWidget,
    reason: tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data)
        .join(' | '),
  );
}

void main() {
  testWidgets('camera crop straightens four corners before uploading', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
    const corners = [
      Offset(0.20, 0.12),
      Offset(0.71, 0.21),
      Offset(0.78, 0.82),
      Offset(0.10, 0.92),
    ];
    final photo = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..drawColor(Colors.blue, BlendMode.src)
        ..drawPath(
          Path()..addPolygon(
            corners
                .map((point) => Offset(point.dx * 160, point.dy * 240))
                .toList(),
            true,
          ),
          Paint()..color = Colors.white,
        )
        ..drawCircle(const Offset(78, 112), 12, Paint()..color = Colors.black);
      final picture = recorder.endRecording();
      final image = await picture.toImage(160, 240);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      image.dispose();
      picture.dispose();
      return XFile.fromData(bytes.buffer.asUint8List(), name: 'camera.png');
    }))!;

    Future<void> zoomIn(Offset center) async {
      final left = await tester.startGesture(center - const Offset(50, 0));
      final right = await tester.startGesture(center + const Offset(50, 0));
      await left.moveBy(const Offset(-15, 0));
      await right.moveBy(const Offset(15, 0));
      await tester.pump();
      await left.up();
      await right.up();
      await tester.pumpAndSettle();
    }

    final uploads = <Uint8List>[];
    final client = MockClient((request) async {
      expect(request.url.path, '/api/receipts/upload/');
      final body = latin1.decode(request.bodyBytes);
      final start = body.indexOf('\r\n\r\n') + 4;
      expect(body.substring(0, start), contains('filename="receipt-crop.png"'));
      final end = body.lastIndexOf('\r\n--');
      uploads.add(Uint8List.fromList(body.substring(start, end).codeUnits));
      return http.Response(
        '{"error":"OCR response","can_review_manually":true}',
        200,
      );
    });

    await http.runWithClient(() async {
      var cameraResult = Completer<XFile?>();
      await tester.pumpWidget(
        MaterialApp(
          home: ScanReceiptPage(
            pickImage: (source) {
              expect(source, ImageSource.camera);
              return cameraResult.future;
            },
          ),
        ),
      );
      Future<void> captureReceipt() async {
        cameraResult = Completer<XFile?>();
        await tester.tap(find.text('Take photo'));
        await tester.pump();
        expect(find.text('Crop receipt'), findsNothing);
        expect(uploads, isEmpty);
        cameraResult.complete(photo);
        await waitForWidget(tester, find.byType(RawImage));
        await tester.pumpAndSettle();
        expect(find.text('Crop receipt'), findsOneWidget);
        expect(uploads, isEmpty);
      }

      await captureReceipt();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(uploads, isEmpty);

      await captureReceipt();
      final photoPreview = find.byType(RawImage);
      final image = tester.getRect(photoPreview);
      final resetCrop = find.text('Reset crop');
      final topLeft = find.bySemanticsLabel('Top left corner');
      expect(resetCrop, findsOneWidget);
      await tester.drag(topLeft, const Offset(24, 24));
      await tester.pump();
      await zoomIn(image.center);
      expect(tester.getRect(photoPreview).width, greaterThan(image.width));
      await tester.flingFrom(image.center, const Offset(30, 20), 1200);
      await tester.tap(resetCrop);
      await tester.pumpAndSettle();
      final resetImage = tester.getRect(photoPreview);
      expect((resetImage.topLeft - image.topLeft).distance, lessThan(0.01));
      expect(
        (resetImage.bottomRight - image.bottomRight).distance,
        lessThan(0.01),
      );
      expect(
        (tester.getCenter(topLeft) - image.topLeft).distance,
        lessThan(0.01),
      );

      const handleNames = [
        'Top left corner',
        'Top right corner',
        'Bottom right corner',
        'Bottom left corner',
      ];
      for (var index = 0; index < corners.length; index++) {
        final handle = find.bySemanticsLabel(handleNames[index]);
        final start = tester.getCenter(handle);
        final target =
            image.topLeft +
            Offset(
              corners[index].dx * image.width,
              corners[index].dy * image.height,
            );
        final drag = await tester.startGesture(start);
        await drag.moveTo(Offset.lerp(start, target, 0.5)!);
        await tester.pump();
        await drag.moveTo(target);
        await tester.pump();
        await drag.up();
        expect((tester.getCenter(handle) - target).distance, lessThan(1));
      }
      await zoomIn(image.center);
      final zoomed = tester.getRect(photoPreview);
      expect(zoomed.width, greaterThan(image.width));
      await tester.dragFrom(image.center, const Offset(35, 20));
      await tester.pumpAndSettle();
      expect(tester.getRect(photoPreview).left, greaterThan(zoomed.left));
      final corner = tester.getCenter(topLeft);
      const adjustment = Offset(24, 24);
      await tester.dragFrom(corner, adjustment);
      await tester.pump();
      expect(
        (tester.getCenter(topLeft) - corner - adjustment).distance,
        lessThan(1),
      );
      await tester.dragFrom(tester.getCenter(topLeft), -adjustment);
      await tester.pump();
      expect(uploads, isEmpty);
      await tester.tap(find.text('OK'));
      await waitForWidget(tester, find.text('OCR response'));

      expect(uploads, hasLength(1));
      await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(uploads.single);
        final cropped = (await codec.getNextFrame()).image;
        expect(cropped.width, 111);
        expect(cropped.height, 193);
        final pixels = (await cropped.toByteData())!;
        for (final (x, y) in [(2, 2), (108, 2), (108, 190), (2, 190)]) {
          expect(pixels.getUint32((y * cropped.width + x) * 4), 0xFFFFFFFF);
        }
        expect(pixels.getUint32((96 * cropped.width + 55) * 4), 0x000000FF);
        cropped.dispose();
        codec.dispose();
      });
    }, () => client);
  });

  testWidgets(
    'manual creation validates input and deletion requires confirmation',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Map<String, dynamic>? stored;
      var deletes = 0;
      final client = MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/categories/summary/'):
            return http.Response(
              '{"month":"2026-12","uncategorised_count":0,"categories":[]}',
              200,
            );
          case ('GET', '/api/expenses/'):
            return http.Response(jsonEncode([?stored]), 200);
          case ('POST', '/api/expenses/'):
            stored = {
              ...jsonDecode(request.body) as Map<String, dynamic>,
              'id': 5,
              'category': 'Groceries',
            };
            return http.Response(jsonEncode(stored), 201);
          case ('DELETE', '/api/expenses/5/'):
            deletes++;
            if (deletes == 1) {
              return http.Response('{"detail":"Delete failed."}', 500);
            }
            stored = null;
            return http.Response('', 204);
          default:
            throw StateError('Unexpected URL ${request.url}');
        }
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add manually'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a merchant name'), findsOneWidget);
        expect(stored, isNull);
        await tester.enterText(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.hintText == 'e.g. Rimi, Bolt, Netflix',
          ),
          'New expense merchant',
        );
        await tester.enterText(find.byType(TextField).first, '5.00');
        await tester.ensureVisible(find.text('+ Add item'));
        await tester.tap(find.text('+ Add item'));
        await tester.pumpAndSettle();
        expect(find.text('Line total (EUR)'), findsNothing);
        final itemName = find.descendant(
          of: find.widgetWithText(AppTextField, 'Item name'),
          matching: find.byType(TextField),
        );
        final unitPrice = find.descendant(
          of: find.widgetWithText(AppTextField, 'Unit price (EUR)'),
          matching: find.byType(TextField),
        );
        await tester.enterText(itemName, 'Milk');
        await tester.enterText(unitPrice, '5.00');
        await tester.ensureVisible(find.text('Add item'));
        await tester.tap(find.text('Add item'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);
        expect(find.text('New expense merchant'), findsWidgets);
        expect(find.byIcon(Icons.stop), findsNothing);

        await tester.tap(find.byTooltip('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(deletes, 0);
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);

        await tester.tap(find.byTooltip('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Delete failed.'), findsOneWidget);
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Delete'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.byType(ExpenseListPage), findsOneWidget);
        expect(find.byType(ExpenseDetailsPage), findsNothing);
        expect(find.text('New expense merchant'), findsNothing);
        expect(find.text('Expense deleted.'), findsOneWidget);
      }, () => client);
    },
  );

  testWidgets(
    'Add manually schedules a recurring expense without recording it early',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      Map<String, dynamic>? schedule;
      Map<String, dynamic>? savedSchedule;
      final client = MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/categories/summary/'):
            return http.Response(
              '{"month":"2026-12","uncategorised_count":0,"categories":[]}',
              200,
            );
          case ('GET', '/api/expenses/'):
            return http.Response('[]', 200);
          case ('GET', '/api/recurring-expenses/'):
            return http.Response(jsonEncode([?savedSchedule]), 200);
          case ('POST', '/api/recurring-expenses/'):
            schedule = jsonDecode(request.body) as Map<String, dynamic>;
            savedSchedule = {
              ...schedule!,
              'id': 5,
              'next_due_date': schedule!['start_date'],
            };
            return http.Response(jsonEncode(savedSchedule), 201);
          case ('GET', '/api/recurring-expenses/5/'):
            savedSchedule!['category'] = 'Subscriptions';
            return http.Response(jsonEncode(savedSchedule), 200);
          case ('PATCH', '/api/recurring-expenses/5/'):
            savedSchedule!.addAll(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            return http.Response(jsonEncode(savedSchedule), 200);
          default:
            throw StateError('Unexpected URL ${request.url}');
        }
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Recurring expenses'), findsNothing);
        expect(find.byTooltip('Refresh expenses'), findsOneWidget);
        await tester.tap(find.text('Add manually'));
        await tester.pumpAndSettle();
        expect(find.text('Items (optional)'), findsNothing);
        await tester.ensureVisible(find.byType(Switch));
        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();
        expect(find.text('First due date'), findsOneWidget);
        expect(find.text('Manage recurring expenses'), findsNothing);
        final name = find.descendant(
          of: find.widgetWithText(AppTextField, 'Name'),
          matching: find.byType(TextField),
        );
        await tester.enterText(name, 'Gym');
        await tester.enterText(find.byType(TextField).first, '20.00');
        await tester.ensureVisible(
          find.byType(DropdownButtonFormField<String>),
        );
        await tester.tap(find.byType(DropdownButtonFormField<String>));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Weekly').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(schedule?['name'], 'Gym');
        expect(schedule?['amount'], '20.00');
        expect(schedule?['currency'], 'EUR');
        expect(schedule?['frequency'], 'weekly');
        expect(schedule?['start_date'], isNotEmpty);
        expect(find.text('Recurring expense scheduled.'), findsOneWidget);
        expect(find.text('Recurring expenses'), findsOneWidget);
        expect(find.text('Gym'), findsOneWidget);
        final activeDot = find.descendant(
          of: find.byTooltip('Active schedule'),
          matching: find.byIcon(Icons.circle),
        );
        expect(tester.widget<Icon>(activeDot).color, const Color(0xFF08785C));
        expect(find.textContaining('Needs a category · '), findsOneWidget);
        expect(find.text('-€20.00'), findsOneWidget);
        expect(find.text('Pause'), findsNothing);
        expect(find.text('Edit'), findsNothing);
        expect(find.text('Delete'), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(find.textContaining('Subscriptions · '), findsOneWidget);
        expect(find.text('€0.00'), findsOneWidget);
        await tester.tap(find.text('Gym'));
        await tester.pumpAndSettle();
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);
        final editButton = find.byTooltip('Edit');
        final stopButton = find.byTooltip('Stop recurring expense');
        final deleteButton = find.byTooltip('Delete');
        expect(find.byIcon(Icons.stop), findsOneWidget);
        expect(
          tester.getCenter(stopButton).dx,
          greaterThan(tester.getCenter(editButton).dx),
        );
        expect(
          tester.getCenter(stopButton).dx,
          lessThan(tester.getCenter(deleteButton).dx),
        );
        await tester.tap(editButton);
        await tester.pumpAndSettle();
        expect(find.text('Edit recurring expense'), findsOneWidget);
        expect(find.widgetWithText(AppTextField, 'Name'), findsOneWidget);
        expect(find.text('First due date'), findsOneWidget);
        expect(find.text('Subscriptions'), findsOneWidget);
        expect(find.text('Weekly'), findsOneWidget);
        expect(find.text('Items'), findsNothing);
        final amount = find.byType(TextField).first;
        expect(tester.widget<TextField>(amount).controller?.text, '20.00');
        await tester.enterText(amount, '25.00');
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(savedSchedule?['amount'], '20.00');

        await tester.tap(editButton);
        await tester.pumpAndSettle();
        await tester.enterText(amount, '25.00');
        final frequency = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(frequency);
        await tester.tap(frequency);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Yearly').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);
        expect(savedSchedule?['amount'], '25.00');
        expect(savedSchedule?['frequency'], 'yearly');
        expect(savedSchedule?['start_date'], schedule?['start_date']);
        expect(savedSchedule?['is_active'], true);
        await tester.tap(stopButton);
        await tester.pumpAndSettle();
        expect(savedSchedule?['is_active'], false);
        expect(find.text('Recurring expense · Stopped'), findsOneWidget);
        expect(find.byTooltip('Resume recurring expense'), findsOneWidget);
        await tester.tap(deleteButton);
        await tester.pumpAndSettle();
        expect(find.text('Delete recurring expense?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(ExpenseListPage), findsOneWidget);
        expect(find.byTooltip('Active schedule'), findsNothing);
        final inactiveDot = find.descendant(
          of: find.byTooltip('Inactive schedule'),
          matching: find.byIcon(Icons.circle),
        );
        expect(tester.widget<Icon>(inactiveDot).color, const Color(0xFFD14343));
      }, () => client);
    },
  );

  testWidgets(
    'receipt OCR retries the image and approval saves only an expense',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final fixture = (await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        Canvas(recorder).drawColor(Colors.white, BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(80, 120);
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
        image.dispose();
        picture.dispose();
        return XFile.fromData(bytes.buffer.asUint8List(), name: 'receipt.png');
      }))!;
      var uploads = 0;
      Map<String, dynamic>? approval;
      final client = MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('POST', '/api/receipts/upload/'):
            uploads++;
            if (uploads == 1) {
              return http.Response(
                '{"error":"No readable text","can_review_manually":true}',
                200,
              );
            }
            return http.Response(
              '{"merchant":"Receipt Store","date":"","total":"3.00",'
              '"items":[{"product_name":"Milk","quantity":"1","unit_price":"2.00","total_price":"2.00"}]}',
              200,
            );
          case ('POST', '/api/expenses/from-receipt/'):
            approval = jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                ...approval!,
                'id': 5,
                'source': 'receipt',
                'category': 'Groceries',
              }),
              201,
            );
          default:
            throw StateError('Unexpected URL ${request.url}');
        }
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(home: ScanReceiptPage(pickImage: (_) async => fixture)),
        );
        final tips = tester.widget<Text>(find.textContaining('Tips:'));
        expect(tips.style?.fontStyle, FontStyle.italic);
        await tester.tap(find.text('Choose from gallery'));
        await waitForWidget(tester, find.byType(RawImage));
        await tester.pumpAndSettle();
        expect(find.text('Crop receipt'), findsOneWidget);
        expect(uploads, 0);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('No readable text'), findsOneWidget);
        expect(find.text('Save expense'), findsNothing);
        await tester.tap(find.text('Add expense manually'));
        await tester.pumpAndSettle();
        expect(find.text('Enter receipt manually'), findsOneWidget);
        expect(find.text('Recurring expense'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry OCR'));
        await tester.pumpAndSettle();
        expect(uploads, 2);
        expect(find.text('Check receipt'), findsOneWidget);
        expect(find.text('Recurring expense'), findsNothing);
        expect(find.text('Select date'), findsOneWidget);
        expect(find.text('Total from items €2.00'), findsOneWidget);
        expect(find.text('Printed total €3.00'), findsOneWidget);
        final lineTotal = find.descendant(
          of: find.widgetWithText(AppTextField, 'Line total'),
          matching: find.byType(TextField),
        );
        expect(tester.widget<TextField>(lineTotal).readOnly, isTrue);
        final quantity = find.descendant(
          of: find.widgetWithText(AppTextField, 'Quantity'),
          matching: find.byType(TextFormField),
        );
        await tester.ensureVisible(quantity);
        await tester.enterText(quantity, '3');
        await tester.pumpAndSettle();
        expect(find.text('Total from items €6.00'), findsOneWidget);
        await tester.tap(find.text('Save expense'));
        await tester.pumpAndSettle();
        expect(approval, isNull);
        await tester.tap(find.text('Select date'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save expense'));
        await tester.pumpAndSettle();
        expect(approval?['merchant'], 'Receipt Store');
        expect(approval?['date'], isNotEmpty);
        expect(approval?['amount'], '6.00');
        expect(approval!.containsKey('recurring'), isFalse);
        expect(approval!.containsKey('frequency'), isFalse);
        expect(approval!.containsKey('receipt_id'), isFalse);
        expect(approval!.containsKey('ocr_text'), isFalse);
        expect(find.byType(ExpenseDetailsPage), findsOneWidget);
        expect(find.text('Expense saved.'), findsOneWidget);
      }, () => client);
    },
  );

  testWidgets(
    'editing and removing receipt items recalculates the saved amount',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final expense = ExpenseRecord(
        id: 5,
        merchant: 'Market',
        amount: 5.20,
        currency: 'USD',
        date: DateTime(2026, 12, 8),
        source: 'receipt',
        items: const [
          ExpenseItemRecord(
            id: 7,
            productName: 'Milk',
            quantity: 1.25,
            unitPrice: 1.60,
            totalPrice: 2,
          ),
          ExpenseItemRecord(id: 8, productName: 'Bread', totalPrice: 1),
        ],
      );
      Map<String, dynamic>? saved;
      final client = MockClient((request) async {
        expect(request.url.path, '/api/expenses/5/');
        if (request.method == 'PUT') {
          saved = jsonDecode(request.body) as Map<String, dynamic>;
        }
        return http.Response(jsonEncode({...expense.toJson(), ...?saved}), 200);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(home: ExpenseDetailsPage(expense: expense)),
        );
        final milkTotal = find.text('USD 2.00');
        final breadTotal = find.text('USD 1.00');
        expect(
          tester.getTopRight(milkTotal).dx,
          tester.getTopRight(breadTotal).dx,
        );
        await tester.tap(find.byTooltip('Edit'));
        await tester.pumpAndSettle();
        expect(find.text('Recurring expense'), findsNothing);
        expect(find.text('3.00'), findsOneWidget);
        expect(find.byTooltip('Edit item'), findsNothing);
        await tester.tap(find.byTooltip('Remove item').last);
        await tester.pumpAndSettle();
        expect(find.text('2.00'), findsOneWidget);
        expect(find.text('Save item'), findsNothing);
        await tester.tap(milkTotal);
        await tester.pumpAndSettle();
        final quantity = find.descendant(
          of: find.widgetWithText(AppTextField, 'Quantity'),
          matching: find.byType(TextFormField),
        );
        await tester.ensureVisible(quantity);
        await tester.enterText(quantity, '2.5');
        await tester.pumpAndSettle();
        final saveItem = find.text('Save item');
        await tester.ensureVisible(saveItem);
        await tester.tap(saveItem);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(saved?['amount'], '4.00');
        expect(saved!.containsKey('recurring'), isFalse);
        expect(saved?['currency'], 'USD');
        final items = saved?['items'] as List;
        expect(items.first['id'], 7);
        expect(items.single['quantity'], '2.5');
        expect(items.first['unit_price'], '1.6');
        expect(items.single['total_price'], '4.0');
        expect(find.text('−USD 4.00'), findsOneWidget);
        expect(find.text('Expense updated.'), findsOneWidget);
      }, () => client);
    },
  );

  testWidgets(
    'filtering fetches matching records and missing details return to the list',
    (tester) async {
      FlutterSecureStorage.setMockInitialValues({'auth_token': 'test-token'});
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now();
      final current = ExpenseRecord(
        id: 8,
        merchant: 'Current expense',
        amount: 5,
        date: now,
        category: 'Groceries',
      ).toJson();
      final older = ExpenseRecord(
        id: 9,
        merchant: 'Older expense',
        amount: 5,
        date: DateTime(2020),
        category: 'Transport',
      ).toJson();
      final requests = <Uri>[];
      var deleted = false;
      final client = MockClient((request) async {
        requests.add(request.url);
        switch (request.url.path) {
          case '/api/categories/summary/':
            return http.Response(
              '{"month":"2026-12","uncategorised_count":0,"categories":[]}',
              200,
            );
          case '/api/expenses/':
            final filtered = request.url.queryParameters.containsKey(
              'date_from',
            );
            return http.Response(
              jsonEncode([if (!deleted) current, if (!filtered) older]),
              200,
            );
          case '/api/expenses/8/':
            deleted = true;
            return http.Response('{"detail":"Not found."}', 404);
          default:
            throw StateError('Unexpected URL ${request.url}');
        }
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(const MaterialApp(home: ExpenseListPage()));
        await tester.pumpAndSettle();
        expect(find.text('Older expense'), findsOneWidget);
        await tester.tap(find.text('This month'));
        await tester.pumpAndSettle();
        expect(
          requests.last.queryParameters.keys,
          containsAll(['date_from', 'date_to']),
        );
        expect(find.text('Current expense'), findsOneWidget);
        expect(find.text('Older expense'), findsNothing);
        await tester.tap(find.text('Current expense'));
        await tester.pumpAndSettle();
        expect(requests.any((url) => url.path == '/api/expenses/8/'), isTrue);
        expect(find.textContaining('Expense not found.'), findsOneWidget);
        expect(
          find.text('No matching expenses. Clear filters'),
          findsOneWidget,
        );
        expect(find.byType(ExpenseDetailsPage), findsNothing);
      }, () => client);
    },
  );
}
