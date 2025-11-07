// lib/services/firestore.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:split_bill_app/models/notification_model.dart';
import 'package:split_bill_app/models/request_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> addPerson({
    required String uid,
    required String name,
    required String email,
    int balance = 0,
    List<String> friends = const [],
  }) async {
    await _db.collection('person').doc(uid).set({
      'uid': uid,
      'name': name,
      'email': email,
      'balance': balance,
      'friends': friends,
    });
  }

  Future<Map<String, dynamic>?> getPerson(String uid) async {
    final doc = await _db.collection('person').doc(uid).get();
    if (doc.exists) {
      return doc.data();
    }
    return null;
  }

  Future<void> topUpBalance(String uid, int amount) async {
    final docRef = _db.collection('person').doc(uid);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) {
        throw Exception("User does not exist!");
      }
      final currentBalance = snapshot.data()!['balance'] as int;
      final newBalance = currentBalance + amount;
      transaction.update(docRef, {'balance': newBalance});
    });
  }

  Future<void> addRequest(String friendEmail) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw Exception("You must be logged in to add friends.");
    }
    final querySnapshot =
        await _db
            .collection('person')
            .where('email', isEqualTo: friendEmail)
            .get();
    if (querySnapshot.docs.isEmpty) {
      throw Exception("No user found with this email.");
    }
    final receiverUid = querySnapshot.docs.first['uid'];
    if (receiverUid == currentUser.uid) {
      throw Exception("You cannot send a friend request to yourself.");
    }
    final currentUserDoc =
        await _db.collection('person').doc(currentUser.uid).get();
    final friends = List<String>.from(currentUserDoc.data()?['friends'] ?? []);
    if (friends.contains(receiverUid)) {
      throw Exception("This user is already your friend.");
    }
    final existingRequest =
        await _db
            .collection('request')
            .where('sender', isEqualTo: currentUser.uid)
            .where('receiver', isEqualTo: receiverUid)
            .limit(1)
            .get();
    if (existingRequest.docs.isNotEmpty) {
      throw Exception("You have already sent a request to this user.");
    }
    await _db.collection('request').add({
      'sender': currentUser.uid,
      'receiver': receiverUid,
      'timestamp': Timestamp.now(),
    });
  }

  Future<RequestModel> buildRequestModelWithSenderName(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final data = doc.data()!;
    final senderUid = data['sender'];
    final personDoc = await _db.collection('person').doc(senderUid).get();
    final senderName = personDoc.data()?['name'] ?? 'Unknown';
    return RequestModel(
      id: doc.id,
      sender: senderUid,
      receiver: data['receiver'],
      senderName: senderName,
    );
  }

  Stream<List<RequestModel>> getRequestsWithSenderNames(String userId) {
    return _db
        .collection('request')
        .where('receiver', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
          final futures = snapshot.docs.map(
            (doc) => buildRequestModelWithSenderName(doc),
          );
          return Future.wait(futures);
        });
  }

  Future<void> deleteRequest(String requestId) async {
    await _db.collection('request').doc(requestId).delete();
  }

  Future<void> addFriend(String userId, String friendId) async {
    await _db.collection('person').doc(userId).update({
      'friends': FieldValue.arrayUnion([friendId]),
    });
    await _db.collection('person').doc(friendId).update({
      'friends': FieldValue.arrayUnion([userId]),
    });
  }

  Future<void> removeFriend(String userId, String friendId) async {
    await _db.collection('person').doc(userId).update({
      'friends': FieldValue.arrayRemove([friendId]),
    });
    await _db.collection('person').doc(friendId).update({
      'friends': FieldValue.arrayRemove([userId]),
    });
  }

  Stream<List<Map<String, dynamic>>> getFriends(String userId) {
    return _db.collection('person').doc(userId).snapshots().asyncMap((
      snapshot,
    ) async {
      final data = snapshot.data();
      if (data == null || !(data['friends'] is List)) return [];
      final friendIds = List<String>.from(data['friends']);
      if (friendIds.isEmpty) return [];
      final friendDocs = await Future.wait(
        friendIds.map((id) => _db.collection('person').doc(id).get()),
      );
      return friendDocs
          .where((doc) => doc.exists)
          .map(
            (doc) => {
              'uid': doc.id,
              'name': doc.data()?['name'] ?? 'No Name',
              'email': doc.data()?['email'] ?? 'No Email',
            },
          )
          .toList();
    });
  }

  Future<void> createBilling({
    required String eventName,
    required double totalPrice,
    required String creatorUid,
    required List<String> participantUids,
    required List<Map<String, dynamic>> items,
  }) async {
    if (participantUids.isEmpty) {
      throw Exception("Billing must have at least one participant.");
    }
    final double amountPerPerson = totalPrice / participantUids.length;
    Map<String, dynamic> participantsDetails = {};
    for (String uid in participantUids) {
      participantsDetails[uid] = {
        'amountOwed': amountPerPerson.round(),
        'hasPaid': uid == creatorUid,
      };
    }
    await _db.collection('billings').add({
      'eventName': eventName,
      'totalPrice': totalPrice,
      'creatorUid': creatorUid,
      'createdAt': FieldValue.serverTimestamp(),
      'participantsUids': participantUids,
      'participantsDetails': participantsDetails,
      'items': items,
    });
  }

  // [BARU] Fungsi untuk mengupdate billing yang sudah ada
  Future<void> updateBilling({
    required String billingId,
    required String eventName,
    required double totalPrice,
    required List<Map<String, dynamic>> items,
    required List<String> participantUids,
  }) async {
    if (participantUids.isEmpty) {
      throw Exception("Billing must have at least one participant.");
    }
    final double amountPerPerson = totalPrice / participantUids.length;

    final docRef = _db.collection('billings').doc(billingId);

    // Dapatkan creatorUid dari dokumen yang ada untuk perhitungan ulang `hasPaid`
    final currentDoc = await docRef.get();
    if (!currentDoc.exists) {
      throw Exception("Billing to update not found.");
    }
    final creatorUid = currentDoc.data()!['creatorUid'];

    // Buat ulang detail partisipan dengan jumlah baru
    Map<String, dynamic> updatedParticipantsDetails = {};
    for (String uid in participantUids) {
      updatedParticipantsDetails[uid] = {
        'amountOwed': amountPerPerson.round(),
        // Creator selalu dianggap sudah bayar, yang lain belum (karena tagihan diupdate)
        'hasPaid': uid == creatorUid,
      };
    }

    await docRef.update({
      'eventName': eventName,
      'totalPrice': totalPrice,
      'items': items,
      'participantsDetails': updatedParticipantsDetails,
      'participantsUids': participantUids, // Update juga daftar partisipan
    });
  }

  // [BARU] Fungsi untuk menghapus billing
  Future<void> deleteBilling(String billingId) async {
    await _db.collection('billings').doc(billingId).delete();
  }

  // ... (sisa kode tidak berubah) ...
  Stream<QuerySnapshot> getBillingsStream(String userId) {
    return _db
        .collection('billings')
        .where('participantsUids', arrayContains: userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> acceptBilling(String billingId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) throw Exception("You must be logged in.");
    final currentUserUid = currentUser.uid;
    final billingRef = _db.collection('billings').doc(billingId);
    final currentUserRef = _db.collection('person').doc(currentUserUid);
    int amountHistory = 0;
    await _db.runTransaction((transaction) async {
      final billingSnapshot = await transaction.get(billingRef);
      final currentUserSnapshot = await transaction.get(currentUserRef);
      if (!billingSnapshot.exists) throw Exception("Billing not found.");
      if (!currentUserSnapshot.exists)
        throw Exception("Current user data not found.");
      final billingData = billingSnapshot.data()!;
      final currentUserData = currentUserSnapshot.data()!;
      final creatorUid = billingData['creatorUid'];
      final participantsDetails = Map<String, dynamic>.from(
        billingData['participantsDetails'],
      );
      final myDetails = participantsDetails[currentUserUid];
      if (myDetails == null)
        throw Exception("You are not a participant in this billing.");
      final amountOwed = myDetails['amountOwed'] as int;
      amountHistory = amountOwed;
      final hasPaid = myDetails['hasPaid'] as bool;
      if (hasPaid) throw Exception("You have already paid this bill.");
      final currentUserBalance = currentUserData['balance'] as int;
      if (currentUserBalance < amountOwed)
        throw Exception("Insufficient balance to pay the bill.");
      final creatorRef = _db.collection('person').doc(creatorUid);
      final creatorSnapshot = await transaction.get(creatorRef);
      if (!creatorSnapshot.exists)
        throw Exception("Billing creator not found.");
      final creatorBalance = creatorSnapshot.data()!['balance'] as int;
      transaction.update(currentUserRef, {
        'balance': currentUserBalance - amountOwed,
      });
      transaction.update(creatorRef, {'balance': creatorBalance + amountOwed});
      participantsDetails[currentUserUid]['hasPaid'] = true;
      transaction.update(billingRef, {
        'participantsDetails': participantsDetails,
      });
    });
    try {
      await addHistory(
        uid: currentUserUid,
        billingId: billingId,
        amount: amountHistory,
      );
    } catch (e) {
      print("Error adding history: $e");
      throw Exception("Failed to add payment history.");
    }
  }

  Future<Map<String, Map<String, dynamic>>> getPersonsByUids(
    List<String> uids,
  ) async {
    if (uids.isEmpty) return {};
    final Map<String, Map<String, dynamic>> results = {};
    for (var i = 0; i < uids.length; i += 10) {
      final chunk = uids.sublist(
        i,
        (i + 10) > uids.length ? uids.length : (i + 10),
      );
      final querySnapshot =
          await _db
              .collection('person')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();
      for (var doc in querySnapshot.docs) {
        results[doc.id] = doc.data();
      }
    }
    return results;
  }

  Future<void> sendPaymentReminder({
    required String recipientUid,
    required String senderUid,
    required String senderName,
    required String recipientName,
    required String billingName,
    required int amountOwed,
    required String billingId,
  }) async {
    try {
      final notificationsCollection = _db.collection('notifications');
      final query = notificationsCollection
          .where('senderUid', isEqualTo: senderUid)
          .where('recipientUid', isEqualTo: recipientUid)
          .where('billingName', isEqualTo: billingName);
      final existingNotifications = await query.get();
      if (existingNotifications.docs.isEmpty) {
        await notificationsCollection.add({
          'recipientUid': recipientUid,
          'senderUid': senderUid,
          'senderName': senderName,
          'recipientName': recipientName,
          'billingName': billingName,
          'amountOwed': amountOwed,
          'createdAt': Timestamp.now(),
          'isRead': false,
          'billingId': billingId,
        });
      } else {
        print("Notification already exists, not creating a new one.");
      }
    } catch (e) {
      print('Error sending notification: $e');
      throw Exception('Failed to send notification.');
    }
  }

  Stream<List<UserNotification>> getNotificationsForUser(String userId) {
    return _db
        .collection('notifications')
        .where('recipientUid', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs
                  .map((doc) => UserNotification.fromFirestore(doc))
                  .toList(),
        );
  }

  Future<void> addHistory({
    required String uid,
    required String billingId,
    required int amount,
  }) async {
    await _db.collection('history').add({
      'uid': uid,
      'billingId': billingId,
      'amount': amount,
      'createdAt': DateTime.now(),
    });
  }

  Future<List<Map<String, dynamic>>> getHistory(String uid) async {
    final querySnapshot =
        await _db
            .collection('history')
            .where('uid', isEqualTo: uid)
            .orderBy('createdAt', descending: true)
            .get();
    return querySnapshot.docs.map((doc) => doc.data()).toList();
  }

  // Fungsi untuk menghapus notifikasi
  Future<void> deleteNotification(String notificationId) async {
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(notificationId)
        .delete();
  }
}
