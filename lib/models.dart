import 'dart:convert';

/// Masjid entity with comprehensive details
class Masjid {
  final String id;
  final String name;
  final String? imageUrl;
  final String? imagePath; // Local image path
  final String address;
  final String postcode;
  final String state;
  final double? latitude;
  final double? longitude;
  final String adminPassword;
  final String? qariahCode;
  final Map<String, dynamic> metadata;

  Masjid({
    String? id,
    required this.name,
    this.imageUrl,
    this.imagePath,
    required this.address,
    required this.postcode,
    required this.state,
    this.latitude,
    this.longitude,
    required this.adminPassword,
    this.qariahCode,
    Map<String, dynamic>? metadata,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        metadata = metadata ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imageUrl': imageUrl,
        'imagePath': imagePath,
        'address': address,
        'postcode': postcode,
        'state': state,
        'latitude': latitude,
        'longitude': longitude,
        'adminPassword': adminPassword,
        'qariahCode': qariahCode,
        'metadata': metadata,
      };

  factory Masjid.fromJson(Map<String, dynamic> json) {
    return Masjid(
      id: json['id'] as String,
      name: json['name'] as String,
      imageUrl: json['imageUrl'] as String?,
      imagePath: json['imagePath'] as String?,
      address: json['address'] as String,
      postcode: json['postcode'] as String,
      state: json['state'] as String,
      latitude: json['latitude'] as double?,
      longitude: json['longitude'] as double?,
      adminPassword: json['adminPassword'] as String,
      qariahCode: json['qariahCode'] as String?,
      metadata: json['metadata'] as Map<String, dynamic>? ?? {},
    );
  }
}

/// Pegawai / Ahli Jawatan Kuasa Masjid entity (renamed from AJKMember)
class AJKMember {
  final String id;
  final String name;
  final String position;
  final String phoneNumber;
  final String? imageUrl;
  final String? imagePath; // Local image path
  final int displayOrder;

  AJKMember({
    String? id,
    required this.name,
    required this.position,
    required this.phoneNumber,
    this.imageUrl,
    this.imagePath,
    required this.displayOrder,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'position': position,
        'phoneNumber': phoneNumber,
        'imageUrl': imageUrl,
        'imagePath': imagePath,
        'displayOrder': displayOrder,
      };

  factory AJKMember.fromJson(Map<String, dynamic> json) {
    return AJKMember(
      id: json['id'] as String,
      name: json['name'] as String,
      position: json['position'] as String,
      phoneNumber: json['phoneNumber'] as String,
      imageUrl: json['imageUrl'] as String?,
      imagePath: json['imagePath'] as String?,
      displayOrder: json['displayOrder'] as int,
    );
  }
}

/// Verification status for qariah
enum VerificationStatus {
  pending,
  verified,
  rejected;

  String get displayName {
    switch (this) {
      case VerificationStatus.pending:
        return 'Menunggu Pengesahan';
      case VerificationStatus.verified:
        return 'Disahkan';
      case VerificationStatus.rejected:
        return 'Ditolak';
    }
  }
}

/// Enhanced Qariah entity with family support
class Qariah {
  final String id;
  final String name;
  final String phoneNumber;
  final String? address;
  final DateTime registrationDate;
  final Map<String, dynamic> metadata;
  
  // Malaysian-specific fields
  final String? icNumber;
  final String? state;
  final String? gender;
  final DateTime? birthDate;
  final String? postcode;
  
  // New fields
  final String? masjidId;
  final String? familyHeadId;
  final List<String> familyMemberIds;
  final VerificationStatus verificationStatus;
  final DateTime? verifiedAt;
  final String? verifiedBy;
  final bool isKhairatMember;
  final DateTime? khairatJoinDate;
  final double? khairatAmount;
  final String? qariahCode;

  Qariah({
    String? id,
    required this.name,
    required this.phoneNumber,
    this.address,
    DateTime? registrationDate,
    Map<String, dynamic>? metadata,
    this.icNumber,
    this.state,
    this.gender,
    this.birthDate,
    this.postcode,
    this.masjidId,
    this.familyHeadId,
    List<String>? familyMemberIds,
    this.verificationStatus = VerificationStatus.pending,
    this.verifiedAt,
    this.verifiedBy,
    this.isKhairatMember = false,
    this.khairatJoinDate,
    this.khairatAmount,
    this.qariahCode,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        registrationDate = registrationDate ?? DateTime.now(),
        metadata = metadata ?? {},
        familyMemberIds = familyMemberIds ?? [];

  /// Multi-dimensional CSV serialization with enhanced fields
  String toCsvRow() {
    return [
      id,
      _escapeCsvField(name),
      phoneNumber,
      _escapeCsvField(icNumber ?? ''),
      _escapeCsvField(address ?? ''),
      _escapeCsvField(state ?? ''),
      _escapeCsvField(postcode ?? ''),
      _escapeCsvField(gender ?? ''),
      birthDate?.toIso8601String() ?? '',
      registrationDate.toIso8601String(),
      masjidId ?? '',
      familyHeadId ?? '',
      familyMemberIds.join(';'),
      verificationStatus.toString().split('.').last,
      verifiedAt?.toIso8601String() ?? '',
      verifiedBy ?? '',
      isKhairatMember.toString(),
      khairatJoinDate?.toIso8601String() ?? '',
      khairatAmount?.toString() ?? '',
      qariahCode ?? '',
      jsonEncode(metadata),
    ].join(',');
  }

  /// Robust CSV deserialization with enhanced field support
  factory Qariah.fromCsvRow(String csvRow) {
    final fields = _parseCsvRow(csvRow);
    
    return Qariah(
      id: fields.isNotEmpty ? fields[0] : '',
      name: fields.length > 1 ? fields[1] : '',
      phoneNumber: fields.length > 2 ? fields[2] : '',
      icNumber: fields.length > 3 && fields[3].isNotEmpty ? fields[3] : null,
      address: fields.length > 4 && fields[4].isNotEmpty ? fields[4] : null,
      state: fields.length > 5 && fields[5].isNotEmpty ? fields[5] : null,
      postcode: fields.length > 6 && fields[6].isNotEmpty ? fields[6] : null,
      gender: fields.length > 7 && fields[7].isNotEmpty ? fields[7] : null,
      birthDate: fields.length > 8 && fields[8].isNotEmpty 
          ? DateTime.tryParse(fields[8]) 
          : null,
      registrationDate: fields.length > 9 
          ? DateTime.tryParse(fields[9]) ?? DateTime.now()
          : DateTime.now(),
      masjidId: fields.length > 10 && fields[10].isNotEmpty ? fields[10] : null,
      familyHeadId: fields.length > 11 && fields[11].isNotEmpty ? fields[11] : null,
      familyMemberIds: fields.length > 12 && fields[12].isNotEmpty 
          ? fields[12].split(';') 
          : [],
      verificationStatus: fields.length > 13 
          ? VerificationStatus.values.firstWhere(
              (e) => e.toString().split('.').last == fields[13],
              orElse: () => VerificationStatus.pending,
            )
          : VerificationStatus.pending,
      verifiedAt: fields.length > 14 && fields[14].isNotEmpty 
          ? DateTime.tryParse(fields[14]) 
          : null,
      verifiedBy: fields.length > 15 && fields[15].isNotEmpty ? fields[15] : null,
      isKhairatMember: fields.length > 16 ? fields[16] == 'true' : false,
      khairatJoinDate: fields.length > 17 && fields[17].isNotEmpty 
          ? DateTime.tryParse(fields[17]) 
          : null,
      khairatAmount: fields.length > 18 && fields[18].isNotEmpty 
          ? double.tryParse(fields[18]) 
          : null,
      qariahCode: fields.length > 19 && fields[19].isNotEmpty ? fields[19] : null,
      metadata: fields.length > 20 
          ? (jsonDecode(fields[20]) as Map<String, dynamic>?) ?? {}
          : {},
    );
  }

  static String _escapeCsvField(String field) {
    if (field.contains(',') || field.contains('"') || field.contains('\n')) {
      return '"${field.replaceAll('"', '""')}"';
    }
    return field;
  }

  static List<String> _parseCsvRow(String row) {
    final List<String> fields = [];
    bool inQuotes = false;
    final buffer = StringBuffer();
    
    for (int i = 0; i < row.length; i++) {
      final char = row[i];
      
      if (char == '"') {
        if (i + 1 < row.length && row[i + 1] == '"') {
          buffer.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (char == ',' && !inQuotes) {
        fields.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    
    if (buffer.isNotEmpty) {
      fields.add(buffer.toString());
    }
    
    return fields;
  }

  /// Generate CSV header with enhanced fields
  static String getCsvHeader() {
    return 'ID,Nama,No Telefon,No Kad Pengenalan,Alamat,Negeri,Poskod,Jantina,Tarikh Lahir,Tarikh Daftar,Masjid ID,Ketua Keluarga ID,Ahli Keluarga IDs,Status Pengesahan,Tarikh Disahkan,Disahkan Oleh,Ahli Khairat,Tarikh Sertai Khairat,Jumlah Khairat,Kod Qariah,Metadata';
  }
  
  /// Calculate age from birth date
  int? get age {
    if (birthDate == null) return null;
    final now = DateTime.now();
    int years = now.year - birthDate!.year;
    if (now.month < birthDate!.month || 
        (now.month == birthDate!.month && now.day < birthDate!.day)) {
      years--;
    }
    return years;
  }
  
  /// Check if member is senior citizen (warga emas)
  bool get isWargaEmas => age != null && age! >= 60;
  
  /// Check if member is family head
  bool get isFamilyHead => familyHeadId == null || familyHeadId == id;
}

/// Family registration data
class FamilyRegistration {
  final String familyHeadId;
  final List<Qariah> familyMembers;
  final String masjidId;
  final String qariahCode;
  final DateTime registrationDate;

  FamilyRegistration({
    required this.familyHeadId,
    required this.familyMembers,
    required this.masjidId,
    required this.qariahCode,
    DateTime? registrationDate,
  }) : registrationDate = registrationDate ?? DateTime.now();
}

/// Khairat payment record
class KhairatPayment {
  final String id;
  final String qariahId;
  final double amount;
  final DateTime paymentDate;
  final String paymentMethod;
  final String? referenceNumber;
  final bool isVerified;

  KhairatPayment({
    String? id,
    required this.qariahId,
    required this.amount,
    required this.paymentDate,
    required this.paymentMethod,
    this.referenceNumber,
    this.isVerified = false,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
        'id': id,
        'qariahId': qariahId,
        'amount': amount,
        'paymentDate': paymentDate.toIso8601String(),
        'paymentMethod': paymentMethod,
        'referenceNumber': referenceNumber,
        'isVerified': isVerified,
      };

  factory KhairatPayment.fromJson(Map<String, dynamic> json) {
    return KhairatPayment(
      id: json['id'] as String,
      qariahId: json['qariahId'] as String,
      amount: json['amount'] as double,
      paymentDate: DateTime.parse(json['paymentDate'] as String),
      paymentMethod: json['paymentMethod'] as String,
      referenceNumber: json['referenceNumber'] as String?,
      isVerified: json['isVerified'] as bool,
    );
  }
}

/// Announcement entity with temporal awareness
class Announcement {
  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime? expiresAt;
  final bool isPinned;
  final String? masjidId;

  Announcement({
    String? id,
    required this.title,
    required this.content,
    DateTime? createdAt,
    this.expiresAt,
    this.isPinned = false,
    this.masjidId,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        createdAt = createdAt ?? DateTime.now();

  /// Serialization for persistent storage
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'content': content,
        'createdAt': createdAt.toIso8601String(),
        'expiresAt': expiresAt?.toIso8601String(),
        'isPinned': isPinned,
        'masjidId': masjidId,
      };

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      expiresAt: json['expiresAt'] != null 
          ? DateTime.parse(json['expiresAt'] as String)
          : null,
      isPinned: json['isPinned'] as bool? ?? false,
      masjidId: json['masjidId'] as String?,
    );
  }

  /// Check announcement validity
  bool get isValid {
    if (expiresAt == null) return true;
    return DateTime.now().isBefore(expiresAt!);
  }
}

/// Lecture entity with comprehensive scheduling metadata
class Lecture {
  final String id;
  final LectureType type;
  final String title;
  final String speaker;
  final DateTime dateTime;
  final String? location;
  final String? description;
  final bool isRecurring;
  final RecurrencePattern? recurrence;
  final String? speakerImageUrl;
  final String? speakerImagePath; // Local image path
  final String? masjidId;

  Lecture({
    String? id,
    required this.type,
    required this.title,
    required this.speaker,
    required this.dateTime,
    this.location,
    this.description,
    this.isRecurring = false,
    this.recurrence,
    this.speakerImageUrl,
    this.speakerImagePath,
    this.masjidId,
  }) : id = id ?? DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString().split('.').last,
        'title': title,
        'speaker': speaker,
        'dateTime': dateTime.toIso8601String(),
        'location': location,
        'description': description,
        'isRecurring': isRecurring,
        'recurrence': recurrence?.toJson(),
        'speakerImageUrl': speakerImageUrl,
        'speakerImagePath': speakerImagePath,
        'masjidId': masjidId,
      };

  factory Lecture.fromJson(Map<String, dynamic> json) {
    return Lecture(
      id: json['id'] as String,
      type: LectureType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
        orElse: () => LectureType.other,
      ),
      title: json['title'] as String,
      speaker: json['speaker'] as String,
      dateTime: DateTime.parse(json['dateTime'] as String),
      location: json['location'] as String?,
      description: json['description'] as String?,
      isRecurring: json['isRecurring'] as bool? ?? false,
      recurrence: json['recurrence'] != null
          ? RecurrencePattern.fromJson(json['recurrence'] as Map<String, dynamic>)
          : null,
      speakerImageUrl: json['speakerImageUrl'] as String?,
      speakerImagePath: json['speakerImagePath'] as String?,
      masjidId: json['masjidId'] as String?,
    );
  }

  /// Generate next occurrence for recurring lectures
  DateTime? getNextOccurrence() {
    if (!isRecurring || recurrence == null) return null;
    
    final now = DateTime.now();
    if (dateTime.isAfter(now)) return dateTime;
    
    // Calculate next occurrence based on recurrence pattern
    return recurrence!.calculateNext(dateTime, now);
  }
}

/// Lecture type enumeration with contextual mapping
enum LectureType {
  subuh,
  dhuha,
  maghrib,
  other;

  String get displayName {
    switch (this) {
      case LectureType.subuh:
        return 'Kuliah Subuh';
      case LectureType.dhuha:
        return 'Kuliah Dhuha';
      case LectureType.maghrib:
        return 'Kuliah Maghrib';
      case LectureType.other:
        return 'Kuliah Lain';
    }
  }
}

/// Recurrence pattern for lecture scheduling
class RecurrencePattern {
  final RecurrenceType type;
  final int interval;
  final List<int>? daysOfWeek; // 1-7, Monday-Sunday
  final int? dayOfMonth;

  RecurrencePattern({
    required this.type,
    this.interval = 1,
    this.daysOfWeek,
    this.dayOfMonth,
  });

  Map<String, dynamic> toJson() => {
        'type': type.toString().split('.').last,
        'interval': interval,
        'daysOfWeek': daysOfWeek,
        'dayOfMonth': dayOfMonth,
      };

  factory RecurrencePattern.fromJson(Map<String, dynamic> json) {
    return RecurrencePattern(
      type: RecurrenceType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
      ),
      interval: json['interval'] as int? ?? 1,
      daysOfWeek: (json['daysOfWeek'] as List<dynamic>?)?.cast<int>(),
      dayOfMonth: json['dayOfMonth'] as int?,
    );
  }

  DateTime? calculateNext(DateTime from, DateTime after) {
    switch (type) {
      case RecurrenceType.daily:
        return from.add(Duration(days: interval));
      case RecurrenceType.weekly:
        // Implementation for weekly recurrence
        return from.add(Duration(days: 7 * interval));
      case RecurrenceType.monthly:
        // Implementation for monthly recurrence
        return DateTime(from.year, from.month + interval, from.day, 
            from.hour, from.minute);
      default:
        return null;
    }
  }
}

enum RecurrenceType { daily, weekly, monthly }

/// Admin activity log
class AdminLog {
  final String id;
  final String adminId;
  final String action;
  final String details;
  final DateTime timestamp;
  final String? masjidId;

  AdminLog({
    String? id,
    required this.adminId,
    required this.action,
    required this.details,
    DateTime? timestamp,
    this.masjidId,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'adminId': adminId,
        'action': action,
        'details': details,
        'timestamp': timestamp.toIso8601String(),
        'masjidId': masjidId,
      };

  factory AdminLog.fromJson(Map<String, dynamic> json) {
    return AdminLog(
      id: json['id'] as String,
      adminId: json['adminId'] as String,
      action: json['action'] as String,
      details: json['details'] as String,
      timestamp: DateTime.parse(json['timestamp'] as String),
      masjidId: json['masjidId'] as String?,
    );
  }
}

/// Media metadata for gallery
enum MediaType { image, video }

class MediaMetadata {
  final String id;
  final String path;
  final String fileName;
  final MediaType type;
  final DateTime capturedAt;
  final int sizeInBytes;
  final String? description;
  final String? masjidId;

  MediaMetadata({
    String? id,
    required this.path,
    required this.fileName,
    required this.type,
    DateTime? capturedAt,
    required this.sizeInBytes,
    this.description,
    this.masjidId,
  })  : id = id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        capturedAt = capturedAt ?? DateTime.now();

  String get formattedSize {
    if (sizeInBytes < 1024) return '$sizeInBytes B';
    if (sizeInBytes < 1024 * 1024) {
      return '${(sizeInBytes / 1024).toStringAsFixed(1)} KB';
    }
    if (sizeInBytes < 1024 * 1024 * 1024) {
      return '${(sizeInBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(sizeInBytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'fileName': fileName,
        'type': type.toString().split('.').last,
        'capturedAt': capturedAt.toIso8601String(),
        'sizeInBytes': sizeInBytes,
        'description': description,
        'masjidId': masjidId,
      };

  factory MediaMetadata.fromJson(Map<String, dynamic> json) {
    return MediaMetadata(
      id: json['id'] as String,
      path: json['path'] as String,
      fileName: json['fileName'] as String,
      type: MediaType.values.firstWhere(
        (e) => e.toString().split('.').last == json['type'],
      ),
      capturedAt: DateTime.parse(json['capturedAt'] as String),
      sizeInBytes: json['sizeInBytes'] as int,
      description: json['description'] as String?,
      masjidId: json['masjidId'] as String?,
    );
  }
}

/// Change event for real-time updates
enum ChangeType { added, updated, deleted }

class QariahChangeEvent {
  final ChangeType type;
  final Qariah qariah;
  final DateTime timestamp;

  QariahChangeEvent({
    required this.type,
    required this.qariah,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();
}