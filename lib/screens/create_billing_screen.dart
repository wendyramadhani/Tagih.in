// lib/screens/create_billing_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:split_bill_app/models/billing_detail_model.dart';
import 'package:split_bill_app/services/firestore.dart';

// Helper class to manage controllers for each item row
class _ItemController {
  final TextEditingController name;
  final TextEditingController price;

  _ItemController({required String name, required String price})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price);

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class CreateBillingScreen extends StatefulWidget {
  final BillingDetail? billingDetail;

  const CreateBillingScreen({Key? key, this.billingDetail}) : super(key: key);

  @override
  State<CreateBillingScreen> createState() => _CreateBillingScreenState();
}

class _CreateBillingScreenState extends State<CreateBillingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _eventNameController = TextEditingController();
  final _totalPriceController = TextEditingController();
  final _firestoreService = FirestoreService();

  final List<_ItemController> _itemControllers = [];
  bool _isInitialized = false;

  final List<Map<String, String>> _selectedFriends = [];
  List<Map<String, String>> _availableFriends = [];
  bool _isLoadingFriends = true;
  bool _isSubmitting = false;

  bool get _isUpdateMode => widget.billingDetail != null;

  @override
  void initState() {
    super.initState();
    _loadFriendsFromFirestore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      if (_isUpdateMode) {
        _initializeFromExistingBilling(widget.billingDetail!);
      } else {
        final routeArg = ModalRoute.of(context)?.settings.arguments;
        if (routeArg is Map<String, dynamic>) {
          _initializeFromOcrData(routeArg);
        } else {
          _addNewBlankItem();
        }
      }
      _isInitialized = true;
    }
  }

  void _initializeFromExistingBilling(BillingDetail detail) async {
    _eventNameController.text = detail.eventName;

    for (final item in detail.items) {
      _addItemController(name: item.name, price: item.price.toString());
    }

    await _loadFriendsFromFirestore();

    setState(() {
      _selectedFriends.clear();
      for (final participant in detail.participants) {
        if (participant.uid != detail.creatorUid) {
          final friendData = _availableFriends.firstWhere(
            (friend) => friend['uid'] == participant.uid,
            orElse: () => {'uid': participant.uid, 'name': participant.name},
          );
          _selectedFriends.add(friendData);
        }
      }
    });

    _calculateAndUpdateTotal();
  }

  void _initializeFromOcrData(Map<String, dynamic> ocrData) {
    _eventNameController.text = ocrData['nama_struk']?.toString() ?? '';
    final itemsList = ocrData['items'] as List<dynamic>?;

    if (itemsList != null && itemsList.isNotEmpty) {
      for (final item in itemsList) {
        if (item is Map) {
          final name = item['nama']?.toString() ?? 'Item';
          final price = (item['harga'] as num?)?.round().toString() ?? '0';
          _addItemController(name: name, price: price);
        }
      }
    } else {
      _addNewBlankItem();
    }
    _calculateAndUpdateTotal();
  }

  void _addItemController({required String name, required String price}) {
    final controller = _ItemController(name: name, price: price);
    controller.price.addListener(_calculateAndUpdateTotal);
    _itemControllers.add(controller);
  }

  void _addNewBlankItem() {
    setState(() {
      _addItemController(name: '', price: '0');
    });
  }

  void _removeItem(int index) {
    setState(() {
      _itemControllers[index].price.removeListener(_calculateAndUpdateTotal);
      _itemControllers[index].dispose();
      _itemControllers.removeAt(index);
      _calculateAndUpdateTotal();
    });
  }

  void _calculateAndUpdateTotal() {
    double total = 0;
    for (final itemController in _itemControllers) {
      total += double.tryParse(itemController.price.text) ?? 0;
    }
    if (mounted) {
      setState(() {
        _totalPriceController.text = total.round().toString();
      });
    }
  }

  @override
  void dispose() {
    _eventNameController.dispose();
    _totalPriceController.dispose();
    for (final controller in _itemControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadFriendsFromFirestore() async {
    setState(() => _isLoadingFriends = true);
    try {
      final myUid = FirebaseAuth.instance.currentUser!.uid;
      final myDoc =
          await FirebaseFirestore.instance
              .collection('person')
              .doc(myUid)
              .get();
      if (!myDoc.exists || myDoc.data()?['friends'] == null) {
        if (mounted) setState(() => _isLoadingFriends = false);
        return;
      }
      final List<String> friendUids = List<String>.from(
        myDoc.data()!['friends'],
      );
      if (friendUids.isEmpty) {
        if (mounted) {
          setState(() {
            _availableFriends = [];
            _isLoadingFriends = false;
          });
        }
        return;
      }
      List<Map<String, String>> tempFriends = [];
      for (var i = 0; i < friendUids.length; i += 10) {
        final chunk = friendUids.sublist(
          i,
          (i + 10) > friendUids.length ? friendUids.length : (i + 10),
        );
        final querySnap =
            await FirebaseFirestore.instance
                .collection('person')
                .where(FieldPath.documentId, whereIn: chunk)
                .get();
        for (var doc in querySnap.docs) {
          final data = doc.data();
          tempFriends.add({
            'uid': doc.id,
            'name': (data['name'] ?? data['email'] ?? 'Unknown') as String,
          });
        }
      }
      tempFriends.sort((a, b) => a['name']!.compareTo(b['name']!));
      if (mounted) {
        setState(() {
          _availableFriends = tempFriends;
          _isLoadingFriends = false;
        });
      }
    } catch (e) {
      debugPrint('Failed to load friends: $e');
      if (mounted) {
        setState(() => _isLoadingFriends = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading friends: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_itemControllers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one item.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (_selectedFriends.isEmpty && !_isUpdateMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select at least one friend'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final eventName = _eventNameController.text;
      final totalPrice = double.parse(_totalPriceController.text);
      final creatorUid = FirebaseAuth.instance.currentUser!.uid;
      final participantUids = [
        creatorUid,
        ..._selectedFriends.map((friend) => friend['uid']!).toList(),
      ];
      final itemsData =
          _itemControllers.map((controller) {
            return {
              'name': controller.name.text,
              'price': int.tryParse(controller.price.text) ?? 0,
            };
          }).toList();

      if (_isUpdateMode) {
        await _firestoreService.updateBilling(
          billingId: widget.billingDetail!.billingId,
          eventName: eventName,
          totalPrice: totalPrice,
          items: itemsData,
          participantUids: participantUids,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Billing updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        await _firestoreService.createBilling(
          eventName: eventName,
          totalPrice: totalPrice,
          creatorUid: creatorUid,
          participantUids: participantUids,
          items: itemsData,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Billing created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Operation failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isUpdateMode ? 'Update Billing' : 'Create Billing'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // --- [BARU] Tombol untuk Scan OCR ---
              if (!_isUpdateMode) // Hanya tampilkan di mode create
                Padding(
                  padding: const EdgeInsets.only(bottom: 24.0),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Scan Receipt to Autofill'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      foregroundColor: Theme.of(context).primaryColor,
                      side: BorderSide(
                        color: Theme.of(context).primaryColor.withOpacity(0.5),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      // Ganti halaman saat ini dengan halaman OCR
                      Navigator.pushReplacementNamed(context, '/ocr');
                    },
                  ),
                ),
              TextFormField(
                controller: _eventNameController,
                decoration: const InputDecoration(
                  labelText: 'Event Name',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.event),
                ),
                validator:
                    (v) =>
                        (v == null || v.isEmpty)
                            ? 'Please enter an event name'
                            : null,
              ),
              const SizedBox(height: 24),
              const Text(
                'Items',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _itemControllers.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12.0),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextFormField(
                            controller: _itemControllers[index].name,
                            decoration: const InputDecoration(
                              labelText: 'Item Name',
                              border: OutlineInputBorder(),
                            ),
                            validator:
                                (v) =>
                                    (v == null || v.isEmpty)
                                        ? 'Required'
                                        : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _itemControllers[index].price,
                            decoration: const InputDecoration(
                              labelText: 'Price',
                              border: OutlineInputBorder(),
                              prefixText: 'Rp ',
                            ),
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              if (v == null || v.isEmpty) return 'Required';
                              return double.tryParse(v) == null
                                  ? 'Invalid'
                                  : null;
                            },
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            color: Colors.red.shade400,
                          ),
                          onPressed: () => _removeItem(index),
                        ),
                      ],
                    ),
                  );
                },
              ),
              TextButton.icon(
                onPressed: _addNewBlankItem,
                icon: const Icon(Icons.add),
                label: const Text('Add Item'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _totalPriceController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Total Price (Calculated)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.attach_money),
                  filled: true,
                  fillColor: Color(0xFFf0f0f0),
                ),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              const Text(
                'Split With',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_isLoadingFriends)
                const Center(child: CircularProgressIndicator())
              else if (_availableFriends.isEmpty && _selectedFriends.isEmpty)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(8.0),
                    child: Text(
                      'No friends found. Please add friends first.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              else ...[
                if (_selectedFriends.isNotEmpty) ...[
                  const Text('Selected:'),
                  Wrap(
                    spacing: 8,
                    children:
                        _selectedFriends.map((f) {
                          return Chip(
                            label: Text(f['name']!),
                            backgroundColor: const Color(
                              0xff9ea8db,
                            ).withOpacity(0.3),
                            deleteIcon: const Icon(Icons.cancel, size: 18),
                            onDeleted:
                                () => setState(
                                  () => _selectedFriends.removeWhere(
                                    (s) => s['uid'] == f['uid'],
                                  ),
                                ),
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_availableFriends
                    .where(
                      (f) => !_selectedFriends.any((s) => s['uid'] == f['uid']),
                    )
                    .isNotEmpty)
                  const Text('Available:'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children:
                      _availableFriends
                          .where(
                            (f) =>
                                !_selectedFriends.any(
                                  (s) => s['uid'] == f['uid'],
                                ),
                          )
                          .map(
                            (f) => ActionChip(
                              avatar: CircleAvatar(
                                backgroundColor: const Color(0xff9ea8db),
                                child: Text(
                                  f['name']![0],
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                              label: Text(f['name']!),
                              onPressed:
                                  () => setState(() => _selectedFriends.add(f)),
                            ),
                          )
                          .toList(),
                ),
              ],
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff9ea8db),
                  ),
                  onPressed: _isSubmitting ? null : _onSubmit,
                  child:
                      _isSubmitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                            _isUpdateMode ? 'Update Billing' : 'Create Billing',
                            style: const TextStyle(
                              fontSize: 16,
                              color: Colors.white,
                            ),
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
