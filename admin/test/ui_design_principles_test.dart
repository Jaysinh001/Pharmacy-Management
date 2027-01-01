import 'package:admin/core/app_theme.dart';
import 'package:admin/models/sale_record.dart';
import 'package:admin/models/store_config.dart';
import 'package:admin/services/qr_pdf_service.dart';
import 'package:admin/services/receipt_pdf_service.dart';
import 'package:admin/services/reports_service.dart';
import 'package:admin/ui/widgets/motion_primitives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithTheme(Widget child) {
  return MaterialApp(
    theme: AppTheme.light(primaryHex: '#0F766E', accentHex: '#0284C7'),
    home: Scaffold(body: child),
  );
}

void main() {
  group('10 Design Principles motion & visual primitives', () {
    testWidgets('GrowingCard renders and expands details on tap', (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          const GrowingCard(
            expandedChild: Text('Expanded Batch Details'),
            child: Text('Paracetamol 500 mg'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Paracetamol 500 mg'), findsOneWidget);
      await tester.tap(find.text('Paracetamol 500 mg'));
      await tester.pumpAndSettle();
      expect(find.text('Expanded Batch Details'), findsOneWidget);
    });

    testWidgets('ShrinkingHeadlineScaffold shrinks headline on scroll',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          ShrinkingHeadlineScaffold(
            title: 'Inventory',
            subtitle: 'Live medicine catalog',
            body: Column(
              children: List.generate(
                30,
                (i) => ListTile(title: Text('Item $i')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final initialText = tester.widget<Text>(find.text('Inventory'));
      expect(initialText.style?.fontSize, 27);

      await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -180));
      await tester.pumpAndSettle();

      final collapsedText = tester.widget<Text>(find.text('Inventory'));
      expect(collapsedText.style?.fontSize, lessThan(27));
    });

    testWidgets('DrawnUnderline renders child with CustomPaint stroke',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          const DrawnUnderline(
            child: Text('Needs Attention'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Needs Attention'), findsOneWidget);
      expect(find.byType(DrawnUnderline), findsOneWidget);
    });

    testWidgets('TickActionButton transitions to tick state on success',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          TickActionButton(
            label: 'Publish Snapshot',
            successLabel: 'Published',
            icon: Icons.publish,
            onPressed: () async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Publish Snapshot'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));

      expect(find.text('Published'), findsOneWidget);
      // Wait for reset timer (1400ms) so no pending timers remain
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();
      expect(find.text('Publish Snapshot'), findsOneWidget);
    });

    testWidgets('GalleryStretchStrip renders items and invokes onTap',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var tapped = false;
      await tester.pumpWidget(
        _wrapWithTheme(
          GalleryStretchStrip(
            items: [
              GalleryStretchItem(
                title: 'Barcode POS',
                subtitle: 'FEFO auto-batch',
                metric: 'Instant billing',
                icon: Icons.qr_code_scanner,
                onTap: () => tapped = true,
              ),
              GalleryStretchItem(
                title: 'Inventory',
                subtitle: 'Manage products',
                metric: '42 items',
                icon: Icons.medication,
                onTap: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Barcode POS'));
      expect(tapped, isTrue);
    });

    testWidgets('SoftShake animates without error when triggered',
        (tester) async {
      final ctrl = SoftShakeController();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(
          SoftShake(
            controller: ctrl,
            child: const Text('Barcode Input'),
          ),
        ),
      );
      ctrl.shake();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Barcode Input'), findsOneWidget);
    });

    testWidgets('GlidingTabBar glides and switches selected tab',
        (tester) async {
      var selected = 'customer';
      await tester.pumpWidget(
        _wrapWithTheme(
          StatefulBuilder(
            builder: (context, setState) => GlidingTabBar<String>(
              expand: true,
              selectedValue: selected,
              onChanged: (v) => setState(() => selected = v),
              items: const [
                GlidingTabItem(value: 'customer', label: 'Customer Return'),
                GlidingTabItem(value: 'supplier', label: 'Supplier Return'),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Supplier Return'));
      await tester.pumpAndSettle();
      expect(selected, 'supplier');
    });

    testWidgets(
        'GreyShapesBackdrop, GreyShapesSkeleton, PageSlideSwitcher, and CurtainReveal render cleanly',
        (tester) async {
      var idx = 0;
      await tester.pumpWidget(
        _wrapWithTheme(
          CurtainReveal(
            child: Column(
              children: [
                const GreyShapesBackdrop(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Backdrop Content'),
                  ),
                ),
                const GreyShapesSkeleton(rows: 2),
                Expanded(
                  child: PageSlideSwitcher(
                    activeIndex: idx,
                    child: const Text('Slide 0', key: ValueKey(0)),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('Backdrop Content'), findsOneWidget);
      expect(find.text('Slide 0'), findsOneWidget);
    });

    testWidgets('showCurtainSheet opens and closes architectural curtain panel',
        (tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showCurtainSheet(
                context: context,
                title: 'Alerts Curtain',
                builder: (_) => const Center(child: Text('Curtain Body')),
              ),
              child: const Text('Open Curtain'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Curtain'));
      await tester.pumpAndSettle();
      expect(find.text('Alerts Curtain'), findsOneWidget);
      expect(find.text('Curtain Body'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Curtain Body'), findsNothing);
    });
  });

  group('Dashboard chart series & PDF receipt generation', () {
    test('buildDailySalesSeries buckets last 7 days accurately', () {
      final ref = DateTime(2027, 1, 10, 14, 0);
      final sales = [
        SaleRecord(
          id: 's1',
          saleNumber: 'B-1',
          source: 'barcode_scan',
          items: const [],
          totalAmount: 250,
          soldByUid: 'u1',
          soldByName: 'Admin',
          soldByRole: 'admin',
          createdAt: DateTime(2027, 1, 10, 10, 0),
          monthKey: '2027-01',
        ),
        SaleRecord(
          id: 's2',
          saleNumber: 'B-2',
          source: 'barcode_scan',
          items: const [],
          totalAmount: 150,
          soldByUid: 'u1',
          soldByName: 'Admin',
          soldByRole: 'admin',
          createdAt: DateTime(2027, 1, 8, 12, 0),
          monthKey: '2027-01',
        ),
      ];

      final series = ReportsService.buildDailySalesSeries(
        sales,
        days: 7,
        now: ref,
      );
      expect(series.length, 7);
      expect(series.last.revenue, 250);
      expect(series.last.bills, 1);
      expect(series[4].revenue, 150);
    });

    test('ReceiptPdfService builds valid non-empty PDF bytes', () async {
      final sale = SaleRecord(
        id: 's1',
        saleNumber: 'BILL-1001',
        source: 'barcode_scan',
        items: const [
          SaleLineItem(
            productId: 'p1',
            productName: 'Paracetamol 500 mg',
            batchId: 'b1',
            batchNumber: 'P118',
            qty: 2,
            unitPtc: 30,
            lineTotal: 60,
          ),
        ],
        totalAmount: 60,
        soldByUid: 'u1',
        soldByName: 'Pharmacist',
        soldByRole: 'staff',
        createdAt: DateTime(2027, 1, 1, 10, 30),
        monthKey: '2027-01',
      );

      final bytes = await ReceiptPdfService.buildSaleReceiptPdf(
        sale: sale,
        config: StoreConfig.empty(),
        paymentMode: 'UPI',
        customerPhone: '9876543210',
        hasRxItems: true,
      );
      expect(bytes.length, greaterThan(500));
    });

    test('QrPdfService builds modern Counter QR signage PDF for all formats',
        () async {
      const cfg = StoreConfig(
        pharmacyName: 'Apex Clinical Pharmacy',
        registeredName: 'Apex Healthcare LLP',
        address: 'Hazratganj, Lucknow, UP 226001',
        phone: '9876543210',
        email: 'care@apexpharmacy.in',
        licenceHolderName: 'R. Verma',
        form20Number: 'UP-LKO-20/1122',
        form21Number: 'UP-LKO-21/1123',
        pharmacist: PharmacistProfile(
          name: 'Dr. S. Sharma',
          registrationNumber: 'UPPC-44821',
          photoUrlOrData: '',
        ),
        storeMode: 'hospital',
        retailShowPricing: true,
        snapshotCacheHours: 24,
        returnPolicyText: '',
        theme: StoreThemeConfig(
          primaryColor: '#0F766E',
          accentColor: '#0284C7',
          logoUrl: '',
          fontPreset: 'system-clean',
        ),
      );

      for (final format in SignageFormat.values) {
        final pdfBytes = await QrPdfService.buildCounterSignagePdf(
          config: cfg,
          websiteUrl: 'https://apex-pharmacy.web.app',
          format: format,
        );
        expect(pdfBytes.length, greaterThan(1000));
      }
    });
  });
}
