// lib/screens/home_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:split_bill_app/services/firestore.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final User? currentUser = FirebaseAuth.instance.currentUser;

  String? _name;
  String? _email;
  Stream<QuerySnapshot>? _billingsStream;

  final formatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ');

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  void _initializeData() {
    if (currentUser != null) {
      fetchUserData();
      _billingsStream = _firestoreService.getBillingsStream(currentUser!.uid);
    }
  }

  void fetchUserData() async {
    if (currentUser != null) {
      final data = await _firestoreService.getPerson(currentUser!.uid);
      if (data != null && mounted) {
        setState(() {
          _name = data['name'];
          _email = data['email'];
        });
      }
    }
  }

  void logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      // Menggunakan popAndPushNamed agar tidak bisa kembali ke home setelah logout
      Navigator.of(context).popAndPushNamed('/login');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account has been logged out!'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // --- Fungsi Top Up yang sudah ada ---
  void topUp() {
    final controller = TextEditingController();
    final scaffoldContext = context; // Simpan context sebelum showDialog

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Add balance'),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(hintText: 'Enter amount'),
              autofocus: true,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: Colors.red),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  final input = controller.text.trim();
                  if (input.isEmpty || int.tryParse(input) == null) {
                    return;
                  }
                  final amount = int.parse(input);
                  Navigator.pop(context); // Tutup dialog

                  try {
                    await _firestoreService.topUpBalance(
                      currentUser!.uid,
                      amount,
                    );
                    // fetchUserData() tidak perlu dipanggil karena StreamBuilder akan update otomatis
                    ScaffoldMessenger.of(scaffoldContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Balance topped up by ${formatter.format(amount)}',
                        ),
                        backgroundColor: Colors.green,
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(scaffoldContext).showSnackBar(
                      SnackBar(
                        content: Text('Failed to top up: $e'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                child: const Text(
                  'Confirm',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
    );
  }

  void _acceptBilling(String billingId) async {
    try {
      await _firestoreService.acceptBilling(billingId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bill paid successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        // fetchUserData() tidak perlu karena StreamBuilder akan handle
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error: ${e.toString().replaceAll("Exception: ", "")}',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Home',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
        ),
      ),
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              UserAccountsDrawerHeader(
                decoration: const BoxDecoration(color: Color(0xff9ea8db)),
                accountName: Text(
                  _name ?? 'Loading...',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                accountEmail: Text(_email ?? ''),
                currentAccountPicture: const CircleAvatar(
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person, color: Colors.black, size: 50),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.home),
                title: const Text('Home'),
                onTap: () {
                  Navigator.pop(context);
                },
              ),
              // --- [DIUBAH] Tombol Top Up ditambahkan di sini ---
              ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Top Up Balance'),
                onTap: () {
                  Navigator.pop(context); // Tutup drawer
                  topUp(); // Panggil fungsi top up
                },
              ),
              ListTile(
                leading: const Icon(Icons.post_add),
                title: const Text('Add Billing'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/form-billing');
                },
              ),
              ListTile(
                leading: const Icon(Icons.group),
                title: const Text('Friends'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/friend');
                },
              ),
              ListTile(
                leading: const Icon(Icons.group_add),
                title: const Text('Friend Requests'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/request');
                },
              ),
              ListTile(
                leading: const Icon(Icons.mail),
                title: const Text('Inbox'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/inbox');
                },
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('History'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(
                    context,
                    '/history',
                    arguments: currentUser!.uid,
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Logout'),
                onTap: logout,
              ),
            ],
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back,',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  _name ?? '...',
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: StreamBuilder<DocumentSnapshot>(
              stream:
                  currentUser != null
                      ? FirebaseFirestore.instance
                          .collection('person')
                          .doc(currentUser!.uid)
                          .snapshots()
                      : null,
              builder: (context, snapshot) {
                if (!snapshot.hasData ||
                    snapshot.connectionState == ConnectionState.waiting) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Color(0xff9ea8db),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  );
                }
                final data = snapshot.data!.data() as Map<String, dynamic>;
                final balance = data['balance'] ?? 0;
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Color(0xff9ea8db),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your account balance',
                        style: TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                      const SizedBox(height: 15),
                      Text(
                        formatter.format(balance),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                          color: Colors.black,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'Recent Billings',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _billingsStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No billings found.',
                      style: TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  );
                }
                final billings = snapshot.data!.docs;

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  itemCount: billings.length,
                  itemBuilder: (context, index) {
                    final doc = billings[index];
                    final data = doc.data() as Map<String, dynamic>;
                    final eventName = data['eventName'];
                    final creatorUid = data['creatorUid'];
                    final participantsDetails = Map<String, dynamic>.from(
                      data['participantsDetails'],
                    );
                    final myDetails = participantsDetails[currentUser!.uid];
                    if (myDetails == null) return const SizedBox.shrink();
                    final amountOwed = myDetails['amountOwed'];
                    final hasPaid = myDetails['hasPaid'];
                    final isCreator = creatorUid == currentUser!.uid;

                    Widget statusWidget;
                    if (isCreator) {
                      statusWidget = const Chip(
                        label: Text('You Created'),
                        backgroundColor: Colors.blueAccent,
                        labelStyle: TextStyle(color: Colors.white),
                      );
                    } else if (hasPaid) {
                      statusWidget = const Chip(
                        label: Text('Paid'),
                        backgroundColor: Colors.green,
                        labelStyle: TextStyle(color: Colors.white),
                      );
                    } else {
                      statusWidget = ElevatedButton(
                        onPressed: () => _acceptBilling(doc.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                        ),
                        child: Text('Pay ${formatter.format(amountOwed)}'),
                      );
                    }

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      child: ListTile(
                        onTap: () {
                          Navigator.pushNamed(
                            context,
                            '/billing-detail',
                            arguments: [doc.id, currentUser!.uid],
                          );
                        },
                        leading: const CircleAvatar(
                          backgroundColor: Color(0xff9ea8db),
                          child: Icon(Icons.receipt_long, color: Colors.white),
                        ),
                        title: Text(
                          eventName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Total: ${formatter.format(data['totalPrice'])}',
                        ),
                        trailing: statusWidget,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
