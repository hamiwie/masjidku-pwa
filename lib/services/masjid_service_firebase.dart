// lib/services/masjid_service_firebase.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'dart:math';

class MasjidServiceFirebase {
  static final MasjidServiceFirebase _instance = MasjidServiceFirebase._internal();
  factory MasjidServiceFirebase() => _instance;
  MasjidServiceFirebase._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Generate unique masjid code
  String _generateMasjidCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    return List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
  }

  // Create new masjid
  Future<String?> createMasjid({
    required String name,
    required String address,
    required String state,
    required String postcode,
    File? logoImage,
  }) async {
    try {
      String? logoUrl;
      
      // Upload logo if provided
      if (logoImage != null) {
        final ref = _storage.ref().child('masjids/logos/${DateTime.now().millisecondsSinceEpoch}.jpg');
        await ref.putFile(logoImage);
        logoUrl = await ref.getDownloadURL();
      }
      
      // Generate unique code
      String code = _generateMasjidCode();
      bool codeExists = true;
      
      while (codeExists) {
        final existing = await _firestore
            .collection('masjids')
            .where('code', isEqualTo: code)
            .get();
        
        if (existing.docs.isEmpty) {
          codeExists = false;
        } else {
          code = _generateMasjidCode();
        }
      }
      
      // Create masjid document
      final masjidRef = _firestore.collection('masjids').doc();
      await masjidRef.set({
        'name': name,
        'address': address,
        'state': state,
        'postcode': postcode,
        'logoUrl': logoUrl,
        'code': code,
        'createdAt': FieldValue.serverTimestamp(),
        'isActive': true,
      });
      
      return masjidRef.id;
    } catch (e) {
      print('Create masjid error: $e');
      return null;
    }
  }

  // Get masjid by code
  Future<DocumentSnapshot?> getMasjidByCode(String code) async {
    try {
      final query = await _firestore
          .collection('masjids')
          .where('code', isEqualTo: code.toUpperCase())
          .limit(1)
          .get();
      
      return query.docs.isNotEmpty ? query.docs.first : null;
    } catch (e) {
      print('Get masjid error: $e');
      return null;
    }
  }

  // Get masjid details
  Stream<DocumentSnapshot> getMasjidStream(String masjidId) {
    return _firestore.collection('masjids').doc(masjidId).snapshots();
  }

  // Update masjid (admin only)
  Future<bool> updateMasjid(String masjidId, Map<String, dynamic> data) async {
    try {
      await _firestore.collection('masjids').doc(masjidId).update(data);
      return true;
    } catch (e) {
      print('Update masjid error: $e');
      return false;
    }
  }
}