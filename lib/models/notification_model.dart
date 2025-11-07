import 'package:cloud_firestore/cloud_firestore.dart';

class UserNotification {
  final String notificationId;
  final String senderName;
  final String billingId;
  final String billingName;
  final int amountOwed;
  final DateTime createdAt;
  final bool isRead;

  UserNotification({
    required this.notificationId,
    required this.senderName,
    required this.billingId,
    required this.billingName,
    required this.amountOwed,
    required this.createdAt,
    required this.isRead,
  });

  // Factory constructor untuk membuat instance dari Firestore document
  factory UserNotification.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return UserNotification(
      notificationId: data['notificationId'] ?? doc.id,
      senderName: data['senderName'] ?? 'Unknown Sender',
      billingId: data['billingId'] ?? '',
      billingName: data['billingName'] ?? 'No Name',
      amountOwed: (data['amountOwed'] as num? ?? 0).toInt(),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      isRead: data['isRead'] ?? false,
    );
  }
}
