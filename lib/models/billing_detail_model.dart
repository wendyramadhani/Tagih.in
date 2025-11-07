// lib/models/billing_detail_model.dart

class BillingItem {
  final String name;
  final int price;

  BillingItem({required this.name, required this.price});

  factory BillingItem.fromMap(Map<String, dynamic> map) {
    return BillingItem(
      name: map['name'] as String? ?? 'Unknown Item',
      price: (map['price'] as num?)?.toInt() ?? 0,
    );
  }
}

class ParticipantInfo {
  final String uid;
  final String name;
  final String email;
  final int amountOwed;
  final bool hasPaid;

  ParticipantInfo({
    required this.uid,
    required this.name,
    required this.email,
    required this.amountOwed,
    required this.hasPaid,
  });
}

class BillingDetail {
  final String billingId;
  final String eventName;
  final double totalPrice;
  final String creatorUid;
  final List<ParticipantInfo> participants;
  final DateTime createdAt;
  final List<BillingItem> items;

  BillingDetail({
    required this.billingId,
    required this.eventName,
    required this.totalPrice,
    required this.creatorUid,
    required this.participants,
    required this.createdAt,
    required this.items,
  });
}
