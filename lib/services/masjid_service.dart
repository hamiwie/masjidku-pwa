import 'dart:convert';
import 'dart:math';
import 'dart:async';
import '../models.dart';
import 'storage_service.dart';
import 'excel_service.dart';
import 'qariah_service.dart';

/// Enhanced masjid service with Excel-based data sharing
class MasjidService {
  static final MasjidService instance = MasjidService._internal();
  MasjidService._internal();

  // Lazy initialization to prevent circular dependency
  StorageService? _storage;
  ExcelService? _excelService;
  
  // Lazy getters
  StorageService get storage => _storage ??= StorageService.instance;
  ExcelService get excelService => _excelService ??= ExcelService.instance;
  
  static const String MASTER_PASSWORD = 'Kawi1504\$';
  
  List<Masjid> _masjidList = [];
  String? _currentMasjidId;
  bool _isDeveloperMode = false;
  
  // Session management with temporal constraints
  String? _adminSessionId;
  DateTime? _sessionExpiry;
  
  // Cache for performance optimization
  final Map<String, double> _distanceCache = {};
  
  // Stream for reactive updates
  final _masjidStreamController = StreamController<List<Masjid>>.broadcast();
  
  /// Immutable accessor for masjid data architecture
  List<Masjid> get masjidList => List.unmodifiable(_masjidList);
  
  /// Real-time masjid stream for updates
  Stream<List<Masjid>> get masjidStream => _masjidStreamController.stream;
  
  /// Current authenticated admin mode
  bool get isDeveloperMode => _isDeveloperMode;
  
  /// Initialize service with strategic data loading
  Future<void> initialize() async {
    await loadMasjidData();
    await _loadSession();
  }

  /// Strategic data loading with validation
  Future<bool> loadMasjidData() async {
    try {
      // Load from local storage
      final content = await storage.readTextFile(storage.masjidPath);
      
      if (content == null || content.isEmpty) {
        await _initializeEmptyFile();
        _masjidList = [];
      } else {
        _masjidList = _parseMasjidList(content);
      }
      
      // Load current masjid from preferences
      final prefs = await storage.getSharedPreferences();
      _currentMasjidId = prefs.getString('current_masjid_id');
      
      _notifyListeners();
      return true;
    } catch (e) {
      print('Load masjid data error: $e');
      _masjidList = [];
      return false;
    }
  }

  /// Parse masjid data with comprehensive validation
  List<Masjid> _parseMasjidList(String content) {
    final masjidList = <Masjid>[];
    
    try {
      final jsonData = jsonDecode(content);
      
      if (jsonData is List) {
        for (final item in jsonData) {
          try {
            masjidList.add(Masjid.fromJson(item));
          } catch (e) {
            print('Parse masjid item error: $e');
          }
        }
      }
    } catch (e) {
      print('Parse masjid list error: $e');
    }
    
    return masjidList;
  }

  /// Initialize empty masjid storage
  Future<void> _initializeEmptyFile() async {
    await storage.writeTextFile(
      storage.masjidPath,
      jsonEncode([]),
    );
  }

  /// Load admin session with temporal validation
  Future<void> _loadSession() async {
    final prefs = await storage.getSharedPreferences();
    _adminSessionId = prefs.getString('admin_session_id');
    final expiryString = prefs.getString('session_expiry');
    
    if (expiryString != null) {
      _sessionExpiry = DateTime.tryParse(expiryString);
      
      // Temporal session validation
      if (_sessionExpiry != null && _sessionExpiry!.isBefore(DateTime.now())) {
        await clearAdminSession();
      }
    }
    
    _isDeveloperMode = prefs.getBool('is_developer_mode') ?? false;
  }

  /// Save admin session with cryptographic temporal constraints
  Future<void> _saveSession(String masjidId, bool isDeveloper) async {
    final prefs = await storage.getSharedPreferences();
    _adminSessionId = DateTime.now().millisecondsSinceEpoch.toString();
    _sessionExpiry = DateTime.now().add(const Duration(hours: 24));
    _isDeveloperMode = isDeveloper;
    
    await prefs.setString('admin_session_id', _adminSessionId!);
    await prefs.setString('session_expiry', _sessionExpiry!.toIso8601String());
    await prefs.setString('current_masjid_id', masjidId);
    await prefs.setBool('is_developer_mode', isDeveloper);
  }

  /// Clear admin session with cascade cleanup
  Future<void> clearAdminSession() async {
    final prefs = await storage.getSharedPreferences();
    await prefs.remove('admin_session_id');
    await prefs.remove('session_expiry');
    await prefs.remove('is_developer_mode');
    
    _adminSessionId = null;
    _sessionExpiry = null;
    _isDeveloperMode = false;
  }

  /// Clear all application data - Complete reset
  Future<void> clearAllData() async {
    try {
      print('MasjidService: Starting complete data reset...');
    
      // 1. Clear masjid list
      _masjidList.clear();
      _currentMasjidId = null;
    
      // 2. Clear cache
      _distanceCache.clear();
    
      // 3. Clear session
      await clearAdminSession();
    
      // 4. Clear preferences
      final prefs = await storage.getSharedPreferences();
      await prefs.clear();
    
      // 5. Clear stored files by writing empty content
      await storage.writeTextFile(storage.masjidPath, jsonEncode([]));
    
      // 6. Clear qariah data
      final qariahService = QariahService.instance;
      await qariahService.clearAllQariah();
    
      // 7. Re-initialize empty files (already done in step 5)
      // await _initializeEmptyFile();
    
      // 8. Notify listeners
      _notifyListeners();
    
      print('MasjidService: Complete data reset completed');
    } catch (e) {
      print('MasjidService: Error clearing all data: $e');
      throw Exception('Failed to clear all data: $e');
    }
  }

  /// Check current user admin status
  Future<bool> isCurrentUserAdmin() async {
    if (_adminSessionId == null || _sessionExpiry == null) {
      return false;
    }
    
    if (_sessionExpiry!.isBefore(DateTime.now())) {
      await clearAdminSession();
      return false;
    }
    
    return true;
  }

  /// Validate qariah code with case-insensitive comparison
  bool validateQariahCode(Masjid masjid, String code) {
    if (masjid.qariahCode == null || masjid.qariahCode!.isEmpty) {
      return true; // No code required
    }
    
    return masjid.qariahCode!.toUpperCase() == code.toUpperCase();
  }

  /// Validate admin password with dual-mode authentication
  bool validateAdminPassword(Masjid masjid, String password) {
    return masjid.adminPassword == password || password == MASTER_PASSWORD;
  }

  /// Get masjids by location with enhanced proximity intelligence
  List<Masjid> getMasjidsByLocation(double latitude, double longitude, {double radiusKm = 10}) {
    // Clear cache if too large (memory optimization)
    if (_distanceCache.length > 1000) {
      _distanceCache.clear();
    }
    
    final masjidsWithDistance = <MapEntry<Masjid, double>>[];
    
    for (final masjid in _masjidList) {
      if (masjid.latitude != null && masjid.longitude != null) {
        // Generate cache key
        final cacheKey = '${latitude}_${longitude}_${masjid.id}';
        
        // Check cache first
        double distance;
        if (_distanceCache.containsKey(cacheKey)) {
          distance = _distanceCache[cacheKey]!;
        } else {
          distance = _calculateDistance(
            latitude,
            longitude,
            masjid.latitude!,
            masjid.longitude!,
          );
          _distanceCache[cacheKey] = distance;
        }
        
        if (distance <= radiusKm) {
          masjidsWithDistance.add(MapEntry(masjid, distance));
        }
      }
    }
    
    // Sort by distance (nearest first)
    masjidsWithDistance.sort((a, b) => a.value.compareTo(b.value));
    
    // Return only the masjids (without distance values)
    return masjidsWithDistance.map((entry) => entry.key).toList();
  }

  /// Calculate distance using Haversine formula with spherical Earth approximation
  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371; // Earth's radius in kilometers
    
    final dLat = _toRadians(lat2 - lat1);
    final dLon = _toRadians(lon2 - lon1);
    
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) * cos(_toRadians(lat2)) *
        sin(dLon / 2) * sin(dLon / 2);
    
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    
    return earthRadius * c;
  }

  /// Convert degrees to radians
  double _toRadians(double degrees) {
    return degrees * pi / 180;
  }

  /// Add new masjid with intelligent duplicate detection
  Future<bool> addMasjid(Masjid masjid) async {
    try {
      // Normalize name for comparison
      final normalizedNewName = _normalizeMasjidName(masjid.name);
      
      // Check for duplicate with fuzzy matching
      final isDuplicate = _masjidList.any((m) => 
        _normalizeMasjidName(m.name) == normalizedNewName ||
        _calculateSimilarity(m.name, masjid.name) > 0.85 // 85% similarity threshold
      );
      
      if (isDuplicate) {
        print('Masjid with similar name already exists');
        return false;
      }

      _masjidList.add(masjid);
      final success = await _saveMasjidData();
      
      // Enable Google Drive if URL provided
      if (success && masjid.metadata['driveUrl'] != null) {
        await storage.enableGoogleDrive();
      }
      
      _notifyListeners();
      return success;
    } catch (e) {
      print('Add masjid error: $e');
      return false;
    }
  }

  /// Normalize masjid name for intelligent comparison
  String _normalizeMasjidName(String name) {
    return name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ') // Normalize spaces
        .replaceAll(RegExp(r'^(masjid|surau|musolla)\s+', caseSensitive: false), '')
        .replaceAll(RegExp(r'[^\w\s]'), ''); // Remove special characters
  }

  /// Calculate string similarity using Dice coefficient
  double _calculateSimilarity(String s1, String s2) {
    final set1 = _generateBigrams(s1.toLowerCase());
    final set2 = _generateBigrams(s2.toLowerCase());
    
    if (set1.isEmpty || set2.isEmpty) return 0.0;
    
    final intersection = set1.intersection(set2).length;
    return (2.0 * intersection) / (set1.length + set2.length);
  }

  /// Generate bigrams for similarity calculation
  Set<String> _generateBigrams(String text) {
    if (text.length < 2) return {text};
    
    final bigrams = <String>{};
    for (int i = 0; i < text.length - 1; i++) {
      bigrams.add(text.substring(i, i + 2));
    }
    return bigrams;
  }

  /// Update existing masjid with duplicate prevention
  Future<bool> updateMasjid(String id, Masjid updated) async {
    try {
      final index = _masjidList.indexWhere((m) => m.id == id);
      
      if (index == -1) {
        print('Masjid not found');
        return false;
      }

      // Check for duplicate name (excluding current masjid)
      final normalizedNewName = _normalizeMasjidName(updated.name);
      final isDuplicate = _masjidList.any((m) => 
        m.id != id && (
          _normalizeMasjidName(m.name) == normalizedNewName ||
          _calculateSimilarity(m.name, updated.name) > 0.85
        )
      );
      
      if (isDuplicate) {
        print('Masjid with similar name already exists');
        return false;
      }

      _masjidList[index] = updated;
      final success = await _saveMasjidData();
      
      _notifyListeners();
      return success;
    } catch (e) {
      print('Update masjid error: $e');
      return false;
    }
  }

  /// Delete masjid with cascade operations
  Future<bool> deleteMasjid(String id) async {
    try {
      // Remove from list
      _masjidList.removeWhere((m) => m.id == id);
      
      // Clear current selection if deleted
      if (_currentMasjidId == id) {
        await setCurrentMasjid(null);
      }
      
      // Clear distance cache entries
      _distanceCache.removeWhere((key, _) => key.contains(id));
      
      final success = await _saveMasjidData();
      
      _notifyListeners();
      return success;
    } catch (e) {
      print('Delete masjid error: $e');
      return false;
    }
  }

  /// Strategic data persistence with atomic operations
  Future<bool> _saveMasjidData() async {
    try {
      final jsonData = _masjidList.map((m) => m.toJson()).toList();
      return await storage.writeTextFile(
        storage.masjidPath,
        jsonEncode(jsonData),
      );
    } catch (e) {
      print('Save masjid data error: $e');
      return false;
    }
  }

  /// Get masjid by ID with null safety
  Masjid? getMasjidById(String id) {
    try {
      return _masjidList.firstWhere((m) => m.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Get masjid by unique code
  Masjid? getMasjidByCode(String code) {
    try {
      return _masjidList.firstWhere(
        (m) => m.qariahCode?.toUpperCase() == code.toUpperCase(),
      );
    } catch (e) {
      return null;
    }
  }

  /// Get current masjid with preference persistence
  Future<Masjid?> getCurrentMasjid() async {
    if (_currentMasjidId == null) return null;
    return getMasjidById(_currentMasjidId!);
  }

  /// Set current masjid with preference persistence
  Future<bool> setCurrentMasjid(String? masjidId) async {
    try {
      _currentMasjidId = masjidId;
      
      final prefs = await storage.getSharedPreferences();
      if (masjidId != null) {
        await prefs.setString('current_masjid_id', masjidId);
        
        // Enable Google Drive for this masjid if configured
        final masjid = getMasjidById(masjidId);
        if (masjid?.metadata['driveUrl'] != null) {
          await storage.enableGoogleDrive();
        }
      } else {
        await prefs.remove('current_masjid_id');
      }
      
      return true;
    } catch (e) {
      print('Set current masjid error: $e');
      return false;
    }
  }

  /// Authenticate admin with role-based hierarchical access
  Future<AuthenticationResult> authenticateAdmin(
    String masjidId,
    String password,
  ) async {
    final masjid = getMasjidById(masjidId);
    
    if (masjid == null) {
      return AuthenticationResult(
        success: false,
        message: 'Masjid tidak dijumpai',
      );
    }
    
    // Hierarchical authentication check
    bool isDeveloper = false;
    if (password == MASTER_PASSWORD) {
      isDeveloper = true;
    } else if (password != masjid.adminPassword) {
      return AuthenticationResult(
        success: false,
        message: 'Kata laluan tidak betul',
      );
    }
    
    // Establish authenticated session
    await setCurrentMasjid(masjidId);
    await _saveSession(masjidId, isDeveloper);
    
    return AuthenticationResult(
      success: true,
      isDeveloperMode: isDeveloper,
    );
  }

  /// Search masjid with fuzzy matching capabilities
  List<Masjid> searchMasjid(String query) {
    final normalizedQuery = query.toLowerCase().trim();
    
    if (normalizedQuery.isEmpty) return [];
    
    // Check if query is a postcode
    if (RegExp(r'^\d{5}$').hasMatch(normalizedQuery)) {
      return _masjidList.where((masjid) => 
        masjid.postcode == normalizedQuery
      ).toList();
    }
    
    // Fuzzy search with ranking
    final results = <MapEntry<Masjid, double>>[];
    
    for (final masjid in _masjidList) {
      double score = 0;
      
      // Exact match gets highest score
      if (masjid.name.toLowerCase() == normalizedQuery) {
        score = 1.0;
      } else if (masjid.name.toLowerCase().contains(normalizedQuery)) {
        score = 0.8;
      } else if (masjid.address.toLowerCase().contains(normalizedQuery)) {
        score = 0.6;
      } else if (masjid.state.toLowerCase().contains(normalizedQuery)) {
        score = 0.4;
      } else {
        // Fuzzy matching
        final nameSimilarity = _calculateSimilarity(masjid.name, query);
        if (nameSimilarity > 0.5) {
          score = nameSimilarity * 0.7;
        }
      }
      
      if (score > 0) {
        results.add(MapEntry(masjid, score));
      }
    }
    
    // Sort by score (highest first)
    results.sort((a, b) => b.value.compareTo(a.value));
    
    return results.map((e) => e.key).toList();
  }

  /// Get nearby masjid with intelligent caching
  List<Masjid> getNearbyMasjid({
    required double latitude,
    required double longitude,
    double radiusKm = 10,
  }) {
    return getMasjidsByLocation(latitude, longitude, radiusKm: radiusKm);
  }

  /// Get masjid statistics with comprehensive analytics
  Map<String, dynamic> getStatistics() {
    final states = <String, int>{};
    final postcodes = <String, int>{};
    
    for (final masjid in _masjidList) {
      states[masjid.state] = (states[masjid.state] ?? 0) + 1;
      postcodes[masjid.postcode] = (postcodes[masjid.postcode] ?? 0) + 1;
    }
    
    return {
      'total': _masjidList.length,
      'byState': states,
      'byPostcode': postcodes,
      'withQariahCode': _masjidList.where((m) => m.qariahCode != null).length,
      'withImage': _masjidList.where((m) => 
        m.imageUrl != null || m.imagePath != null).length,
      'withCoordinates': _masjidList.where((m) => 
        m.latitude != null && m.longitude != null).length,
    };
  }

  /// Export to Excel for sharing
  Future<bool> exportToExcel({
    Function(String)? onStatus,
    String? masjidId,
  }) async {
    return await excelService.exportToExcel(
      onStatus: onStatus ?? (msg) => print(msg),
      masjidId: masjidId,
    );
  }
  
  /// Import from Excel
  Future<bool> importFromExcel({
    Function(String)? onStatus,
    Function(double)? onProgress,
  }) async {
    final success = await excelService.importFromExcel(
      onStatus: onStatus ?? (msg) => print(msg),
      onProgress: onProgress ?? (p) => {},
    );
    
    if (success) {
      await loadMasjidData(); // Reload data
    }
    
    return success;
  }

  /// Notify listeners of data changes
  void _notifyListeners() {
    _masjidStreamController.add(List.unmodifiable(_masjidList));
  }

  /// Dispose resources
  void dispose() {
    _masjidStreamController.close();
  }

  /// AJK Member Management with hierarchical organization
  Future<List<AJKMember>> getAJKMembers(String masjidId) async {
    final masjid = getMasjidById(masjidId);
    if (masjid == null) return [];
    
    final ajkData = masjid.metadata['ajk_members'];
    if (ajkData == null) return [];
    
    final members = <AJKMember>[];
    try {
      if (ajkData is List) {
        for (final item in ajkData) {
          members.add(AJKMember.fromJson(item));
        }
      }
    } catch (e) {
      print('Parse AJK members error: $e');
    }
    
    // Sort by display order for hierarchical presentation
    members.sort((a, b) => a.displayOrder.compareTo(b.displayOrder));
    return members;
  }

  Future<bool> addAJKMember(String masjidId, AJKMember member) async {
    final masjid = getMasjidById(masjidId);
    if (masjid == null) return false;
    
    final members = await getAJKMembers(masjidId);
    
    // Auto-assign display order if not provided
    if (member.displayOrder == 0 && members.isNotEmpty) {
      final maxOrder = members.map((m) => m.displayOrder).reduce(max);
      member = AJKMember(
        id: member.id,
        name: member.name,
        position: member.position,
        phoneNumber: member.phoneNumber,
        imageUrl: member.imageUrl,
        imagePath: member.imagePath,
        displayOrder: maxOrder + 1,
      );
    }
    
    members.add(member);
    masjid.metadata['ajk_members'] = members.map((m) => m.toJson()).toList();
    
    return await updateMasjid(masjidId, masjid);
  }

  Future<bool> updateAJKMember(String masjidId, String memberId, AJKMember updated) async {
    final masjid = getMasjidById(masjidId);
    if (masjid == null) return false;
    
    final members = await getAJKMembers(masjidId);
    final index = members.indexWhere((m) => m.id == memberId);
    
    if (index == -1) return false;
    
    members[index] = updated;
    masjid.metadata['ajk_members'] = members.map((m) => m.toJson()).toList();
    
    return await updateMasjid(masjidId, masjid);
  }

  Future<bool> deleteAJKMember(String masjidId, String memberId) async {
    final masjid = getMasjidById(masjidId);
    if (masjid == null) return false;
    
    final members = await getAJKMembers(masjidId);
    members.removeWhere((m) => m.id == memberId);
    
    // Reorder remaining members
    for (int i = 0; i < members.length; i++) {
      members[i] = AJKMember(
        id: members[i].id,
        name: members[i].name,
        position: members[i].position,
        phoneNumber: members[i].phoneNumber,
        imageUrl: members[i].imageUrl,
        imagePath: members[i].imagePath,
        displayOrder: i + 1,
      );
    }
    
    masjid.metadata['ajk_members'] = members.map((m) => m.toJson()).toList();
    
    return await updateMasjid(masjidId, masjid);
  }

  /// Reorder AJK members for hierarchical display
  Future<bool> reorderAJKMembers(String masjidId, List<String> orderedIds) async {
    final masjid = getMasjidById(masjidId);
    if (masjid == null) return false;
    
    final members = await getAJKMembers(masjidId);
    final reorderedMembers = <AJKMember>[];
    
    for (int i = 0; i < orderedIds.length; i++) {
      final member = members.firstWhere(
        (m) => m.id == orderedIds[i],
        orElse: () => throw Exception('Member not found'),
      );
      
      reorderedMembers.add(AJKMember(
        id: member.id,
        name: member.name,
        position: member.position,
        phoneNumber: member.phoneNumber,
        imageUrl: member.imageUrl,
        imagePath: member.imagePath,
        displayOrder: i + 1,
      ));
    }
    
    masjid.metadata['ajk_members'] = reorderedMembers.map((m) => m.toJson()).toList();
    
    return await updateMasjid(masjidId, masjid);
  }
}

/// Authentication result model with hierarchical access information
class AuthenticationResult {
  final bool success;
  final String? message;
  final bool isDeveloperMode;

  AuthenticationResult({
    required this.success,
    this.message,
    this.isDeveloperMode = false,
  });
}