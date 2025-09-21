import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:csv/csv.dart';
import '../models.dart';
import 'storage_service.dart';

/// Meta-analytical qariah data service with Malaysian validation and real-time sync
class QariahService {
  static final QariahService instance = QariahService._internal();
  QariahService._internal();

  final StorageService _storage = StorageService.instance;
  
  // Real-time data management
  List<Qariah> _qariahList = [];
  final _qariahStreamController = StreamController<List<Qariah>>.broadcast();
  final _changeStreamController = StreamController<QariahChangeEvent>.broadcast();
  final _allQariahStreamController = StreamController<List<Qariah>>.broadcast();
  final _lectureStreamController = StreamController<List<Qariah>>.broadcast();
  
  // Change tracking
  Timer? _autoSaveTimer;
  bool _hasUnsavedChanges = false;
  
  /// In-memory cache for optimized performance
  List<Qariah> get qariahList => List.unmodifiable(_qariahList);
  
  /// Real-time streams
  Stream<List<Qariah>> get qariahStream => _qariahStreamController.stream;
  Stream<QariahChangeEvent> get changeStream => _changeStreamController.stream;
  Stream<List<Qariah>> get allQariahStream => _allQariahStreamController.stream;
  Stream<List<Qariah>> get lectureStream => _lectureStreamController.stream;
  
  // Malaysian state list
  static const List<String> malaysianStates = [
    'Johor', 'Kedah', 'Kelantan', 'Melaka', 'Negeri Sembilan',
    'Pahang', 'Perak', 'Perlis', 'Pulau Pinang', 'Sabah',
    'Sarawak', 'Selangor', 'Terengganu', 'Wilayah Persekutuan Kuala Lumpur',
    'Wilayah Persekutuan Labuan', 'Wilayah Persekutuan Putrajaya'
  ];

  /// Initialize service with auto-sync capabilities
  Future<void> initialize() async {
    await loadQariahData();
    
    // Setup auto-save every 5 seconds if there are changes
    _autoSaveTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (_hasUnsavedChanges) {
        _saveQariahData();
      }
    });
  }

  /// Strategic data loading with error resilience
  Future<bool> loadQariahData() async {
    try {
      final csvContent = await _storage.readTextFile(_storage.qariahPath);
      
      if (csvContent == null || csvContent.isEmpty) {
        // Initialize with header if file doesn't exist
        await _initializeEmptyFile();
        return true;
      }

      _qariahList = _parseQariahCsv(csvContent);
      _notifyListeners();
      return true;
    } catch (e) {
      print('Load qariah data error: $e');
      return false;
    }
  }

  /// Parse CSV with comprehensive error handling
  List<Qariah> _parseQariahCsv(String csvContent) {
    final lines = csvContent.split('\n');
    final qariahList = <Qariah>[];
    
    // Skip header if present
    final startIndex = lines.isNotEmpty && 
        lines[0].toLowerCase().contains('nama') ? 1 : 0;
    
    for (int i = startIndex; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      
      try {
        qariahList.add(Qariah.fromCsvRow(line));
      } catch (e) {
        print('Parse line error at index $i: $e');
        // Continue parsing remaining lines
      }
    }
    
    return qariahList;
  }

  /// Initialize empty CSV file with header
  Future<void> _initializeEmptyFile() async {
    await _storage.writeTextFile(
      _storage.qariahPath,
      Qariah.getCsvHeader(),
    );
  }

  /// Get qariah by ID
  Qariah? getQariahById(String id) {
    try {
      return _qariahList.firstWhere((q) => q.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Clear all qariah data
  Future<bool> clearAllQariah() async {
    try {
      _qariahList.clear();
      _hasUnsavedChanges = true;
      _notifyListeners();
      
      return await _saveQariahData();
    } catch (e) {
      print('Clear all qariah error: $e');
      return false;
    }
  }

  /// Add new qariah with Malaysian validation and real-time update
  Future<bool> addQariah(Qariah qariah) async {
    try {
      // Validate Malaysian IC if provided
      if (qariah.icNumber != null && !isValidMalaysianIC(qariah.icNumber!)) {
        print('Invalid Malaysian IC number');
        return false;
      }
      
      // Validate Malaysian phone number
      if (!isValidMalaysianPhone(qariah.phoneNumber)) {
        print('Invalid Malaysian phone number');
        return false;
      }
      
      // Check for duplicates (only in same masjid)
      if (_qariahList.any((q) => 
          q.masjidId == qariah.masjidId &&
          (q.phoneNumber == qariah.phoneNumber ||
          (qariah.icNumber != null && q.icNumber == qariah.icNumber)))) {
        print('Phone number or IC already exists in this masjid');
        return false;
      }

      // If IC provided but state/gender/birthDate not, extract them
      if (qariah.icNumber != null && (qariah.state == null || qariah.gender == null || qariah.birthDate == null)) {
        qariah = _enrichQariahFromIC(qariah);
      }

      _qariahList.add(qariah);
      _hasUnsavedChanges = true;
      
      // Notify listeners immediately
      _notifyListeners();
      _notifyChange(QariahChangeEvent(
        type: ChangeType.added,
        qariah: qariah,
        timestamp: DateTime.now(),
      ));
      
      // Save immediately for critical operations
      final success = await _saveQariahData();
      
      // Auto-sync to Google Drive if enabled
      if (success && _storage.isGoogleDriveEnabled) {
        Future.delayed(const Duration(seconds: 1), () async {
          try {
            await _storage.driveService.uploadFile(
              fileName: 'data_qariah.csv',
              content: Uint8List.fromList(utf8.encode(await _generateCsvContent())),
              mimeType: 'text/csv',
            );
            print('Qariah data synced to Google Drive');
          } catch (e) {
            print('Google Drive sync error: $e');
          }
        });
      }
      
      return success;
    } catch (e) {
      print('Add qariah error: $e');
      return false;
    }
  }

  /// Update existing qariah with real-time sync
  Future<bool> updateQariah(String id, Qariah updatedQariah) async {
    try {
      final index = _qariahList.indexWhere((q) => q.id == id);
      
      if (index == -1) {
        print('Qariah not found');
        return false;
      }

      // Validate if IC or phone changed
      if (_qariahList[index].icNumber != updatedQariah.icNumber && 
          updatedQariah.icNumber != null) {
        if (!isValidMalaysianIC(updatedQariah.icNumber!)) {
          return false;
        }
        
        // Check for duplicate IC in same masjid
        if (_qariahList.any((q) => 
            q.id != id && 
            q.masjidId == updatedQariah.masjidId &&
            q.icNumber == updatedQariah.icNumber)) {
          return false;
        }
      }
      
      if (_qariahList[index].phoneNumber != updatedQariah.phoneNumber) {
        if (!isValidMalaysianPhone(updatedQariah.phoneNumber)) {
          return false;
        }
        
        // Check for duplicate phone in same masjid
        if (_qariahList.any((q) => 
            q.id != id && 
            q.masjidId == updatedQariah.masjidId &&
            q.phoneNumber == updatedQariah.phoneNumber)) {
          return false;
        }
      }

      // Enrich data from IC if needed
      if (updatedQariah.icNumber != null && (updatedQariah.state == null || updatedQariah.gender == null || updatedQariah.birthDate == null)) {
        updatedQariah = _enrichQariahFromIC(updatedQariah);
      }

      _qariahList[index] = updatedQariah;
      _hasUnsavedChanges = true;
      
      // Notify immediately
      _notifyListeners();
      _notifyChange(QariahChangeEvent(
        type: ChangeType.updated,
        qariah: updatedQariah,
        timestamp: DateTime.now(),
      ));
      
      final success = await _saveQariahData();
      
      // Auto-sync to Google Drive if enabled
      if (success && _storage.isGoogleDriveEnabled) {
        Future.delayed(const Duration(seconds: 1), () async {
          try {
            await _storage.driveService.uploadFile(
              fileName: 'data_qariah.csv',
              content: Uint8List.fromList(utf8.encode(await _generateCsvContent())),
              mimeType: 'text/csv',
            );
            print('Updated qariah data synced to Google Drive');
          } catch (e) {
            print('Google Drive sync error: $e');
          }
        });
      }
      
      return success;
    } catch (e) {
      print('Update qariah error: $e');
      return false;
    }
  }

  /// Delete qariah with cascade for family members
  Future<bool> deleteQariah(String id) async {
    try {
      final qariah = _qariahList.firstWhere(
        (q) => q.id == id,
        orElse: () => throw StateError('Qariah not found'),
      );
      
      // If family head, update family members
      if (qariah.isFamilyHead && qariah.familyMemberIds.isNotEmpty) {
        for (final memberId in qariah.familyMemberIds) {
          final memberIndex = _qariahList.indexWhere((q) => q.id == memberId);
          if (memberIndex != -1) {
            final member = _qariahList[memberIndex];
            _qariahList[memberIndex] = Qariah(
              id: member.id,
              name: member.name,
              phoneNumber: member.phoneNumber,
              icNumber: member.icNumber,
              address: member.address,
              gender: member.gender,
              birthDate: member.birthDate,
              postcode: member.postcode,
              state: member.state,
              masjidId: member.masjidId,
              familyHeadId: null, // Remove family head reference
              familyMemberIds: member.familyMemberIds,
              verificationStatus: member.verificationStatus,
              verifiedAt: member.verifiedAt,
              verifiedBy: member.verifiedBy,
              isKhairatMember: member.isKhairatMember,
              khairatJoinDate: member.khairatJoinDate,
              khairatAmount: member.khairatAmount,
              qariahCode: member.qariahCode,
              registrationDate: member.registrationDate,
              metadata: member.metadata,
            );
          }
        }
      }
      
      _qariahList.removeWhere((q) => q.id == id);
      _hasUnsavedChanges = true;
      
      // Notify immediately
      _notifyListeners();
      _notifyChange(QariahChangeEvent(
        type: ChangeType.deleted,
        qariah: qariah,
        timestamp: DateTime.now(),
      ));
      
      final success = await _saveQariahData();
      
      // Auto-sync to Google Drive if enabled
      if (success && _storage.isGoogleDriveEnabled) {
        Future.delayed(const Duration(seconds: 1), () async {
          try {
            await _storage.driveService.uploadFile(
              fileName: 'data_qariah.csv',
              content: Uint8List.fromList(utf8.encode(await _generateCsvContent())),
              mimeType: 'text/csv',
            );
            print('Deleted qariah data synced to Google Drive');
          } catch (e) {
            print('Google Drive sync error: $e');
          }
        });
      }
      
      return success;
    } catch (e) {
      print('Delete qariah error: $e');
      return false;
    }
  }
  
  /// Verify qariah registration
  Future<bool> verifyQariah(String id, {
    required bool approved,
    required String verifiedBy,
  }) async {
    try {
      final index = _qariahList.indexWhere((q) => q.id == id);
      if (index == -1) return false;
      
      final qariah = _qariahList[index];
      
      _qariahList[index] = Qariah(
        id: qariah.id,
        name: qariah.name,
        phoneNumber: qariah.phoneNumber,
        icNumber: qariah.icNumber,
        address: qariah.address,
        gender: qariah.gender,
        birthDate: qariah.birthDate,
        postcode: qariah.postcode,
        state: qariah.state,
        masjidId: qariah.masjidId,
        familyHeadId: qariah.familyHeadId,
        familyMemberIds: qariah.familyMemberIds,
        verificationStatus: approved 
            ? VerificationStatus.verified 
            : VerificationStatus.rejected,
        verifiedAt: DateTime.now(),
        verifiedBy: verifiedBy,
        isKhairatMember: qariah.isKhairatMember,
        khairatJoinDate: qariah.khairatJoinDate,
        khairatAmount: qariah.khairatAmount,
        qariahCode: qariah.qariahCode,
        registrationDate: qariah.registrationDate,
        metadata: qariah.metadata,
      );
      
      _hasUnsavedChanges = true;
      _notifyListeners();
      
      // Also verify family members if approved
      if (approved && qariah.isFamilyHead && qariah.familyMemberIds.isNotEmpty) {
        for (final memberId in qariah.familyMemberIds) {
          await verifyQariah(memberId, approved: true, verifiedBy: verifiedBy);
        }
      }
      
      final success = await _saveQariahData();
      
      // Auto-sync to Google Drive if enabled
      if (success && _storage.isGoogleDriveEnabled) {
        Future.delayed(const Duration(seconds: 1), () async {
          try {
            await _storage.driveService.uploadFile(
              fileName: 'data_qariah.csv',
              content: Uint8List.fromList(utf8.encode(await _generateCsvContent())),
              mimeType: 'text/csv',
            );
            print('Verified qariah data synced to Google Drive');
          } catch (e) {
            print('Google Drive sync error: $e');
          }
        });
      }
      
      return success;
    } catch (e) {
      print('Verify qariah error: $e');
      return false;
    }
  }

  /// Generate CSV content from current qariah list
  Future<String> _generateCsvContent() async {
    final buffer = StringBuffer();
    buffer.writeln(Qariah.getCsvHeader());
    
    for (final qariah in _qariahList) {
      buffer.writeln(qariah.toCsvRow());
    }
    
    return buffer.toString();
  }

  /// Strategic data persistence
  Future<bool> _saveQariahData() async {
    try {
      final csvContent = await _generateCsvContent();
      
      final success = await _storage.writeTextFile(
        _storage.qariahPath,
        csvContent.trim(),
      );
      
      if (success) {
        _hasUnsavedChanges = false;
      }
      
      return success;
    } catch (e) {
      print('Save qariah data error: $e');
      return false;
    }
  }

  /// Search qariah with enhanced multi-field matching
  List<Qariah> searchQariah(String query, {String? masjidId}) {
    if (query.isEmpty) {
      if (masjidId != null) {
        return _qariahList.where((q) => q.masjidId == masjidId).toList();
      }
      return _qariahList;
    }
    
    final lowerQuery = query.toLowerCase();
    
    var results = _qariahList.where((qariah) {
      return qariah.name.toLowerCase().contains(lowerQuery) ||
             qariah.phoneNumber.contains(query) ||
             (qariah.icNumber?.contains(query) ?? false) ||
             (qariah.address?.toLowerCase().contains(lowerQuery) ?? false) ||
             (qariah.state?.toLowerCase().contains(lowerQuery) ?? false);
    }).toList();
    
    if (masjidId != null) {
      results = results.where((q) => q.masjidId == masjidId).toList();
    }
    
    return results;
  }

  /// Get qariah statistics with enhanced metrics
  Map<String, dynamic> getStatistics({String? masjidId}) {
    var filteredList = _qariahList;
    
    if (masjidId != null) {
      filteredList = _qariahList.where((q) => q.masjidId == masjidId).toList();
    }
    
    final now = DateTime.now();
    final thisMonth = filteredList.where((q) {
      return q.registrationDate.year == now.year &&
             q.registrationDate.month == now.month;
    }).length;
    
    final thisYear = filteredList.where((q) {
      return q.registrationDate.year == now.year;
    }).length;
    
    final withAddress = filteredList.where((q) => 
      q.address != null && q.address!.isNotEmpty
    ).length;
    
    final wargaEmas = filteredList.where((q) => q.isWargaEmas).length;
    
    final pending = filteredList.where((q) => 
      q.verificationStatus == VerificationStatus.pending
    ).length;
    
    final verified = filteredList.where((q) => 
      q.verificationStatus == VerificationStatus.verified
    ).length;
    
    final khairatMembers = filteredList.where((q) => q.isKhairatMember).length;
    
    final byState = <String, int>{};
    for (final qariah in filteredList) {
      if (qariah.state != null) {
        byState[qariah.state!] = (byState[qariah.state!] ?? 0) + 1;
      }
    }

    return {
      'total': filteredList.length,
      'withAddress': withAddress,
      'registeredThisMonth': thisMonth,
      'registeredThisYear': thisYear,
      'wargaEmas': wargaEmas,
      'pending': pending,
      'verified': verified,
      'khairatMembers': khairatMembers,
      'byState': byState,
    };
  }

  /// Export qariah data to external CSV
  Future<String?> exportQariahData(String destinationPath, {String? masjidId}) async {
    try {
      final buffer = StringBuffer();
      buffer.writeln(Qariah.getCsvHeader());
      
      var dataToExport = _qariahList;
      if (masjidId != null) {
        dataToExport = _qariahList.where((q) => q.masjidId == masjidId).toList();
      }
      
      for (final qariah in dataToExport) {
        buffer.writeln(qariah.toCsvRow());
      }
      
      final exportFile = File(destinationPath);
      await exportFile.writeAsString(buffer.toString());
      
      return destinationPath;
    } catch (e) {
      print('Export qariah data error: $e');
      return null;
    }
  }

  /// Import qariah data from external CSV
  Future<bool> importQariahData(String sourcePath, {String? masjidId}) async {
    try {
      final sourceFile = File(sourcePath);
      
      if (!await sourceFile.exists()) {
        print('Source file not found');
        return false;
      }
      
      final csvContent = await sourceFile.readAsString();
      final importedList = _parseQariahCsv(csvContent);
      
      if (importedList.isEmpty) {
        print('No valid data to import');
        return false;
      }
      
      // Set masjid ID if provided
      if (masjidId != null) {
        for (var i = 0; i < importedList.length; i++) {
          final q = importedList[i];
          importedList[i] = Qariah(
            id: q.id,
            name: q.name,
            phoneNumber: q.phoneNumber,
            icNumber: q.icNumber,
            address: q.address,
            gender: q.gender,
            birthDate: q.birthDate,
            postcode: q.postcode,
            state: q.state,
            masjidId: masjidId,
            familyHeadId: q.familyHeadId,
            familyMemberIds: q.familyMemberIds,
            verificationStatus: q.verificationStatus,
            verifiedAt: q.verifiedAt,
            verifiedBy: q.verifiedBy,
            isKhairatMember: q.isKhairatMember,
            khairatJoinDate: q.khairatJoinDate,
            khairatAmount: q.khairatAmount,
            qariahCode: q.qariahCode,
            registrationDate: q.registrationDate,
            metadata: q.metadata,
          );
        }
      }
      
      // Merge strategy: add only new entries (by phone number and IC)
      final existingPhones = _qariahList.map((q) => '${q.masjidId}:${q.phoneNumber}').toSet();
      final existingICs = _qariahList
          .where((q) => q.icNumber != null)
          .map((q) => '${q.masjidId}:${q.icNumber}')
          .toSet();
      
      final newEntries = importedList.where((q) => 
        !existingPhones.contains('${q.masjidId}:${q.phoneNumber}') &&
        (q.icNumber == null || !existingICs.contains('${q.masjidId}:${q.icNumber}'))
      ).toList();
      
      if (newEntries.isEmpty) {
        print('No new entries to import');
        return true;
      }
      
      _qariahList.addAll(newEntries);
      _hasUnsavedChanges = true;
      _notifyListeners();
      
      return await _saveQariahData();
    } catch (e) {
      print('Import qariah data error: $e');
      return false;
    }
  }

  /// Backup qariah data with timestamp
  Future<String?> backupQariahData() async {
    try {
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final backupPath = '${_storage.basePath}/backup_qariah_$timestamp.csv';
      
      return await exportQariahData(backupPath);
    } catch (e) {
      print('Backup qariah data error: $e');
      return null;
    }
  }

  /// Notify all listeners of data changes
  void _notifyListeners() {
    _qariahStreamController.add(List.unmodifiable(_qariahList));
    _allQariahStreamController.add(List.unmodifiable(_qariahList));
    _lectureStreamController.add(List.unmodifiable(_qariahList));
  }

  /// Notify specific change event
  void _notifyChange(QariahChangeEvent event) {
    _changeStreamController.add(event);
  }

  /// Force refresh data
  Future<void> refreshData() async {
    await loadQariahData();
  }

  /// Dispose resources
  void dispose() {
    _autoSaveTimer?.cancel();
    _qariahStreamController.close();
    _changeStreamController.close();
    _allQariahStreamController.close();
    _lectureStreamController.close();
  }

  // Malaysian Validation Utilities
  
  /// Validate Malaysian IC number
  bool isValidMalaysianIC(String ic) {
    final cleaned = ic.replaceAll(RegExp(r'[^\d]'), '');
    
    if (cleaned.length != 12) return false;
    
    // Validate birth date
    final year = int.tryParse(cleaned.substring(0, 2));
    final month = int.tryParse(cleaned.substring(2, 4));
    final day = int.tryParse(cleaned.substring(4, 6));
    
    if (year == null || month == null || day == null) return false;
    if (month < 1 || month > 12) return false;
    if (day < 1 || day > 31) return false;
    
    // Validate state code
    final stateCode = cleaned.substring(6, 8);
    final validStateCodes = [
      '01', '02', '03', '04', '05', '06', '07', '08', '09', '10',
      '11', '12', '13', '14', '15', '16', '21', '22', '23', '24',
      '25', '26', '27', '28', '29', '30', '31', '32', '33', '34',
      '35', '36', '37', '38', '39', '40', '41', '42', '43', '44',
      '45', '46', '47', '48', '49', '50', '51', '52', '53', '54',
      '55', '56', '57', '58', '59'
    ];
    
    return validStateCodes.contains(stateCode);
  }

  /// Validate Malaysian phone number
  bool isValidMalaysianPhone(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    
    // Check for Malaysian mobile prefixes
    final mobileRegex = RegExp(r'^(60)?(1)[0-9]{8,9}$');
    // Check for Malaysian landline
    final landlineRegex = RegExp(r'^(60)?(3|4|5|6|7|8|9)[0-9]{7,8}$');
    
    return mobileRegex.hasMatch(cleaned) || landlineRegex.hasMatch(cleaned);
  }

  /// Format Malaysian IC for display
  String formatMalaysianIC(String ic) {
    final cleaned = ic.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length != 12) return ic;
    
    return '${cleaned.substring(0, 6)}-${cleaned.substring(6, 8)}-${cleaned.substring(8)}';
  }

  /// Format Malaysian phone number
  String formatMalaysianPhone(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    
    // Remove country code if present
    if (cleaned.startsWith('60')) {
      cleaned = cleaned.substring(2);
    }
    
    // Add 0 prefix if not present
    if (!cleaned.startsWith('0')) {
      cleaned = '0$cleaned';
    }
    
    // Format based on type
    if (cleaned.startsWith('01')) {
      // Mobile number
      if (cleaned.length == 10) {
        return '${cleaned.substring(0, 3)}-${cleaned.substring(3, 6)} ${cleaned.substring(6)}';
      } else if (cleaned.length == 11) {
        return '${cleaned.substring(0, 4)}-${cleaned.substring(4, 7)} ${cleaned.substring(7)}';
      }
    }
    
    return cleaned;
  }

  /// Get WhatsApp number format
  String getWhatsAppNumber(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'[^\d]'), '');
    
    // Remove leading 0 and add country code
    if (cleaned.startsWith('0')) {
      cleaned = cleaned.substring(1);
    }
    
    // Add country code if not present
    if (!cleaned.startsWith('60')) {
      cleaned = '60$cleaned';
    }
    
    return cleaned;
  }

  /// Get state from IC code
  String? getStateFromIC(String ic) {
    final cleaned = ic.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length < 8) return null;
    
    final stateCode = cleaned.substring(6, 8);
    
    final stateMap = {
      '01': 'Johor', '21': 'Johor', '22': 'Johor', '23': 'Johor', '24': 'Johor',
      '02': 'Kedah', '25': 'Kedah', '26': 'Kedah', '27': 'Kedah',
      '03': 'Kelantan', '28': 'Kelantan', '29': 'Kelantan',
      '04': 'Melaka', '30': 'Melaka',
      '05': 'Negeri Sembilan', '31': 'Negeri Sembilan', '59': 'Negeri Sembilan',
      '06': 'Pahang', '32': 'Pahang', '33': 'Pahang',
      '07': 'Pulau Pinang', '34': 'Pulau Pinang', '35': 'Pulau Pinang',
      '08': 'Perak', '36': 'Perak', '37': 'Perak', '38': 'Perak', '39': 'Perak',
      '09': 'Perlis', '40': 'Perlis',
      '10': 'Selangor', '41': 'Selangor', '42': 'Selangor', '43': 'Selangor', '44': 'Selangor',
      '11': 'Terengganu', '45': 'Terengganu', '46': 'Terengganu',
      '12': 'Sabah', '47': 'Sabah', '48': 'Sabah', '49': 'Sabah',
      '13': 'Sarawak', '50': 'Sarawak', '51': 'Sarawak', '52': 'Sarawak', '53': 'Sarawak',
      '14': 'Wilayah Persekutuan Kuala Lumpur', '54': 'Wilayah Persekutuan Kuala Lumpur',
      '55': 'Wilayah Persekutuan Kuala Lumpur', '56': 'Wilayah Persekutuan Kuala Lumpur',
      '57': 'Wilayah Persekutuan Kuala Lumpur',
      '15': 'Wilayah Persekutuan Labuan', '58': 'Wilayah Persekutuan Labuan',
      '16': 'Wilayah Persekutuan Putrajaya',
    };
    
    return stateMap[stateCode];
  }

  /// Get birth date from IC
  DateTime? getBirthDateFromIC(String ic) {
    final cleaned = ic.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length < 6) return null;
    
    final yearStr = cleaned.substring(0, 2);
    final monthStr = cleaned.substring(2, 4);
    final dayStr = cleaned.substring(4, 6);
    
    final year = int.tryParse(yearStr);
    final month = int.tryParse(monthStr);
    final day = int.tryParse(dayStr);
    
    if (year == null || month == null || day == null) return null;
    
    // Determine century
    final currentYear = DateTime.now().year;
    final currentYearLastTwo = currentYear % 100;
    
    final fullYear = year <= currentYearLastTwo 
        ? 2000 + year 
        : 1900 + year;
    
    try {
      return DateTime(fullYear, month, day);
    } catch (e) {
      return null;
    }
  }

  /// Get gender from IC
  String? getGenderFromIC(String ic) {
    final cleaned = ic.replaceAll(RegExp(r'[^\d]'), '');
    if (cleaned.length < 12) return null;
    
    final lastDigit = int.tryParse(cleaned[11]);
    if (lastDigit == null) return null;
    
    return lastDigit % 2 == 0 ? 'Perempuan' : 'Lelaki';
  }

  /// Enrich qariah data from IC
  Qariah _enrichQariahFromIC(Qariah qariah) {
    if (qariah.icNumber == null) return qariah;
    
    return Qariah(
      id: qariah.id,
      name: qariah.name,
      phoneNumber: qariah.phoneNumber,
      icNumber: qariah.icNumber,
      address: qariah.address,
      state: qariah.state ?? getStateFromIC(qariah.icNumber!),
      gender: qariah.gender ?? getGenderFromIC(qariah.icNumber!),
      birthDate: qariah.birthDate ?? getBirthDateFromIC(qariah.icNumber!),
      postcode: qariah.postcode,
      masjidId: qariah.masjidId,
      familyHeadId: qariah.familyHeadId,
      familyMemberIds: qariah.familyMemberIds,
      verificationStatus: qariah.verificationStatus,
      verifiedAt: qariah.verifiedAt,
      verifiedBy: qariah.verifiedBy,
      isKhairatMember: qariah.isKhairatMember,
      khairatJoinDate: qariah.khairatJoinDate,
      khairatAmount: qariah.khairatAmount,
      qariahCode: qariah.qariahCode,
      registrationDate: qariah.registrationDate,
      metadata: qariah.metadata,
    );
  }
}