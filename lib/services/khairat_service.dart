import 'dart:async';
import 'dart:convert';
import '../models.dart';
import 'storage_service.dart';

/// Khairat management service
class KhairatService {
  static final KhairatService instance = KhairatService._internal();
  KhairatService._internal();

  final StorageService _storage = StorageService.instance;
  
  // Data cache
  Map<String, Map<String, dynamic>> _khairatSettings = {};
  List<KhairatPayment> _payments = [];
  
  // Streams
  final _statisticsStreamController = StreamController<Map<String, dynamic>>.broadcast();
  
  Stream<Map<String, dynamic>> get statisticsStream => _statisticsStreamController.stream;
  
  /// Initialize service
  Future<void> initialize() async {
    await loadKhairatData();
  }
  
  /// Load khairat data
  Future<bool> loadKhairatData() async {
    try {
      // Load settings
      final settingsContent = await _storage.readTextFile(_storage.khairatPath);
      if (settingsContent != null && settingsContent.isNotEmpty) {
        final jsonData = jsonDecode(settingsContent);
        if (jsonData is Map) {
          _khairatSettings = Map<String, Map<String, dynamic>>.from(
            jsonData.map((key, value) => MapEntry(key, Map<String, dynamic>.from(value)))
          );
        }
      }
      
      // Load payments
      final paymentsPath = '${_storage.basePath}/khairat_payments.json';
      final paymentsContent = await _storage.readTextFile(paymentsPath);
      if (paymentsContent != null && paymentsContent.isNotEmpty) {
        final jsonData = jsonDecode(paymentsContent);
        if (jsonData is List) {
          _payments = jsonData.map((item) => KhairatPayment.fromJson(item)).toList();
        }
      }
      
      _updateStatistics();
      return true;
    } catch (e) {
      print('Load khairat data error: $e');
      return false;
    }
  }
  
  /// Save khairat settings
  Future<bool> _saveKhairatSettings() async {
    try {
      return await _storage.writeTextFile(
        _storage.khairatPath,
        jsonEncode(_khairatSettings),
      );
    } catch (e) {
      print('Save khairat settings error: $e');
      return false;
    }
  }
  
  /// Save payments
  Future<bool> _savePayments() async {
    try {
      final paymentsPath = '${_storage.basePath}/khairat_payments.json';
      final jsonData = _payments.map((p) => p.toJson()).toList();
      return await _storage.writeTextFile(
        paymentsPath,
        jsonEncode(jsonData),
      );
    } catch (e) {
      print('Save payments error: $e');
      return false;
    }
  }
  
  /// Get khairat settings for a masjid
  Map<String, dynamic> getKhairatSettings(String masjidId) {
    return _khairatSettings[masjidId] ?? {
      'amount': 50.0,
      'enabled': true,
      'bankName': 'Maybank',
      'accountNumber': '',
      'accountName': '',
    };
  }
  
  /// Update khairat settings
  Future<bool> updateKhairatSettings(String masjidId, Map<String, dynamic> settings) async {
    _khairatSettings[masjidId] = settings;
    
    final success = await _saveKhairatSettings();
    if (success) {
      _updateStatistics();
    }
    
    return success;
  }
  
  /// Add payment record
  Future<bool> addPayment(KhairatPayment payment) async {
    _payments.add(payment);
    
    final success = await _savePayments();
    if (success) {
      _updateStatistics();
    }
    
    return success;
  }
  
  /// Verify payment
  Future<bool> verifyPayment(String paymentId) async {
    final index = _payments.indexWhere((p) => p.id == paymentId);
    if (index == -1) return false;
    
    final payment = _payments[index];
    _payments[index] = KhairatPayment(
      id: payment.id,
      qariahId: payment.qariahId,
      amount: payment.amount,
      paymentDate: payment.paymentDate,
      paymentMethod: payment.paymentMethod,
      referenceNumber: payment.referenceNumber,
      isVerified: true,
    );
    
    final success = await _savePayments();
    if (success) {
      _updateStatistics();
    }
    
    return success;
  }
  
  /// Get payments for a qariah
  List<KhairatPayment> getPaymentsByQariah(String qariahId) {
    return _payments.where((p) => p.qariahId == qariahId).toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
  }
  
  /// Get recent payments
  List<KhairatPayment> getRecentPayments({int limit = 50}) {
    final sorted = List<KhairatPayment>.from(_payments)
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    
    return sorted.take(limit).toList();
  }
  
  /// Get payment statistics
  Map<String, dynamic> getPaymentStatistics({String? masjidId}) {
    // This would need to be integrated with QariahService
    // to get actual member counts by masjid
    
    final now = DateTime.now();
    final thisMonth = _payments.where((p) {
      return p.paymentDate.year == now.year && 
             p.paymentDate.month == now.month;
    }).length;
    
    final thisYear = _payments.where((p) {
      return p.paymentDate.year == now.year;
    }).length;
    
    final totalAmount = _payments.fold<double>(
      0,
      (sum, payment) => sum + payment.amount,
    );
    
    final verifiedPayments = _payments.where((p) => p.isVerified).length;
    final pendingPayments = _payments.where((p) => !p.isVerified).length;
    
    return {
      'totalPayments': _payments.length,
      'thisMonth': thisMonth,
      'thisYear': thisYear,
      'totalAmount': totalAmount,
      'verifiedPayments': verifiedPayments,
      'pendingPayments': pendingPayments,
      'totalMembers': 0, // Would need integration with QariahService
    };
  }
  
  /// Update statistics stream
  void _updateStatistics() {
    _statisticsStreamController.add(getPaymentStatistics());
  }
  
  /// Dispose resources
  void dispose() {
    _statisticsStreamController.close();
  }
}