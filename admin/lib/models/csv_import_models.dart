enum ImportMode { stockReceipt, posSales }

enum ValidationSeverity { valid, warning, error }

class ParsedSpreadsheet {
  final List<String> headers;
  final List<List<String>> rows;

  const ParsedSpreadsheet({required this.headers, required this.rows});
}

class ImportColumnMapping {
  final int? barcodeCol;
  final int? nameCol;
  final int? genericCol;
  final int? brandCol;
  final int? manufacturerCol;
  final int? categoryCol;
  final int? packCol;
  final int? rxCol;
  final int? batchNumberCol;
  final int? expiryDateCol;
  final int? qtyCol;
  final int? ptrCol;
  final int? ptcCol;
  final int? supplierCol;
  final int? saleNumberCol;

  const ImportColumnMapping({
    this.barcodeCol,
    this.nameCol,
    this.genericCol,
    this.brandCol,
    this.manufacturerCol,
    this.categoryCol,
    this.packCol,
    this.rxCol,
    this.batchNumberCol,
    this.expiryDateCol,
    this.qtyCol,
    this.ptrCol,
    this.ptcCol,
    this.supplierCol,
    this.saleNumberCol,
  });

  ImportColumnMapping copyWith({
    int? Function()? barcodeCol,
    int? Function()? nameCol,
    int? Function()? genericCol,
    int? Function()? brandCol,
    int? Function()? manufacturerCol,
    int? Function()? categoryCol,
    int? Function()? packCol,
    int? Function()? rxCol,
    int? Function()? batchNumberCol,
    int? Function()? expiryDateCol,
    int? Function()? qtyCol,
    int? Function()? ptrCol,
    int? Function()? ptcCol,
    int? Function()? supplierCol,
    int? Function()? saleNumberCol,
  }) {
    return ImportColumnMapping(
      barcodeCol: barcodeCol != null ? barcodeCol() : this.barcodeCol,
      nameCol: nameCol != null ? nameCol() : this.nameCol,
      genericCol: genericCol != null ? genericCol() : this.genericCol,
      brandCol: brandCol != null ? brandCol() : this.brandCol,
      manufacturerCol:
          manufacturerCol != null ? manufacturerCol() : this.manufacturerCol,
      categoryCol: categoryCol != null ? categoryCol() : this.categoryCol,
      packCol: packCol != null ? packCol() : this.packCol,
      rxCol: rxCol != null ? rxCol() : this.rxCol,
      batchNumberCol:
          batchNumberCol != null ? batchNumberCol() : this.batchNumberCol,
      expiryDateCol:
          expiryDateCol != null ? expiryDateCol() : this.expiryDateCol,
      qtyCol: qtyCol != null ? qtyCol() : this.qtyCol,
      ptrCol: ptrCol != null ? ptrCol() : this.ptrCol,
      ptcCol: ptcCol != null ? ptcCol() : this.ptcCol,
      supplierCol: supplierCol != null ? supplierCol() : this.supplierCol,
      saleNumberCol:
          saleNumberCol != null ? saleNumberCol() : this.saleNumberCol,
    );
  }
}

class ValidatedImportRow {
  final int rowNumber;
  final ValidationSeverity severity;
  final List<String> messages;
  final String barcode;
  final String name;
  final String genericName;
  final String brandName;
  final String manufacturer;
  final String category;
  final String packSize;
  final bool requiresPrescription;
  final String batchNumber;
  final DateTime? expiryDate;
  final int quantity;
  final double ptr;
  final double ptc;
  final String supplierName;
  final String saleNumber;

  const ValidatedImportRow({
    required this.rowNumber,
    required this.severity,
    required this.messages,
    required this.barcode,
    required this.name,
    required this.genericName,
    required this.brandName,
    required this.manufacturer,
    required this.category,
    required this.packSize,
    required this.requiresPrescription,
    required this.batchNumber,
    required this.expiryDate,
    required this.quantity,
    required this.ptr,
    required this.ptc,
    required this.supplierName,
    required this.saleNumber,
  });

  bool get isValid => severity != ValidationSeverity.error;
}
