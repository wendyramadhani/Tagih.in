// lib/screens/billing_detail_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:split_bill_app/models/billing_detail_model.dart';
import 'package:split_bill_app/screens/create_billing_screen.dart';
import 'package:split_bill_app/services/firestore.dart';

class BillingDetailScreen extends StatefulWidget {
  final String billingId;
  final String uid;

  const BillingDetailScreen({
    super.key,
    required this.billingId,
    required this.uid,
  });

  @override
  State<BillingDetailScreen> createState() => _BillingDetailScreenState();
}

class _BillingDetailScreenState extends State<BillingDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  late Future<BillingDetail> _billingDetailFuture;
  final User? currentUser = FirebaseAuth.instance.currentUser;
  String _userName = '';

  final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ');

  @override
  void initState() {
    super.initState();
    _fetchAndSetData();
  }

  void _fetchAndSetData() {
    _billingDetailFuture = _fetchBillingDetails();
    _getcurrentUser();
  }

  Future<void> _getcurrentUser() async {
    Map<String, dynamic>? temp = await _firestoreService.getPerson(widget.uid);
    if (mounted) {
      setState(() => _userName = temp?['name'] ?? 'Unknown User');
    }
  }

  Future<BillingDetail> _fetchBillingDetails() async {
    final billingDoc =
        await FirebaseFirestore.instance
            .collection('billings')
            .doc(widget.billingId)
            .get();
    if (!billingDoc.exists) throw Exception('Billing not found');

    final billingData = billingDoc.data()!;
    final participantsDetails = Map<String, dynamic>.from(
      billingData['participantsDetails'],
    );
    final participantUids = participantsDetails.keys.toList();
    final participantsData = await _firestoreService.getPersonsByUids(
      participantUids,
    );

    List<ParticipantInfo> participants = [];
    for (var entry in participantsDetails.entries) {
      final uid = entry.key;
      final details = entry.value;
      final personData = participantsData[uid];
      participants.add(
        ParticipantInfo(
          uid: uid,
          name: personData?['name'] ?? 'Unknown User',
          email: personData?['email'] ?? 'No email',
          amountOwed: (details['amountOwed'] as num).round(),
          hasPaid: details['hasPaid'],
        ),
      );
    }
    participants.sort((a, b) {
      if (a.uid == billingData['creatorUid']) return -1;
      if (b.uid == billingData['creatorUid']) return 1;
      return a.name.compareTo(b.name);
    });

    List<BillingItem> itemsList = [];
    if (billingData['items'] != null && billingData['items'] is List) {
      itemsList =
          (billingData['items'] as List<dynamic>)
              .map(
                (itemMap) =>
                    BillingItem.fromMap(itemMap as Map<String, dynamic>),
              )
              .toList();
    }

    return BillingDetail(
      eventName: billingData['eventName'],
      totalPrice: billingData['totalPrice'],
      creatorUid: billingData['creatorUid'],
      participants: participants,
      createdAt: (billingData['createdAt'] as Timestamp).toDate(),
      billingId: billingDoc.id,
      items: itemsList,
    );
  }

  void _onDeleteBilling(String billingId) async {
    try {
      await _firestoreService.deleteBilling(billingId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Billing deleted successfully'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(); // Keluar dari dialog
      Navigator.of(context).pop(); // Keluar dari detail screen
    } catch (e) {
      Navigator.of(context).pop(); // Keluar dari dialog
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete billing: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showDeleteConfirmationDialog(BillingDetail detail) {
    showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Delete Billing'),
            content: Text(
              'Are you sure you want to delete the billing "${detail.eventName}"? This action cannot be undone.',
            ),
            actions: [
              TextButton(
                child: const Text('Cancel'),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                child: const Text(
                  'Delete',
                  style: TextStyle(color: Colors.white),
                ),
                onPressed: () => _onDeleteBilling(detail.billingId),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Billing Details'),
        // [BARU] Tambahkan actions menu
        actions: [
          FutureBuilder<BillingDetail>(
            future: _billingDetailFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const SizedBox.shrink();
              final detail = snapshot.data!;
              final isCreator = detail.creatorUid == currentUser?.uid;
              // Cek jika ada yg sudah bayar (selain creator)
              final hasAnyonePaid = detail.participants.any(
                (p) => p.hasPaid && p.uid != detail.creatorUid,
              );

              if (isCreator && !hasAnyonePaid) {
                return PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      Navigator.of(context)
                          .push(
                            MaterialPageRoute(
                              builder:
                                  (_) => CreateBillingScreen(
                                    billingDetail: detail,
                                  ),
                            ),
                          )
                          .then(
                            (_) => setState(() {
                              // Refresh data setelah kembali dari halaman edit
                              _fetchAndSetData();
                            }),
                          );
                    } else if (value == 'delete') {
                      _showDeleteConfirmationDialog(detail);
                    }
                  },
                  itemBuilder:
                      (BuildContext context) => <PopupMenuEntry<String>>[
                        const PopupMenuItem<String>(
                          value: 'edit',
                          child: ListTile(
                            leading: Icon(Icons.edit),
                            title: Text('Edit Billing'),
                          ),
                        ),
                        const PopupMenuItem<String>(
                          value: 'delete',
                          child: ListTile(
                            leading: Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            title: Text(
                              'Delete Billing',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: FutureBuilder<BillingDetail>(
        future: _billingDetailFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: Text('No data found.'));
          }

          final detail = snapshot.data!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card Informasi Utama
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          detail.eventName,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Created on ${DateFormat.yMMMd().format(detail.createdAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Amount:',
                              style: TextStyle(fontSize: 16),
                            ),
                            Text(
                              formatter.format(detail.totalPrice),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Daftar Item
                if (detail.items.isNotEmpty) ...[
                  Text(
                    'Item Details',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    elevation: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: detail.items.length,
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      itemBuilder: (context, index) {
                        final item = detail.items[index];
                        return ListTile(
                          leading: const Icon(
                            Icons.receipt_long,
                            color: Color(0xff9ea8db),
                          ),
                          title: Text(item.name),
                          trailing: Text(
                            formatter.format(item.price),
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Daftar Partisipan
                Text(
                  'Participants (${detail.participants.length})',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: detail.participants.length,
                  itemBuilder: (context, index) {
                    final participant = detail.participants[index];
                    final isCreator = participant.uid == detail.creatorUid;
                    final isCurrentUser = participant.uid == currentUser?.uid;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Color(0xff9ea8db),
                          child: Text(
                            participant.name[0].toUpperCase(),
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        title: Text(
                          '${participant.name}${isCurrentUser ? " (You)" : ""}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Owes: ${formatter.format(participant.amountOwed)}',
                        ),
                        trailing:
                            isCreator
                                ? const Chip(
                                  avatar: Icon(
                                    Icons.star,
                                    color: Colors.amber,
                                    size: 16,
                                  ),
                                  label: Text('Creator'),
                                  padding: EdgeInsets.all(2),
                                )
                                : participant.hasPaid
                                ? Chip(
                                  label: const Text("Paid"),
                                  backgroundColor: Colors.green.shade100,
                                  labelStyle: TextStyle(
                                    color: Colors.green.shade800,
                                  ),
                                )
                                : isCurrentUser
                                ? ElevatedButton(
                                  onPressed: () {
                                    /* TODO: Implement payment */
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green.shade100,
                                    foregroundColor: Colors.green.shade800,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20.0),
                                    ),
                                  ),
                                  child: const Text(
                                    'Pay Amount',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                                : (currentUser?.uid == detail.creatorUid &&
                                    !isCurrentUser)
                                ? TextButton(
                                  onPressed: () {
                                    _firestoreService.sendPaymentReminder(
                                      recipientUid:
                                          detail.participants[index].uid,
                                      senderUid: detail.creatorUid,
                                      recipientName:
                                          detail.participants[index].name,
                                      senderName: _userName,
                                      billingName: detail.eventName,
                                      amountOwed:
                                          detail.participants[index].amountOwed,
                                      billingId: detail.billingId,
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Reminder sent to ${participant.name}',
                                        ),
                                        backgroundColor: Color(0xff9ea8db),
                                      ),
                                    );
                                  },
                                  style: TextButton.styleFrom(
                                    backgroundColor: Colors.orange.shade100,
                                    foregroundColor: Colors.orange.shade800,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20.0),
                                    ),
                                  ),
                                  child: const Text(
                                    'Send Reminder',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                                : Chip(
                                  label: Text("Unpaid"),
                                  backgroundColor: Colors.grey.shade300,
                                ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
