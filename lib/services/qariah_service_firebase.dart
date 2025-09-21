// lib/services/qariah_service_firebase.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class QariahServiceFirebase {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Register qariah
  Future<bool> registerQariah({
    required String masjidId,
    required String name,
    required String phoneNumber,
    required String icNumber,
    required String address,
  }) async {
    try {
      await _firestore
          .collection('masjids')
          .doc(masjidId)
          .collection('qariah')
          .add({
        'name': name,
        'phoneNumber': phoneNumber,
        'icNumber': icNumber,
        'address': address,
        'registeredAt': FieldValue.serverTimestamp(),
        'status': 'pending',
        'isKhairatMember': false,
      });
      return true;
    } catch (e) {
      print('Register qariah error: $e');
      return false;
    }
  }

  // Get qariah list (admin)
  Stream<QuerySnapshot> getQariahList(String masjidId) {
    return _firestore
        .collection('masjids')
        .doc(masjidId)
        .collection('qariah')
        .orderBy('registeredAt', descending: true)
        .snapshots();
  }

  // Verify qariah (admin only)
  Future<bool> verifyQariah(String masjidId, String qariahId) async {
    try {
      await _firestore
          .collection('masjids')
          .doc(masjidId)
          .collection('qariah')
          .doc(qariahId)
          .update({
        'status': 'verified',
        'verifiedAt': FieldValue.serverTimestamp(),
      });
      return true;
    } catch (e) {
      return false;
    }
  }
}