// history_page.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:split_bill_app/services/firestore.dart';

class HistoryPage extends StatefulWidget {
  final String userId;
  const HistoryPage({super.key, required this.userId});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final FirestoreService _firestoreService = FirestoreService();
  late Future<List<Map<String, dynamic>>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = _firestoreService.getHistory(widget.userId);
  }

  Future<Map<String, dynamic>?> _getBillingById(String billingId) async {
    final doc =
        await FirebaseFirestore.instance
            .collection('billings')
            .doc(billingId)
            .get();
    if (doc.exists) {
      final data = doc.data()!;
      data['id'] = doc.id;
      return data;
    }
    return null;
  }

  Future<void> _deleteHistory(String historyDocId) async {
    await FirebaseFirestore.instance
        .collection('history')
        .doc(historyDocId)
        .delete();
    setState(() {
      _historyFuture = _firestoreService.getHistory(widget.userId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('Riwayat Transaksi'),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Terjadi kesalahan: [${snapshot.error}'));
          }
          final historyList = snapshot.data ?? [];
          if (historyList.isEmpty) {
            return const Center(child: Text('Tidak ada riwayat transaksi.'));
          }
          return ListView.builder(
            itemCount: historyList.length,
            itemBuilder: (context, index) {
              final history = historyList[index];
              return FutureBuilder<Map<String, dynamic>?>(
                future: _getBillingById(history['billingId']),
                builder: (context, billingSnapshot) {
                  if (billingSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const ListTile(title: Text('Memuat...'));
                  }
                  final billing = billingSnapshot.data;
                  if (billing == null) {
                    return ListTile(title: Text('Tagihan tidak ditemukan'));
                  }
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: const Icon(
                        Icons.receipt_long,
                        color: Colors.teal,
                      ),
                      title: Text(
                        billing['eventName'] ??
                            billing['billingName'] ??
                            billing['id'],
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        billing['createdAt'] != null &&
                                billing['createdAt'] is Timestamp
                            ? (billing['createdAt'] as Timestamp)
                                .toDate()
                                .toLocal()
                                .toString()
                                .split('.')[0]
                            : 'Tanggal tidak tersedia',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Rp ${history['amount']}',
                            style: const TextStyle(
                              color: Colors.teal,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () async {
                              // Find the history doc id (need to query by fields)
                              final query =
                                  await FirebaseFirestore.instance
                                      .collection('history')
                                      .where('uid', isEqualTo: widget.userId)
                                      .where(
                                        'billingId',
                                        isEqualTo: history['billingId'],
                                      )
                                      .where(
                                        'amount',
                                        isEqualTo: history['amount'],
                                      )
                                      .get();
                              if (query.docs.isNotEmpty) {
                                await _deleteHistory(query.docs.first.id);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
