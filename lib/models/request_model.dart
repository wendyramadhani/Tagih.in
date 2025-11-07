import 'package:cloud_firestore/cloud_firestore.dart';

class RequestModel {
  final String id;
  final String sender;
  final String receiver;
  final String senderName;

  RequestModel({
    required this.id,
    required this.sender,
    required this.receiver,
    required this.senderName,
  });

  factory RequestModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data()!;
    return RequestModel(
      id: doc.id,
      sender: data['sender'],
      receiver: data['receiver'],
      senderName: '',
    );
  }
}
