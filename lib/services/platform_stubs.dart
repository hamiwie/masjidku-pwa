/// Unified platform abstraction layer for cross-platform compatibility
/// This file provides web-compatible stubs for platform-specific APIs
library platform_stubs;

import 'dart:typed_data';

// ============================================================================
// Path Provider Stubs
// ============================================================================

class Directory {
  final String path;
  
  Directory(this.path);
  
  Future<bool> exists() async => false;
  
  Future<Directory> create({bool recursive = false}) async => this;
  
  List<dynamic> listSync() => [];
  
  Stream<dynamic> list({bool recursive = false}) => Stream.empty();
  
  Directory get parent => Directory(
    path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : ''
  );
}

Future<Directory> getApplicationDocumentsDirectory() async {
  return Directory('web_documents');
}

Future<Directory> getTemporaryDirectory() async {
  return Directory('web_temp');
}

Future<Directory> getApplicationSupportDirectory() async {
  return Directory('web_support');
}

// ============================================================================
// Permission Handler Stubs
// ============================================================================

class Permission {
  static const storage = Permission._('storage');
  static const photos = Permission._('photos');
  static const videos = Permission._('videos');
  static const notification = Permission._('notification');
  static const location = Permission._('location');
  
  final String value;
  const Permission._(this.value);
  
  Future<PermissionStatus> get status async => PermissionStatus.granted;
  
  Future<PermissionStatus> request() async => PermissionStatus.granted;
}

enum PermissionStatus {
  granted,
  denied,
  permanentlyDenied;
  
  bool get isGranted => this == PermissionStatus.granted;
}

extension PermissionListExtension on List<Permission> {
  Future<Map<Permission, PermissionStatus>> request() async {
    return Map.fromIterable(this, value: (_) => PermissionStatus.granted);
  }
}

// ============================================================================
// File Picker Stubs
// ============================================================================

class FilePicker {
  static final platform = FilePicker._();
  
  FilePicker._();
  
  Future<String?> getDirectoryPath({String? dialogTitle}) async => null;
  
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    FileType? type,
    List<String>? allowedExtensions,
    Uint8List? bytes,
  }) async => fileName;
  
  Future<FilePickerResult?> pickFiles({
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool allowMultiple = false,
    bool withData = false,
  }) async => null;
}

enum FileType { any, custom, media, image, video, audio }

class FilePickerResult {
  final List<PlatformFile> files = [];
}

class PlatformFile {
  final String name = '';
  final int size = 0;
  final Uint8List? bytes;
  
  PlatformFile({this.bytes});
}

// ============================================================================
// File System Stubs
// ============================================================================

class File {
  final String path;
  
  File(this.path);
  
  Directory get parent => Directory(
    path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : ''
  );
  
  Future<bool> exists() async => false;
  
  Future<File> create({bool recursive = false}) async => this;
  
  Future<void> delete({bool recursive = false}) async {}
  
  Future<String> readAsString() async => '';
  
  Future<Uint8List> readAsBytes() async => Uint8List(0);
  
  Future<File> writeAsString(String contents) async => this;
  
  Future<File> writeAsBytes(List<int> bytes) async => this;
  
  Future<File> copy(String newPath) async => File(newPath);
  
  Future<File> rename(String newPath) async => File(newPath);
  
  Future<int> length() async => 0;
  
  Future<FileStat> stat() async => FileStat();
  
  Stream<List<int>> openRead() => Stream.empty();
  
  IOSink openWrite() => IOSink();
}

class FileStat {
  DateTime get modified => DateTime.now();
  int get size => 0;
}

class IOSink {
  void add(List<int> data) {}
  void write(Object? object) {}
  Future close() async {}
}

class Platform {
  static bool get isAndroid => false;
  static bool get isIOS => false;
  static String get operatingSystemVersion => '';
}