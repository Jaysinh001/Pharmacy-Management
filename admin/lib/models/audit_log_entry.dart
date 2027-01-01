import 'package:cloud_firestore/cloud_firestore.dart';

class AuditLogEntry {
  final String id;
  final String actionType;
  final String actorUid;
  final String actorName;
  final String actorRole;
  final String? productId;
  final String? batchId;
  final int? quantityDelta;
  final int? beforeQty;
  final int? afterQty;
  final String reason;
  final String? referenceId;
  final String? source;
  final DateTime createdAt;

  const AuditLogEntry({
    required this.id,
    required this.actionType,
    required this.actorUid,
    required this.actorName,
    required this.actorRole,
    this.productId,
    this.batchId,
    this.quantityDelta,
    this.beforeQty,
    this.afterQty,
    this.reason = '',
    this.referenceId,
    this.source,
    required this.createdAt,
  });

  factory AuditLogEntry.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return AuditLogEntry(
      id: doc.id,
      actionType: data['actionType'] as String? ?? '',
      actorUid: data['actorUid'] as String? ?? '',
      actorName: data['actorName'] as String? ?? '',
      actorRole: data['actorRole'] as String? ?? '',
      productId: data['productId'] as String?,
      batchId: data['batchId'] as String?,
      quantityDelta: (data['quantityDelta'] as num?)?.toInt(),
      beforeQty: (data['beforeQty'] as num?)?.toInt(),
      afterQty: (data['afterQty'] as num?)?.toInt(),
      reason: data['reason'] as String? ?? '',
      referenceId: data['referenceId'] as String?,
      source: data['source'] as String?,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'actionType': actionType,
        'actorUid': actorUid,
        'actorName': actorName,
        'actorRole': actorRole,
        'productId': productId,
        'batchId': batchId,
        'quantityDelta': quantityDelta,
        'beforeQty': beforeQty,
        'afterQty': afterQty,
        'reason': reason,
        'referenceId': referenceId,
        'source': source,
        'createdAt': createdAt.toIso8601String(),
      };
}
