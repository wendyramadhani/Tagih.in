import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:split_bill_app/models/notification_model.dart';
import 'package:split_bill_app/services/firestore.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final User? currentUser = FirebaseAuth.instance.currentUser;

  // Fungsi untuk menandai notifikasi sebagai sudah dibaca
  Future<void> _markAsRead(String notificationId, String billingID) async {
    try {
      print('bill id = $billingID');
      await _firestoreService.acceptBilling(billingID);
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      print("Error marking notification as read: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body:
          currentUser == null
              ? const Center(child: Text('Please log in to see notifications.'))
              : StreamBuilder<List<UserNotification>>(
                // Gunakan stream dari FirestoreService
                stream: _firestoreService.getNotificationsForUser(
                  currentUser!.uid,
                ),
                builder: (context, snapshot) {
                  // Handle state loading
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  // Handle error
                  if (snapshot.hasError) {
                    return Center(child: Text('Error: ${snapshot.error}'));
                  }
                  // Handle jika tidak ada data atau data kosong
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.notifications_off_outlined,
                            size: 80,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No notifications yet.',
                            style: TextStyle(fontSize: 18, color: Colors.grey),
                          ),
                        ],
                      ),
                    );
                  }

                  // Jika data tersedia, tampilkan dalam list
                  final notifications = snapshot.data!;

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8.0),
                    itemCount: notifications.length,
                    itemBuilder: (context, index) {
                      final notif = notifications[index];
                      final billingID = notifications[index].billingId;
                      final timeAgo = formatTimeAgo(notif.createdAt);

                      return Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color:
                                notif.isRead
                                    ? Colors.transparent
                                    : Colors.blue.shade200,
                            width: 1,
                          ),
                        ),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor:
                                notif.isRead
                                    ? Colors.grey.shade300
                                    : Color(0xff9ea8db),
                            child: Icon(
                              Icons.receipt_long,
                              color:
                                  notif.isRead
                                      ? Colors.grey.shade700
                                      : Colors.white,
                            ),
                          ),
                          title: RichText(
                            text: TextSpan(
                              style: DefaultTextStyle.of(
                                context,
                              ).style.copyWith(fontSize: 15),
                              children: <TextSpan>[
                                TextSpan(
                                  text: notif.senderName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const TextSpan(text: ' sent a reminder for '),
                                TextSpan(
                                  text: '"${notif.billingName}"',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 4.0),
                                child: Text(
                                  'Amount: 	${NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ').format(notif.amountOwed)}\n$timeAgo',
                                  style: TextStyle(
                                    color: Colors.grey.shade600,
                                    height: 1.4,
                                  ),
                                ),
                              ),
                              if (!notif.isRead)
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () async {
                                          await _markAsRead(
                                            notif.notificationId,
                                            billingID,
                                          );
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'You have accepted the bill for ${notif.billingName}',
                                              ),
                                            ),
                                          );
                                          setState(() {});
                                        },
                                        icon: const Icon(Icons.check),
                                        label: const Text('Accept Bill'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              Colors.green.shade400,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 6,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              18.0,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete,
                                        color: Colors.red,
                                      ),
                                      tooltip: 'Delete Notification',
                                      onPressed: () async {
                                        await _firestoreService
                                            .deleteNotification(
                                              notif.notificationId,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Notification deleted.',
                                            ),
                                          ),
                                        );
                                        setState(() {});
                                      },
                                    ),
                                  ],
                                )
                              else
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 8.0),
                                      child: Text(
                                        'Accepted',
                                        style: TextStyle(
                                          color: Colors.green.shade600,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete,
                                        color: Colors.red,
                                      ),
                                      tooltip: 'Delete Notification',
                                      onPressed: () async {
                                        await _firestoreService
                                            .deleteNotification(
                                              notif.notificationId,
                                            );
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Notification deleted.',
                                            ),
                                          ),
                                        );
                                        setState(() {});
                                      },
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          trailing:
                              notif.isRead
                                  ? null
                                  : const Icon(
                                    Icons.circle,
                                    color: Colors.blueAccent,
                                    size: 12,
                                  ),
                          isThreeLine: true,
                          onTap: () {
                            // Tandai notifikasi sebagai sudah dibaca
                            if (!notif.isRead) {
                              _markAsRead(notif.notificationId, billingID);
                            }

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${notif.billingName} has been accepted.',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  );
                },
              ),
    );
  }

  // Fungsi helper untuk format waktu
  String formatTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return '${difference.inSeconds} seconds ago';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} minutes ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} hours ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return DateFormat.yMMMd().format(dateTime);
    }
  }
}
