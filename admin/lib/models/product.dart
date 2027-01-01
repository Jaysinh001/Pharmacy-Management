import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String id;
  final String name;
  final String genericName;
  final String brandName;
  final String manufacturer;
  final String category;
  final String packSize;
  final String composition;
  final List<String> barcodes;
  final bool requiresPrescription;
  final double defaultPtr;
  final double defaultPtc;
  final int totalSellableStock;
  final bool isActive;
  final String searchKeywords;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Product({
    required this.id,
    required this.name,
    required this.genericName,
    required this.brandName,
    required this.manufacturer,
    required this.category,
    required this.packSize,
    required this.composition,
    required this.barcodes,
    required this.requiresPrescription,
    required this.defaultPtr,
    required this.defaultPtc,
    required this.totalSellableStock,
    required this.isActive,
    required this.searchKeywords,
    required this.createdAt,
    required this.updatedAt,
  });

  String get primaryBarcode => barcodes.isNotEmpty ? barcodes.first : '';

  factory Product.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    final rawBarcode = data['barcode'];
    final parsedBarcodes = <String>[];
    if (rawBarcode is String && rawBarcode.trim().isNotEmpty) {
      parsedBarcodes.add(rawBarcode.trim());
    } else if (rawBarcode is List) {
      for (final entry in rawBarcode) {
        final s = entry?.toString().trim() ?? '';
        if (s.isNotEmpty) parsedBarcodes.add(s);
      }
    }

    return Product(
      id: doc.id,
      name: data['name'] as String? ?? '',
      genericName: data['genericName'] as String? ?? '',
      brandName: data['brandName'] as String? ?? '',
      manufacturer: data['manufacturer'] as String? ?? '',
      category: data['category'] as String? ?? '',
      packSize: data['packSize'] as String? ?? '',
      composition: data['composition'] as String? ?? '',
      barcodes: parsedBarcodes,
      requiresPrescription: data['requiresPrescription'] as bool? ?? false,
      defaultPtr: (data['defaultPtr'] as num?)?.toDouble() ?? 0.0,
      defaultPtc: (data['defaultPtc'] as num?)?.toDouble() ?? 0.0,
      totalSellableStock: (data['totalSellableStock'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] as bool? ?? true,
      searchKeywords: data['searchKeywords'] as String? ?? '',
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  static String buildSearchKeywords({
    required String name,
    required String genericName,
    required String brandName,
    required String manufacturer,
    required String category,
    required String packSize,
    required String composition,
    required List<String> barcodes,
  }) {
    final parts = [
      name,
      genericName,
      brandName,
      manufacturer,
      category,
      packSize,
      composition,
      ...barcodes,
    ].map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty);
    final joined = parts.join(' ');
    return joined.length > 980 ? joined.substring(0, 980) : joined;
  }

  Map<String, dynamic> toFirestore({required bool isCreate}) {
    final keywords = buildSearchKeywords(
      name: name,
      genericName: genericName,
      brandName: brandName,
      manufacturer: manufacturer,
      category: category,
      packSize: packSize,
      composition: composition,
      barcodes: barcodes,
    );
    final map = <String, dynamic>{
      'name': name.trim(),
      'genericName': genericName.trim(),
      'brandName': brandName.trim(),
      'manufacturer': manufacturer.trim(),
      'category': category.trim(),
      'packSize': packSize.trim(),
      'composition': composition.trim(),
      'barcode': barcodes.length == 1 ? barcodes.first : barcodes,
      'requiresPrescription': requiresPrescription,
      'defaultPtr': defaultPtr,
      'defaultPtc': defaultPtc,
      'totalSellableStock': totalSellableStock,
      'isActive': isActive,
      'searchKeywords': keywords,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (isCreate) {
      map['createdAt'] = FieldValue.serverTimestamp();
    }
    return map;
  }

  bool matchesQuery(String query) {
    final tokens = query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    if (tokens.isEmpty) return true;
    final haystack =
        '$name $genericName $brandName $manufacturer $category $packSize $composition ${barcodes.join(' ')} $searchKeywords'
            .toLowerCase();
    return tokens.every(haystack.contains);
  }

  Map<String, dynamic> toCompactSnapshotItem({required bool includePricing}) {
    final item = <String, dynamic>{
      'id': id,
      'name': name,
      'generic': genericName,
      'brand': brandName,
      'manufacturer': manufacturer,
      'category': category,
      'pack': packSize,
      'composition': composition,
      'barcode': barcodes.length == 1 ? barcodes.first : barcodes,
      'rx': requiresPrescription,
      'inStock': totalSellableStock > 0,
      'qty': totalSellableStock,
    };
    if (includePricing) {
      item['ptr'] = defaultPtr;
      item['ptc'] = defaultPtc;
    }
    return item;
  }
}
