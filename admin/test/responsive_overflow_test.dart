import 'package:admin/core/app_theme.dart';
import 'package:admin/ui/widgets/motion_primitives.dart';
import 'package:admin/ui/widgets/status_badges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const viewports = <({String name, Size size})>[
    (name: 'small phone 320x640', size: Size(320, 640)),
    (name: 'mobile 360x780', size: Size(360, 780)),
    (name: 'large phone 412x915', size: Size(412, 915)),
    (name: 'tablet 820x1180', size: Size(820, 1180)),
    (name: 'short laptop 1280x620', size: Size(1280, 620)),
    (name: 'desktop 1440x900', size: Size(1440, 900)),
  ];

  for (final vp in viewports) {
    testWidgets('No layout overflow at ${vp.name}', (tester) async {
      tester.view.physicalSize = vp.size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(primaryHex: '#0F766E', accentHex: '#0284C7'),
          home: Scaffold(
            body: ShrinkingHeadlineScaffold(
              title: 'Inventory & Batches Management',
              subtitle:
                  '42 active medicines • 6 low stock • 2 out of stock • UP Circular',
              actions: [
                TickActionButton(
                  outlined: true,
                  icon: Icons.download_outlined,
                  label: 'Reorder CSV',
                  onPressed: () async => true,
                ),
                FilledButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('Add Medicine'),
                ),
              ],
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlidingTabBar<int>(
                    expand: true,
                    selectedValue: 0,
                    onChanged: (_) {},
                    items: const [
                      GlidingTabItem(
                          value: 0, label: 'Sales & Revenue', badgeCount: 12),
                      GlidingTabItem(
                          value: 1, label: 'Stock & Expiry Loss', badgeCount: 4),
                      GlidingTabItem(value: 2, label: 'Audit Logs'),
                      GlidingTabItem(value: 3, label: 'Backup & Export'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GalleryStretchStrip(
                    items: [
                      GalleryStretchItem(
                        title: 'Barcode POS',
                        subtitle: 'FEFO auto-batch & printable PDF bills',
                        metric: 'Instant counter billing',
                        icon: Icons.qr_code_scanner_rounded,
                        onTap: () {},
                      ),
                      GalleryStretchItem(
                        title: 'Add Batch Stock',
                        subtitle: 'Record supplier invoice, PTR/PTC & expiry',
                        metric: '24 batches',
                        icon: Icons.add_box_outlined,
                        onTap: () {},
                      ),
                      GalleryStretchItem(
                        title: 'Snapshot & QR',
                        subtitle: 'Update public stock & print counter card',
                        metric: 'Up to date',
                        icon: Icons.qr_code_2_rounded,
                        onTap: () {},
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  GrowingCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionHeader(
                          title: 'Dry-Run Validation Preview',
                          subtitle: '12 valid row(s) ready • 2 error(s) blocked',
                          trailing: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () {},
                                child: const Text('Remap Columns'),
                              ),
                              TickActionButton(
                                label: 'Commit 12 Rows',
                                icon: Icons.cloud_upload_outlined,
                                onPressed: () async => true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const DrawnUnderline(
                          child: Text(
                            'UP Circular FSDA/OC/2026-27/3208 Compliance Details',
                          ),
                        ),
                        const SizedBox(height: 12),
                        const ResponsiveFieldRow(
                          first: TextField(
                            decoration: InputDecoration(labelText: 'Phone *'),
                          ),
                          second: TextField(
                            decoration: InputDecoration(labelText: 'Email *'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        GlidingTabBar<String>(
                          selectedValue: 'alerts',
                          onChanged: (_) {},
                          items: const [
                            GlidingTabItem(
                              value: 'alerts',
                              label: 'Alerts (≤90d)',
                              badgeCount: 14,
                            ),
                            GlidingTabItem(
                              value: 'expired',
                              label: 'Expired',
                              badgeCount: 3,
                            ),
                            GlidingTabItem(value: '30', label: '≤ 30 Days'),
                            GlidingTabItem(value: '60', label: '31–60 Days'),
                            GlidingTabItem(value: '90', label: '61–90 Days'),
                            GlidingTabItem(
                              value: 'all',
                              label: 'All Batches',
                              badgeCount: 84,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Inventory & Batches Management'), findsOneWidget);
    });
  }
}
