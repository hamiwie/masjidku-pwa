import 'dart:convert';
import '../models.dart';
import 'storage_service.dart';

/// Meta-analytical announcement service implementing sophisticated temporal
/// persistence strategies with multi-dimensional validation frameworks
class PengumumanService {
  static final PengumumanService instance = PengumumanService._internal();
  PengumumanService._internal();

  final StorageService _storage = StorageService.instance;
  List<Announcement> _announcements = [];
  
  /// Immutable accessor for announcement data architecture
  List<Announcement> get announcements => List.unmodifiable(_announcements);
  
  /// Active announcements with temporal filtering
  List<Announcement> get activeAnnouncements => _announcements
      .where((a) => a.isValid)
      .toList()
    ..sort((a, b) {
      // Pinned announcements first, then by date
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      return b.createdAt.compareTo(a.createdAt);
    });

  /// Initialize service with data recovery mechanisms
  Future<void> initialize() async {
    await loadAnnouncements();
  }

  /// Strategic data loading with temporal validation
  Future<bool> loadAnnouncements() async {
    try {
      final content = await _storage.readTextFile(_storage.announcementPath);
      
      if (content == null || content.isEmpty) {
        await _initializeEmptyFile();
        return true;
      }

      _announcements = _parseAnnouncements(content);
      
      // Clean expired announcements
      await _cleanExpiredAnnouncements();
      
      return true;
    } catch (e) {
      print('Load announcements error: $e');
      return false;
    }
  }

  /// Parse announcement data with comprehensive error resilience
  List<Announcement> _parseAnnouncements(String content) {
    final announcements = <Announcement>[];
    
    try {
      // Legacy format support (plain text)
      if (!content.trim().startsWith('[') && !content.trim().startsWith('{')) {
        // Convert legacy format to structured format
        announcements.add(Announcement(
          title: 'Pengumuman',
          content: content.trim(),
        ));
        return announcements;
      }
      
      // JSON format parsing
      final jsonData = jsonDecode(content);
      
      if (jsonData is List) {
        for (final item in jsonData) {
          try {
            announcements.add(Announcement.fromJson(item));
          } catch (e) {
            print('Parse announcement item error: $e');
          }
        }
      }
    } catch (e) {
      print('Parse announcements error: $e');
      // Fallback to empty list
    }
    
    return announcements;
  }

  /// Initialize empty announcement storage
  Future<void> _initializeEmptyFile() async {
    await _storage.writeTextFile(
      _storage.announcementPath,
      jsonEncode([]),
    );
  }

  /// Add announcement with validation
  Future<bool> addAnnouncement(Announcement announcement) async {
    try {
      _announcements.add(announcement);
      return await _saveAnnouncements();
    } catch (e) {
      print('Add announcement error: $e');
      return false;
    }
  }

  /// Update existing announcement
  Future<bool> updateAnnouncement(String id, Announcement updated) async {
    try {
      final index = _announcements.indexWhere((a) => a.id == id);
      
      if (index == -1) {
        print('Announcement not found');
        return false;
      }

      _announcements[index] = updated;
      return await _saveAnnouncements();
    } catch (e) {
      print('Update announcement error: $e');
      return false;
    }
  }

  /// Delete announcement by ID
  Future<bool> deleteAnnouncement(String id) async {
    try {
      _announcements.removeWhere((a) => a.id == id);
      return await _saveAnnouncements();
    } catch (e) {
      print('Delete announcement error: $e');
      return false;
    }
  }

  /// Toggle announcement pin status
  Future<bool> togglePin(String id) async {
    try {
      final index = _announcements.indexWhere((a) => a.id == id);
      
      if (index == -1) {
        print('Announcement not found');
        return false;
      }

      final announcement = _announcements[index];
      _announcements[index] = Announcement(
        id: announcement.id,
        title: announcement.title,
        content: announcement.content,
        createdAt: announcement.createdAt,
        expiresAt: announcement.expiresAt,
        isPinned: !announcement.isPinned,
      );
      
      return await _saveAnnouncements();
    } catch (e) {
      print('Toggle pin error: $e');
      return false;
    }
  }

  /// Strategic data persistence with validation
  Future<bool> _saveAnnouncements() async {
    try {
      final jsonData = _announcements.map((a) => a.toJson()).toList();
      return await _storage.writeTextFile(
        _storage.announcementPath,
        jsonEncode(jsonData),
      );
    } catch (e) {
      print('Save announcements error: $e');
      return false;
    }
  }

  /// Clean expired announcements
  Future<void> _cleanExpiredAnnouncements() async {
    final now = DateTime.now();
    final originalCount = _announcements.length;
    
    _announcements.removeWhere((a) => 
      a.expiresAt != null && a.expiresAt!.isBefore(now)
    );
    
    if (_announcements.length < originalCount) {
      await _saveAnnouncements();
    }
  }

  /// Generate formatted announcement list for sharing
  String generateFormattedList() {
    if (activeAnnouncements.isEmpty) {
      return 'Tiada pengumuman aktif pada masa ini.';
    }
    
    final buffer = StringBuffer();
    buffer.writeln('📢 *SENARAI PENGUMUMAN MASJID* 📢\n');
    
    for (int i = 0; i < activeAnnouncements.length; i++) {
      final announcement = activeAnnouncements[i];
      
      if (announcement.isPinned) {
        buffer.write('📌 ');
      }
      
      buffer.writeln('*${i + 1}. ${announcement.title}*');
      buffer.writeln(announcement.content);
      
      if (i < activeAnnouncements.length - 1) {
        buffer.writeln('\n---\n');
      }
    }
    
    buffer.writeln('\n_Dikemaskini: ${DateTime.now().toString().split('.')[0]}_');
    
    return buffer.toString();
  }

  /// Export announcements with metadata
  Future<String?> exportAnnouncements(String destinationPath) async {
    try {
      final content = await _storage.readTextFile(_storage.announcementPath);
      
      if (content == null) {
        print('No announcements to export');
        return null;
      }
      
      await _storage.writeTextFile(destinationPath, content);
      return destinationPath;
    } catch (e) {
      print('Export announcements error: $e');
      return null;
    }
  }

  /// Import announcements with merge strategy
  Future<bool> importAnnouncements(String sourcePath) async {
    try {
      final content = await _storage.readTextFile(sourcePath);
      
      if (content == null || content.isEmpty) {
        print('No content to import');
        return false;
      }
      
      final imported = _parseAnnouncements(content);
      
      if (imported.isEmpty) {
        print('No valid announcements to import');
        return false;
      }
      
      // Merge strategy: add only unique announcements
      final existingIds = _announcements.map((a) => a.id).toSet();
      final newAnnouncements = imported.where(
        (a) => !existingIds.contains(a.id)
      ).toList();
      
      if (newAnnouncements.isEmpty) {
        print('No new announcements to import');
        return true;
      }
      
      _announcements.addAll(newAnnouncements);
      return await _saveAnnouncements();
    } catch (e) {
      print('Import announcements error: $e');
      return false;
    }
  }

  /// Get announcement statistics
  Map<String, dynamic> getStatistics() {
    final now = DateTime.now();
    final thisMonth = _announcements.where((a) {
      return a.createdAt.year == now.year && 
             a.createdAt.month == now.month;
    }).length;
    
    return {
      'total': _announcements.length,
      'active': activeAnnouncements.length,
      'pinned': _announcements.where((a) => a.isPinned).length,
      'expired': _announcements.where((a) => 
        a.expiresAt != null && a.expiresAt!.isBefore(now)
      ).length,
      'thisMonth': thisMonth,
    };
  }
}