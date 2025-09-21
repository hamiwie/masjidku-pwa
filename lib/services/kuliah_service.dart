import 'dart:convert';
import 'dart:async';
import '../models.dart';
import 'storage_service.dart';

/// Meta-analytical lecture service implementing sophisticated temporal
/// scheduling architectures with multi-dimensional recurrence strategies
class KuliahService {
  static final KuliahService instance = KuliahService._internal();
  KuliahService._internal();

  final StorageService _storage = StorageService.instance;
  List<Lecture> _lectures = [];
  
  // Add stream controller for real-time updates
  final _lectureStreamController = StreamController<List<Lecture>>.broadcast();
  
  /// Immutable accessor for lecture data architecture
  List<Lecture> get lectures => List.unmodifiable(_lectures);
  
  /// Real-time lecture stream
  Stream<List<Lecture>> get lectureStream => _lectureStreamController.stream;
  
  /// Categorized lecture accessors with temporal awareness
  List<Lecture> get subuhLectures => _getLecturesByType(LectureType.subuh);
  List<Lecture> get dhuhaLectures => _getLecturesByType(LectureType.dhuha);
  List<Lecture> get maghribLectures => _getLecturesByType(LectureType.maghrib);
  
  /// Get upcoming lectures with temporal filtering
  List<Lecture> get upcomingLectures {
    final now = DateTime.now();
    final upcoming = <Lecture>[];
    
    for (final lecture in _lectures) {
      if (lecture.dateTime.isAfter(now)) {
        upcoming.add(lecture);
      } else if (lecture.isRecurring) {
        final next = lecture.getNextOccurrence();
        if (next != null && next.isAfter(now)) {
          // Create virtual lecture instance for display
          upcoming.add(Lecture(
            id: '${lecture.id}_next',
            type: lecture.type,
            title: lecture.title,
            speaker: lecture.speaker,
            dateTime: next,
            location: lecture.location,
            description: lecture.description,
            isRecurring: true,
            recurrence: lecture.recurrence,
          ));
        }
      }
    }
    
    upcoming.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return upcoming;
  }

  /// Initialize service with temporal validation
  Future<void> initialize() async {
    await loadLectures();
  }

  /// Strategic data loading with recurrence processing
  Future<bool> loadLectures() async {
    try {
      final content = await _storage.readTextFile(_storage.lecturePath);
      
      if (content == null || content.isEmpty) {
        await _initializeEmptyFile();
        return true;
      }

      _lectures = _parseLectures(content);
      
      // Process recurring lectures
      await _processRecurringLectures();
      
      // Notify listeners
      _notifyListeners();
      
      return true;
    } catch (e) {
      print('Load lectures error: $e');
      return false;
    }
  }

  /// Parse lecture data with comprehensive validation
  List<Lecture> _parseLectures(String content) {
    final lectures = <Lecture>[];
    
    try {
      final jsonData = jsonDecode(content);
      
      if (jsonData is List) {
        for (final item in jsonData) {
          try {
            lectures.add(Lecture.fromJson(item));
          } catch (e) {
            print('Parse lecture item error: $e');
          }
        }
      }
    } catch (e) {
      print('Parse lectures error: $e');
    }
    
    return lectures;
  }

  /// Initialize empty lecture storage
  Future<void> _initializeEmptyFile() async {
    await _storage.writeTextFile(
      _storage.lecturePath,
      jsonEncode([]),
    );
  }

  /// Add lecture with temporal validation
  Future<bool> addLecture(Lecture lecture) async {
    try {
      // Validate time conflicts
      if (_hasTimeConflict(lecture)) {
        print('Time conflict detected');
        return false;
      }

      _lectures.add(lecture);
      _notifyListeners();
      return await _saveLectures();
    } catch (e) {
      print('Add lecture error: $e');
      return false;
    }
  }

  /// Update existing lecture
  Future<bool> updateLecture(String id, Lecture updated) async {
    try {
      final index = _lectures.indexWhere((l) => l.id == id);
      
      if (index == -1) {
        print('Lecture not found');
        return false;
      }

      // Validate time conflicts (excluding self)
      if (_hasTimeConflict(updated, excludeId: id)) {
        print('Time conflict detected');
        return false;
      }

      _lectures[index] = updated;
      _notifyListeners();
      return await _saveLectures();
    } catch (e) {
      print('Update lecture error: $e');
      return false;
    }
  }

  /// Delete lecture by ID
  Future<bool> deleteLecture(String id) async {
    try {
      _lectures.removeWhere((l) => l.id == id);
      _notifyListeners();
      return await _saveLectures();
    } catch (e) {
      print('Delete lecture error: $e');
      return false;
    }
  }

  /// Check for time conflicts with sophisticated overlap detection
  bool _hasTimeConflict(Lecture lecture, {String? excludeId}) {
    final duration = const Duration(hours: 2); // Assume 2-hour lectures
    
    for (final existing in _lectures) {
      if (excludeId != null && existing.id == excludeId) continue;
      
      final lectureEnd = lecture.dateTime.add(duration);
      final existingEnd = existing.dateTime.add(duration);
      
      // Check for overlap
      if (lecture.dateTime.isBefore(existingEnd) && 
          lectureEnd.isAfter(existing.dateTime)) {
        return true;
      }
    }
    
    return false;
  }

  /// Strategic data persistence
  Future<bool> _saveLectures() async {
    try {
      final jsonData = _lectures.map((l) => l.toJson()).toList();
      return await _storage.writeTextFile(
        _storage.lecturePath,
        jsonEncode(jsonData),
      );
    } catch (e) {
      print('Save lectures error: $e');
      return false;
    }
  }

  /// Process recurring lectures for calendar generation
  Future<void> _processRecurringLectures() async {
    // Implementation for generating recurring instances
    // This would be used for calendar views and reminders
  }

  /// Get lectures by type with sorting
  List<Lecture> _getLecturesByType(LectureType type) {
    return _lectures
        .where((l) => l.type == type)
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  /// Generate weekly schedule
  Map<DateTime, List<Lecture>> getWeeklySchedule(DateTime weekStart) {
    final schedule = <DateTime, List<Lecture>>{};
    final weekEnd = weekStart.add(const Duration(days: 7));
    
    for (final lecture in upcomingLectures) {
      if (lecture.dateTime.isAfter(weekStart) && 
          lecture.dateTime.isBefore(weekEnd)) {
        final date = DateTime(
          lecture.dateTime.year,
          lecture.dateTime.month,
          lecture.dateTime.day,
        );
        
        schedule.putIfAbsent(date, () => []).add(lecture);
      }
    }
    
    return schedule;
  }

  /// Generate formatted schedule for sharing
  String generateFormattedSchedule({LectureType? type}) {
    final lecturesToFormat = type != null 
        ? _getLecturesByType(type)
        : upcomingLectures.take(10).toList();
    
    if (lecturesToFormat.isEmpty) {
      return 'Tiada kuliah dijadualkan pada masa ini.';
    }
    
    final buffer = StringBuffer();
    final typeText = type?.displayName ?? 'JADUAL KULIAH';
    buffer.writeln('📚 *$typeText* 📚\n');
    
    for (final lecture in lecturesToFormat) {
      buffer.writeln(_formatLectureForSharing(lecture));
      buffer.writeln('---\n');
    }
    
    buffer.writeln('_Dikemaskini: ${DateTime.now().toString().split('.')[0]}_');
    
    return buffer.toString();
  }

  /// Format individual lecture for sharing
  String _formatLectureForSharing(Lecture lecture) {
    final buffer = StringBuffer();
    
    buffer.writeln('📖 *${lecture.title}*');
    buffer.writeln('👤 Penceramah: ${lecture.speaker}');
    buffer.writeln('📅 ${_formatDate(lecture.dateTime)}');
    buffer.writeln('⏰ ${_formatTime(lecture.dateTime)}');
    
    if (lecture.location != null) {
      buffer.writeln('📍 Lokasi: ${lecture.location}');
    }
    
    if (lecture.description != null) {
      buffer.writeln('\n${lecture.description}');
    }
    
    if (lecture.isRecurring) {
      buffer.writeln('\n🔄 _Kuliah berulang_');
    }
    
    return buffer.toString();
  }

  /// Format date for display
  String _formatDate(DateTime date) {
    final months = [
      'Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun',
      'Julai', 'Ogos', 'September', 'Oktober', 'November', 'Disember'
    ];
    
    final days = [
      'Isnin', 'Selasa', 'Rabu', 'Khamis', 'Jumaat', 'Sabtu', 'Ahad'
    ];
    
    return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  /// Format time for display
  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    
    return '$hour:$minute $period';
  }

  /// Get lecture statistics
  Map<String, dynamic> getStatistics() {
    final now = DateTime.now();
    final thisMonth = _lectures.where((l) {
      return l.dateTime.year == now.year && 
             l.dateTime.month == now.month;
    }).length;
    
    return {
      'total': _lectures.length,
      'upcoming': upcomingLectures.length,
      'subuh': subuhLectures.length,
      'dhuha': dhuhaLectures.length,
      'maghrib': maghribLectures.length,
      'recurring': _lectures.where((l) => l.isRecurring).length,
      'thisMonth': thisMonth,
    };
  }

  /// Export lectures with metadata
  Future<String?> exportLectures(String destinationPath) async {
    try {
      final content = await _storage.readTextFile(_storage.lecturePath);
      
      if (content == null) {
        print('No lectures to export');
        return null;
      }
      
      await _storage.writeTextFile(destinationPath, content);
      return destinationPath;
    } catch (e) {
      print('Export lectures error: $e');
      return null;
    }
  }

  /// Notify listeners of data changes
  void _notifyListeners() {
    _lectureStreamController.add(List.unmodifiable(_lectures));
  }

  /// Dispose resources
  void dispose() {
    _lectureStreamController.close();
  }
}