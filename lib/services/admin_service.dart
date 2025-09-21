import 'dart:convert';
import '../models.dart';
import 'storage_service.dart';

/// Admin activity logging and audit service
class AdminService {
  static final AdminService instance = AdminService._internal();
  AdminService._internal();

  final StorageService _storage = StorageService.instance;
  List<AdminLog> _logs = [];
  
  /// Initialize service
  Future<void> initialize() async {
    await loadLogs();
  }
  
  /// Load admin logs
  Future<bool> loadLogs() async {
    try {
      final content = await _storage.readTextFile(_storage.adminLogPath);
      
      if (content == null || content.isEmpty) {
        _logs = [];
        return true;
      }
      
      final jsonData = jsonDecode(content);
      if (jsonData is List) {
        _logs = jsonData.map((item) => AdminLog.fromJson(item)).toList();
        _logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      }
      
      return true;
    } catch (e) {
      print('Load admin logs error: $e');
      return false;
    }
  }
  
  /// Save logs
  Future<bool> _saveLogs() async {
    try {
      final jsonData = _logs.map((log) => log.toJson()).toList();
      return await _storage.writeTextFile(
        _storage.adminLogPath,
        jsonEncode(jsonData),
      );
    } catch (e) {
      print('Save admin logs error: $e');
      return false;
    }
  }
  
  /// Log admin action
  Future<void> logAction({
    required String adminId,
    required String action,
    required String details,
    String? masjidId,
  }) async {
    final log = AdminLog(
      adminId: adminId,
      action: action,
      details: details,
      masjidId: masjidId,
    );
    
    _logs.insert(0, log);
    
    // Keep only last 1000 logs
    if (_logs.length > 1000) {
      _logs = _logs.take(1000).toList();
    }
    
    await _saveLogs();
  }
  
  /// Log admin activity (alias for logAction)
  Future<void> logActivity({
    required String action,
    required String details,
    String? masjidId,
    String? adminId,
  }) async {
    await logAction(
      adminId: adminId ?? 'Admin',
      action: action,
      details: details,
      masjidId: masjidId,
    );
  }
  
  /// Get recent logs
  Future<List<AdminLog>> getRecentLogs({
    String? masjidId,
    int limit = 50,
  }) async {
    await loadLogs();
    
    var filteredLogs = _logs;
    
    if (masjidId != null) {
      filteredLogs = _logs.where((log) => log.masjidId == masjidId).toList();
    }
    
    return filteredLogs.take(limit).toList();
  }
  
  /// Get logs by date range
  Future<List<AdminLog>> getLogsByDateRange({
    required DateTime startDate,
    required DateTime endDate,
    String? masjidId,
  }) async {
    await loadLogs();
    
    var filteredLogs = _logs.where((log) {
      return log.timestamp.isAfter(startDate) && 
             log.timestamp.isBefore(endDate);
    }).toList();
    
    if (masjidId != null) {
      filteredLogs = filteredLogs.where((log) => log.masjidId == masjidId).toList();
    }
    
    return filteredLogs;
  }
  
  /// Get logs by action
  Future<List<AdminLog>> getLogsByAction({
    required String action,
    String? masjidId,
  }) async {
    await loadLogs();
    
    var filteredLogs = _logs.where((log) => 
      log.action.toLowerCase().contains(action.toLowerCase())
    ).toList();
    
    if (masjidId != null) {
      filteredLogs = filteredLogs.where((log) => log.masjidId == masjidId).toList();
    }
    
    return filteredLogs;
  }
  
  /// Export logs
  Future<String?> exportLogs(String destinationPath, {String? masjidId}) async {
    try {
      var logsToExport = _logs;
      
      if (masjidId != null) {
        logsToExport = _logs.where((log) => log.masjidId == masjidId).toList();
      }
      
      final jsonData = logsToExport.map((log) => log.toJson()).toList();
      await _storage.writeTextFile(destinationPath, jsonEncode(jsonData));
      
      return destinationPath;
    } catch (e) {
      print('Export logs error: $e');
      return null;
    }
  }
  
  /// Clear old logs
  Future<void> clearOldLogs({int daysToKeep = 90}) async {
    final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));
    
    _logs.removeWhere((log) => log.timestamp.isBefore(cutoffDate));
    
    await _saveLogs();
  }
}