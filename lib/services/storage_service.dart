import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:shared_preferences/shared_preferences.dart';
import '../models.dart';

// Conditional imports with CORRECT syntax
import 'dart:io' if (dart.library.html) 'platform_stubs.dart' as io;
import 'package:path_provider/path_provider.dart' if (dart.library.html) 'platform_stubs.dart' as path_provider;
import 'package:permission_handler/permission_handler.dart' if (dart.library.html) 'platform_stubs.dart' as permission;
import 'package:file_picker/file_picker.dart' if (dart.library.html) 'platform_stubs.dart' as file_picker;

// Import Google Drive service
import 'google_drive_service.dart';
import 'qariah_service.dart'; // ADD THIS LINE

/// Enhanced storage service with Google Drive integration
class StorageService {
  static final StorageService instance = StorageService._internal();
  StorageService._internal();

  io.Directory? _appDirectory;
  io.Directory? _masjidKuDirectory;
  
  // Enhanced web storage with persistence
  final Map<String, String> _webStorage = {};
  final Map<String, DateTime> _webStorageTimestamps = {};
  
  // File operation queue for better performance
  final _fileOperationQueue = <Future<void>>[];
  bool _isProcessingQueue = false;
  
  // Cache for frequently accessed files
  final Map<String, String> _fileCache = {};
  final Map<String, DateTime> _fileCacheTimestamps = {};
  static const Duration _cacheValidity = Duration(minutes: 5);
  
  // Google Drive integration - lazy initialization to prevent circular dependency
  GoogleDriveService? _driveService;
  GoogleDriveService get driveService {
    _driveService ??= GoogleDriveService.instance;
    return _driveService!;
  }
  
  bool _useGoogleDrive = false;
  bool _autoSync = true;
  
  // Storage mode
  StorageMode _storageMode = StorageMode.local;
  
  // Strategic folder architecture
  static const String appFolderName = 'MasjidKu';
  static const String imageFolder = 'gambar';
  static const String videoFolder = 'video';
  static const String backupFolder = 'backup';
  static const String cacheFolder = 'cache';
  static const String tempFolder = 'temp';
  
  // File names
  static const String announcementFile = 'pengumuman.txt';
  static const String lectureFile = 'kuliah.json';
  static const String qariahFile = 'data_qariah.csv';
  static const String masjidFile = 'masjid.json';
  static const String ajkFile = 'ajk.json';
  static const String khairatFile = 'khairat.json';
  static const String adminLogFile = 'admin_log.json';
  static const String settingsFile = 'settings.json';

  /// Initialize storage with enhanced error recovery
  Future<void> initialize() async {
    try {
      // Load storage preferences first
      await _loadStoragePreferences();
      
      if (kIsWeb) {
        await _initializeWebStorage();
      } else {
        await _initializeMobileStorage();
      }
      
      // Start file operation processor
      _startFileOperationProcessor();
      
      // Auto-sync if enabled and signed in
      if (_autoSync && _useGoogleDrive && driveService.isSignedIn) {
        driveService.syncFromDrive();
      }
      
      debugPrint('StorageService: Initialization complete');
    } catch (e) {
      debugPrint('StorageService: Initialization error: $e');
      
      // Attempt recovery
      if (!kIsWeb) {
        await _attemptStorageRecovery();
      }
    }
  }
  
  /// Load storage preferences
  Future<void> _loadStoragePreferences() async {
    final prefs = await getSharedPreferences();
    _useGoogleDrive = prefs.getBool('use_google_drive') ?? false;
    _autoSync = prefs.getBool('auto_sync') ?? true;
    
    final modeIndex = prefs.getInt('storage_mode') ?? 0;
    _storageMode = StorageMode.values[modeIndex];
  }
  
  /// Save storage preferences
  Future<void> _saveStoragePreferences() async {
    final prefs = await getSharedPreferences();
    await prefs.setBool('use_google_drive', _useGoogleDrive);
    await prefs.setBool('auto_sync', _autoSync);
    await prefs.setInt('storage_mode', _storageMode.index);
  }
  
  /// Enable Google Drive storage
  Future<bool> enableGoogleDrive() async {
    final success = await driveService.signIn();
    if (success) {
      _useGoogleDrive = true;
      _storageMode = StorageMode.googleDrive;
      await _saveStoragePreferences();
      
      // Create masjid-specific folder structure
      final prefs = await getSharedPreferences();
      final masjidId = prefs.getString('current_masjid_id');
      
      if (masjidId != null) {
        await driveService.createMasjidFolder(masjidId);
      }
      
      // Initial sync
      if (_autoSync) {
        await driveService.syncToDrive();
        
        // Start watching for changes to qariah data
        driveService.watchForChanges(
          fileName: 'data_qariah.csv',
          onChanged: (content) async {
            debugPrint('StorageService: Qariah data changed in Drive, updating local');
            
            // Update local file
            await writeTextFile(qariahPath, String.fromCharCodes(content));
            
            // Clear cache to force reload
            _fileCache.remove('data_qariah.csv');
            _fileCacheTimestamps.remove('data_qariah.csv');
            
            // Notify qariah service to reload
            try {
              final qariahService = QariahService.instance;
              await qariahService.refreshData();
              debugPrint('StorageService: Qariah data refreshed successfully');
            } catch (e) {
              debugPrint('StorageService: Error refreshing qariah data: $e');
            }
          },
          interval: const Duration(seconds: 30), // Check every 30 seconds
        );
        
        debugPrint('StorageService: Google Drive file watching enabled');
      }
    }
    return success;
  }
  
  /// Disable Google Drive storage
  Future<void> disableGoogleDrive() async {
    await driveService.signOut();
    _useGoogleDrive = false;
    _storageMode = StorageMode.local;
    await _saveStoragePreferences();
  }
  
  /// Set storage mode
  Future<void> setStorageMode(StorageMode mode) async {
    _storageMode = mode;
    await _saveStoragePreferences();
    
    if (mode == StorageMode.googleDrive && !driveService.isSignedIn) {
      await enableGoogleDrive();
    }
  }
  
  /// Toggle auto-sync
  Future<void> setAutoSync(bool enabled) async {
    _autoSync = enabled;
    await _saveStoragePreferences();
  }
  
  /// Initialize mobile storage with enhanced permission handling
  Future<void> _initializeMobileStorage() async {
    try {
      // Request permissions based on platform
      if (!kIsWeb && io.Platform.isAndroid) {
        await _requestAndroidPermissions();
      } else if (!kIsWeb && io.Platform.isIOS) {
        // iOS doesn't require storage permissions for app directory
      }
      
      await _initializeDirectories();
      await _createFolderStructure();
      await _ensureDataFilesExist();
      await _cleanupTempFiles();
      
    } catch (e) {
      debugPrint('StorageService: Mobile initialization error: $e');
      throw e;
    }
  }

  /// Enhanced Android permission handling
  Future<void> _requestAndroidPermissions() async {
    if (kIsWeb) return;
    
    try {
      final deviceInfo = await _getAndroidVersion();
      
      if (deviceInfo >= 33) {
        // Android 13+ granular permissions
        final permissions = [
          permission.Permission.photos,
          permission.Permission.videos,
          permission.Permission.notification,
        ];
        
        Map<permission.Permission, permission.PermissionStatus> statuses = 
            await permissions.request();
        
        // Log permission results
        statuses.forEach((perm, status) {
          debugPrint('StorageService: $perm - $status');
        });
        
      } else if (deviceInfo >= 30) {
        // Android 11-12
        final status = await permission.Permission.storage.status;
        if (!status.isGranted) {
          await permission.Permission.storage.request();
        }
      } else {
        // Legacy Android
        await permission.Permission.storage.request();
      }
      
      // Always request location for mosque discovery
      await permission.Permission.location.request();
      
    } catch (e) {
      debugPrint('StorageService: Permission request error: $e');
    }
  }

  /// Initialize directory structure
  Future<void> _initializeDirectories() async {
    if (kIsWeb) return;
    
    try {
      // Get application documents directory
      _appDirectory = await path_provider.getApplicationDocumentsDirectory();
      _masjidKuDirectory = io.Directory('${_appDirectory!.path}/$appFolderName');
      
      // Create main directory if not exists
      if (!await _masjidKuDirectory!.exists()) {
        await _masjidKuDirectory!.create(recursive: true);
      }
      
      debugPrint('StorageService: Base directory: ${_masjidKuDirectory!.path}');
      
    } catch (e) {
      debugPrint('StorageService: Directory initialization error: $e');
      
      // Fallback to temporary directory
      _appDirectory = await path_provider.getTemporaryDirectory();
      _masjidKuDirectory = io.Directory('${_appDirectory!.path}/$appFolderName');
    }
  }

  /// Create comprehensive folder structure
  Future<void> _createFolderStructure() async {
    if (kIsWeb || _masjidKuDirectory == null) return;
    
    try {
      final folders = [
        imageFolder,
        videoFolder,
        backupFolder,
        cacheFolder,
        tempFolder,
        'masjid_data',
        'logs',
        'exports',
      ];
      
      for (final folder in folders) {
        final dir = io.Directory('${_masjidKuDirectory!.path}/$folder');
        if (!await dir.exists()) {
          await dir.create(recursive: true);
        }
      }
      
    } catch (e) {
      debugPrint('StorageService: Folder creation error: $e');
    }
  }

  /// Ensure all data files exist with proper initialization
  Future<void> _ensureDataFilesExist() async {
    try {
      final filesToCheck = {
        masjidPath: '[]',
        qariahPath: Qariah.getCsvHeader(),
        announcementPath: '[]',
        lecturePath: '[]',
        ajkPath: '[]',
        khairatPath: '{}',
        adminLogPath: '[]',
        settingsPath: '{}',
      };
      
      for (final entry in filesToCheck.entries) {
        if (!await fileExists(entry.key)) {
          await writeTextFile(entry.key, entry.value);
          debugPrint('StorageService: Created ${entry.key}');
        }
      }
      
    } catch (e) {
      debugPrint('StorageService: Error ensuring data files: $e');
    }
  }

  /// Clean up temporary files
  Future<void> _cleanupTempFiles() async {
    if (kIsWeb || _masjidKuDirectory == null) return;
    
    try {
      final tempDir = io.Directory('${_masjidKuDirectory!.path}/$tempFolder');
      if (await tempDir.exists()) {
        final now = DateTime.now();
        final entities = tempDir.listSync();
        
        for (final entity in entities) {
          if (entity is io.File) {
            final stat = await entity.stat();
            if (now.difference(stat.modified).inDays > 1) {
              await entity.delete();
            }
          }
        }
      }
    } catch (e) {
      debugPrint('StorageService: Temp cleanup error: $e');
    }
  }

  /// Web storage initialization with IndexedDB fallback
  Future<void> _initializeWebStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Load persisted data from SharedPreferences
      for (final key in [
        announcementFile,
        lectureFile,
        qariahFile,
        masjidFile,
        ajkFile,
        khairatFile,
        adminLogFile,
        settingsFile,
      ]) {
        final value = prefs.getString(key);
        if (value != null) {
          _webStorage[key] = value;
          _webStorageTimestamps[key] = DateTime.now();
        }
      }
      
      // Initialize empty files if needed
      if (_webStorage[masjidFile] == null) {
        _webStorage[masjidFile] = '[]';
      }
      if (_webStorage[qariahFile] == null) {
        _webStorage[qariahFile] = Qariah.getCsvHeader();
      }
      
      // Ensure all required files exist
      await _ensureDataFilesExist();
      
      debugPrint('StorageService: Web storage initialized');
      
    } catch (e) {
      debugPrint('StorageService: Web initialization error: $e');
    }
  }

  /// File operation processor for better performance
  void _startFileOperationProcessor() {
    Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (!_isProcessingQueue && _fileOperationQueue.isNotEmpty) {
        _processFileOperationQueue();
      }
    });
  }

  Future<void> _processFileOperationQueue() async {
    if (_isProcessingQueue || _fileOperationQueue.isEmpty) return;
    
    _isProcessingQueue = true;
    
    try {
      while (_fileOperationQueue.isNotEmpty) {
        final operation = _fileOperationQueue.removeAt(0);
        await operation;
      }
    } catch (e) {
      debugPrint('StorageService: Queue processing error: $e');
    } finally {
      _isProcessingQueue = false;
    }
  }

  /// Get SharedPreferences instance
  Future<SharedPreferences> getSharedPreferences() async {
    return await SharedPreferences.getInstance();
  }

  /// Enhanced file writing with caching, queuing, and Google Drive sync
  Future<bool> writeTextFile(String filePath, String content) async {
    try {
      // Update cache immediately
      final fileName = filePath.split('/').last;
      _fileCache[fileName] = content;
      _fileCacheTimestamps[fileName] = DateTime.now();
      
      // Local storage handling
      bool localSuccess = false;
      
      if (kIsWeb) {
        // Web storage
        _webStorage[fileName] = content;
        _webStorageTimestamps[fileName] = DateTime.now();
        
        // Persist to SharedPreferences
        final prefs = await getSharedPreferences();
        await prefs.setString(fileName, content);
        
        localSuccess = true;
      } else {
        // Mobile storage
        final completer = Completer<bool>();
        
        // Create the async operation as a Future
        final fileOperation = () async {
          try {
            final file = io.File(filePath);
            
            // Create directory if doesn't exist
            final directory = file.parent;
            if (!await directory.exists()) {
              await directory.create(recursive: true);
            }
            
            // Write to temporary file first
            final tempFile = io.File('$filePath.tmp');
            await tempFile.writeAsString(content);
            
            // Atomic rename
            await tempFile.rename(filePath);
            
            completer.complete(true);
          } catch (e) {
            debugPrint('StorageService: Write file error: $e');
            completer.complete(false);
          }
        }();
        
        // Add the actual Future to the queue
        _fileOperationQueue.add(fileOperation);
        
        localSuccess = await completer.future;
      }
      
      // Google Drive sync if enabled
      if (_useGoogleDrive && driveService.isSignedIn && localSuccess) {
        // Queue for Drive sync
        Future.delayed(const Duration(seconds: 1), () async {
          await driveService.uploadFile(
            fileName: fileName,
            content: Uint8List.fromList(content.codeUnits),
            mimeType: fileName.endsWith('.json') ? 'application/json' : 'text/plain',
          );
        });
      }
      
      return localSuccess;
      
    } catch (e) {
      debugPrint('StorageService: Write file error: $e');
      return false;
    }
  }

  /// Enhanced file reading with caching and Google Drive fallback
  Future<String?> readTextFile(String filePath) async {
    try {
      final fileName = filePath.split('/').last;
      
      // Check cache first
      if (_fileCache.containsKey(fileName)) {
        final timestamp = _fileCacheTimestamps[fileName];
        if (timestamp != null && 
            DateTime.now().difference(timestamp) < _cacheValidity) {
          return _fileCache[fileName];
        }
      }
      
      // Try local storage first
      String? content;
      
      if (kIsWeb) {
        // Web storage
        if (_webStorage.containsKey(fileName)) {
          content = _webStorage[fileName];
        } else {
          // Try SharedPreferences
          final prefs = await getSharedPreferences();
          content = prefs.getString(fileName);
          if (content != null) {
            _webStorage[fileName] = content;
            _webStorageTimestamps[fileName] = DateTime.now();
          }
        }
      } else {
        // Mobile file reading
        final file = io.File(filePath);
        if (await file.exists()) {
          content = await file.readAsString();
        }
      }
      
      // If local not found and Google Drive enabled, try Drive
      if (content == null && _storageMode == StorageMode.googleDrive && 
          driveService.isSignedIn) {
        final files = await driveService.listFiles(query: "name='$fileName'");
        if (files.isNotEmpty && files.first.id != null) {
          final driveContent = await driveService.downloadFile(files.first.id!);
          if (driveContent != null) {
            content = String.fromCharCodes(driveContent);
            
            // Save to local for offline access
            await writeTextFile(filePath, content);
          }
        }
      }
      
      // Update cache if content found
      if (content != null) {
        _fileCache[fileName] = content;
        _fileCacheTimestamps[fileName] = DateTime.now();
      }
      
      return content;
      
    } catch (e) {
      debugPrint('StorageService: Read file error: $e');
      return null;
    }
  }

  /// Check file existence
  Future<bool> fileExists(String filePath) async {
    try {
      if (kIsWeb) {
        final fileName = filePath.split('/').last;
        if (_webStorage.containsKey(fileName)) {
          return true;
        }
        
        final prefs = await getSharedPreferences();
        return prefs.containsKey(fileName);
      }
      
      return await io.File(filePath).exists();
      
    } catch (e) {
      return false;
    }
  }

  /// Delete file with cache invalidation
  Future<bool> deleteFile(String filePath) async {
    try {
      final fileName = filePath.split('/').last;
      
      // Remove from cache
      _fileCache.remove(fileName);
      _fileCacheTimestamps.remove(fileName);
      
      bool localSuccess = false;
      
      if (kIsWeb) {
        _webStorage.remove(fileName);
        _webStorageTimestamps.remove(fileName);
        
        final prefs = await getSharedPreferences();
        await prefs.remove(fileName);
        
        localSuccess = true;
      } else {
        final file = io.File(filePath);
        if (await file.exists()) {
          await file.delete();
          localSuccess = true;
        }
      }
      
      // Delete from Google Drive if enabled
      if (_useGoogleDrive && driveService.isSignedIn && localSuccess) {
        final files = await driveService.listFiles(query: "name='$fileName'");
        if (files.isNotEmpty && files.first.id != null) {
          await driveService.deleteFile(files.first.id!);
        }
      }
      
      return localSuccess;
      
    } catch (e) {
      debugPrint('StorageService: Delete file error: $e');
      return false;
    }
  }

  /// Copy file with progress callback
  Future<String?> copyFile(
    String sourcePath, 
    String destinationFolder, {
    void Function(double)? onProgress,
  }) async {
    try {
      if (kIsWeb) {
        debugPrint('StorageService: File copying not supported on web');
        return null;
      }
      
      final sourceFile = io.File(sourcePath);
      if (!await sourceFile.exists()) {
        return null;
      }
      
      final fileName = sourceFile.path.split('/').last;
      final destinationPath = '$destinationFolder/$fileName';
      
      // Create destination directory
      final destDir = io.Directory(destinationFolder);
      if (!await destDir.exists()) {
        await destDir.create(recursive: true);
      }
      
      // Copy with progress tracking
      final sourceLength = await sourceFile.length();
      final destFile = io.File(destinationPath);
      final sink = destFile.openWrite();
      
      int bytesWritten = 0;
      await for (final chunk in sourceFile.openRead()) {
        sink.add(chunk);
        bytesWritten += chunk.length;
        
        if (onProgress != null) {
          onProgress(bytesWritten / sourceLength);
        }
      }
      
      await sink.close();
      
      return destinationPath;
      
    } catch (e) {
      debugPrint('StorageService: Copy file error: $e');
      return null;
    }
  }

  /// Enhanced backup functionality with Google Drive support
  Future<bool> backupData({
    void Function(String)? onStatus,
    void Function(double)? onProgress,
  }) async {
    try {
      onStatus?.call('Menyediakan backup...');
      
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final backupDirName = 'backup_$timestamp';
      
      if (_storageMode == StorageMode.googleDrive && driveService.isSignedIn) {
        // Google Drive backup
        onStatus?.call('Backup ke Google Drive...');
        
        await driveService.syncToDrive();
        
        onStatus?.call('Backup Google Drive selesai!');
        return true;
      }
      
      if (kIsWeb) {
        // Web backup via download
        onStatus?.call('Menyediakan fail backup...');
        
        // Create a JSON backup of all data
        final backupData = {
          'timestamp': timestamp,
          'version': '1.0.0',
          'data': _webStorage,
        };
        
        // Trigger download
        // Implementation would require web-specific download handling
        debugPrint('StorageService: Web backup prepared');
        return true;
      }
      
      // Mobile backup
      final backupPath = await file_picker.FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Pilih lokasi backup',
      );
      
      if (backupPath == null) return false;
      
      final backupDir = io.Directory('$backupPath/$backupDirName');
      await backupDir.create(recursive: true);
      
      onStatus?.call('Menyalin fail data...');
      
      // Files to backup
      final filesToBackup = [
        qariahPath,
        announcementPath,
        lecturePath,
        masjidPath,
        ajkPath,
        khairatPath,
        adminLogPath,
        settingsPath,
      ];
      
      int filesProcessed = 0;
      final totalFiles = filesToBackup.length;
      
      for (final filePath in filesToBackup) {
        if (await fileExists(filePath)) {
          await copyFile(filePath, backupDir.path);
        }
        
        filesProcessed++;
        onProgress?.call(filesProcessed / totalFiles * 0.5);
      }
      
      onStatus?.call('Menyalin media...');
      
      // Backup media folders
      final mediaFolders = [imageFolder, videoFolder];
      
      for (int i = 0; i < mediaFolders.length; i++) {
        final sourceDir = io.Directory('${_masjidKuDirectory!.path}/${mediaFolders[i]}');
        if (await sourceDir.exists()) {
          await _copyDirectory(
            sourceDir, 
            io.Directory('${backupDir.path}/${mediaFolders[i]}'),
            onProgress: (p) => onProgress?.call(0.5 + (p * 0.5 / mediaFolders.length)),
          );
        }
      }
      
      onStatus?.call('Backup selesai!');
      return true;
      
    } catch (e) {
      debugPrint('StorageService: Backup error: $e');
      onStatus?.call('Backup gagal: $e');
      return false;
    }
  }

  /// Restore data from backup
  Future<bool> restoreData({
    void Function(String)? onStatus,
    void Function(double)? onProgress,
  }) async {
    try {
      if (_storageMode == StorageMode.googleDrive && driveService.isSignedIn) {
        // Restore from Google Drive
        onStatus?.call('Memulihkan dari Google Drive...');
        
        await driveService.syncFromDrive();
        
        onStatus?.call('Pemulihan dari Google Drive selesai!');
        return true;
      }
      
      if (kIsWeb) {
        debugPrint('StorageService: Restore not fully implemented for web');
        return false;
      }
      
      onStatus?.call('Memilih folder backup...');
      
      final backupPath = await file_picker.FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Pilih folder backup',
      );
      
      if (backupPath == null) return false;
      
      final backupDir = io.Directory(backupPath);
      if (!await backupDir.exists()) {
        onStatus?.call('Folder backup tidak dijumpai');
        return false;
      }
      
      onStatus?.call('Mengesahkan backup...');
      
      // Verify backup integrity
      final requiredFiles = [masjidFile, qariahFile];
      for (final file in requiredFiles) {
        if (!await io.File('${backupDir.path}/$file').exists()) {
          onStatus?.call('Backup tidak sah: $file tidak dijumpai');
          return false;
        }
      }
      
      onStatus?.call('Memulihkan data...');
      
      // Create safety backup first
      final safetyBackup = io.Directory('${_masjidKuDirectory!.path}/safety_backup');
      if (!await safetyBackup.exists()) {
        await safetyBackup.create(recursive: true);
      }
      
      // Backup current data
      final currentFiles = [
        qariahFile,
        announcementFile,
        lectureFile,
        masjidFile,
        ajkFile,
        khairatFile,
        adminLogFile,
        settingsFile,
      ];
      
      for (final file in currentFiles) {
        if (await fileExists('$basePath/$file')) {
          await copyFile('$basePath/$file', safetyBackup.path);
        }
      }
      
      // Restore files
      int filesProcessed = 0;
      final totalFiles = currentFiles.length;
      
      for (final fileName in currentFiles) {
        final sourceFile = io.File('${backupDir.path}/$fileName');
        if (await sourceFile.exists()) {
          final content = await sourceFile.readAsString();
          await writeTextFile('$basePath/$fileName', content);
          
          // Clear cache for this file
          _fileCache.remove(fileName);
          _fileCacheTimestamps.remove(fileName);
        }
        
        filesProcessed++;
        onProgress?.call(filesProcessed / totalFiles * 0.7);
      }
      
      onStatus?.call('Memulihkan media...');
      
      // Restore media folders
      final mediaFolders = [imageFolder, videoFolder];
      
      for (int i = 0; i < mediaFolders.length; i++) {
        final backupMediaDir = io.Directory('${backupDir.path}/${mediaFolders[i]}');
        if (await backupMediaDir.exists()) {
          final destDir = io.Directory('${_masjidKuDirectory!.path}/${mediaFolders[i]}');
          await _copyDirectory(
            backupMediaDir,
            destDir,
            onProgress: (p) => onProgress?.call(0.7 + (p * 0.3 / mediaFolders.length)),
          );
        }
      }
      
      onStatus?.call('Pemulihan selesai!');
      return true;
      
    } catch (e) {
      debugPrint('StorageService: Restore error: $e');
      onStatus?.call('Pemulihan gagal: $e');
      return false;
    }
  }

  /// Copy directory recursively with progress
  Future<void> _copyDirectory(
    io.Directory source, 
    io.Directory destination, {
    void Function(double)? onProgress,
  }) async {
    if (!await destination.exists()) {
      await destination.create(recursive: true);
    }
    
    final entities = source.listSync();
    int processed = 0;
    
    for (final entity in entities) {
      if (entity is io.File) {
        final destPath = '${destination.path}/${entity.path.split('/').last}';
        await entity.copy(destPath);
      } else if (entity is io.Directory) {
        final newDir = io.Directory('${destination.path}/${entity.path.split('/').last}');
        await _copyDirectory(entity, newDir);
      }
      
      processed++;
      onProgress?.call(processed / entities.length);
    }
  }

  /// Export qariah data to CSV with enhanced formatting
  Future<bool> exportQariahToCSV(
    List<Qariah> qariahList, {
    void Function(String)? onStatus,
  }) async {
    try {
      onStatus?.call('Menyediakan data...');
      
      // Prepare CSV content
      final buffer = StringBuffer();
      buffer.writeln(Qariah.getCsvHeader());
      
      for (final qariah in qariahList) {
        buffer.writeln(qariah.toCsvRow());
      }
      
      final csvContent = buffer.toString();
      
      if (kIsWeb) {
        // Web download handling
        // Implementation would trigger browser download
        debugPrint('StorageService: CSV export prepared for web');
        return true;
      }
      
      onStatus?.call('Memilih lokasi simpan...');
      
      // Mobile file save
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final fileName = 'qariah_export_$timestamp.csv';
      
      final outputPath = await file_picker.FilePicker.platform.saveFile(
        dialogTitle: 'Simpan fail CSV',
        fileName: fileName,
        type: file_picker.FileType.custom,
        allowedExtensions: ['csv'],
      );
      
      if (outputPath != null) {
        final file = io.File(outputPath);
        await file.writeAsString(csvContent);
        onStatus?.call('Eksport berjaya!');
        return true;
      }
      
      return false;
      
    } catch (e) {
      debugPrint('StorageService: Export CSV error: $e');
      onStatus?.call('Eksport gagal: $e');
      return false;
    }
  }

  /// Get Android SDK version
  Future<int> _getAndroidVersion() async {
    if (kIsWeb || !io.Platform.isAndroid) {
      return 29;
    }
    
    try {
      final versionString = io.Platform.operatingSystemVersion;
      final regex = RegExp(r'Android (\d+)');
      final match = regex.firstMatch(versionString);
      
      if (match != null) {
        final version = int.tryParse(match.group(1)!);
        return version ?? 29;
      }
      
      return 29;
    } catch (e) {
      return 29;
    }
  }

  /// Attempt storage recovery
  Future<void> _attemptStorageRecovery() async {
    if (kIsWeb) return;
    
    try {
      debugPrint('StorageService: Attempting storage recovery...');
      
      // Try alternative directories
      final alternatives = [
        await path_provider.getApplicationDocumentsDirectory(),
        await path_provider.getTemporaryDirectory(),
        await path_provider.getApplicationSupportDirectory(),
      ];
      
      for (final dir in alternatives) {
        try {
          _appDirectory = dir;
          _masjidKuDirectory = io.Directory('${dir.path}/$appFolderName');
          
          if (!await _masjidKuDirectory!.exists()) {
            await _masjidKuDirectory!.create(recursive: true);
          }
          
          debugPrint('StorageService: Recovery successful using ${dir.path}');
          break;
        } catch (e) {
          continue;
        }
      }
      
    } catch (e) {
      debugPrint('StorageService: Recovery failed: $e');
    }
  }

  /// Clear all caches
  void clearAllCaches() {
    _fileCache.clear();
    _fileCacheTimestamps.clear();
    
    if (kIsWeb) {
      _webStorage.clear();
      _webStorageTimestamps.clear();
    }
    
    debugPrint('StorageService: All caches cleared');
  }

  /// Get storage statistics with Google Drive info
  Future<Map<String, dynamic>> getStorageStatistics() async {
    try {
      final baseStats = await _getLocalStorageStatistics();
      
      // Add Google Drive statistics if enabled
      if (_useGoogleDrive && driveService.isSignedIn) {
        final driveStats = driveService.getSyncStatistics();
        baseStats['googleDrive'] = driveStats;
      }
      
      baseStats['storageMode'] = _storageMode.toString();
      baseStats['autoSync'] = _autoSync;
      
      return baseStats;
      
    } catch (e) {
      debugPrint('StorageService: Statistics error: $e');
      return {
        'totalSize': 0,
        'formattedSize': '0 B',
        'fileCount': 0,
        'storageMode': _storageMode.toString(),
      };
    }
  }
  
  /// Get local storage statistics
  Future<Map<String, dynamic>> _getLocalStorageStatistics() async {
    if (kIsWeb) {
      // Web storage estimation
      return {
        'totalSize': _webStorage.values.fold(0, (sum, content) => sum + content.length),
        'fileCount': _webStorage.length,
        'cacheSize': _fileCache.values.fold(0, (sum, content) => sum + content.length),
      };
    }
    
    // Mobile storage statistics
    int totalSize = 0;
    int fileCount = 0;
    int imageCount = 0;
    int videoCount = 0;
    
    // Calculate sizes
    final directories = [
      _masjidKuDirectory!,
      io.Directory('${_masjidKuDirectory!.path}/$imageFolder'),
      io.Directory('${_masjidKuDirectory!.path}/$videoFolder'),
    ];
    
    for (final dir in directories) {
      if (await dir.exists()) {
        await for (final entity in dir.list(recursive: true)) {
          if (entity is io.File) {
            final stat = await entity.stat();
            totalSize += stat.size;
            fileCount++;
            
            final path = entity.path.toLowerCase();
            if (path.endsWith('.jpg') || path.endsWith('.png')) {
              imageCount++;
            } else if (path.endsWith('.mp4') || path.endsWith('.mov')) {
              videoCount++;
            }
          }
        }
      }
    }
    
    return {
      'totalSize': totalSize,
      'formattedSize': _formatBytes(totalSize),
      'fileCount': fileCount,
      'imageCount': imageCount,
      'videoCount': videoCount,
      'cacheSize': _fileCache.values.fold(0, (sum, content) => sum + content.length),
   };
 }

 /// Format bytes to human readable
 String _formatBytes(int bytes) {
   if (bytes < 1024) return '$bytes B';
   if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
   if (bytes < 1024 * 1024 * 1024) {
     return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
   }
   return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
 }

 /// Clean app data with safety checks
 Future<void> cleanAppData({
   bool keepUserData = true,
   void Function(String)? onStatus,
 }) async {
   try {
     onStatus?.call('Membersihkan data aplikasi...');
     
     // Clear SharedPreferences
     final prefs = await getSharedPreferences();
     
     if (keepUserData) {
       // Keep essential data
       final essentialKeys = ['current_masjid_id', 'user_preferences', 'use_google_drive', 'auto_sync', 'storage_mode'];
       final preservedData = <String, dynamic>{};
       
       for (final key in essentialKeys) {
         if (prefs.containsKey(key)) {
           preservedData[key] = prefs.get(key);
         }
       }
       
       await prefs.clear();
       
       // Restore essential data
       for (final entry in preservedData.entries) {
         if (entry.value is String) {
           await prefs.setString(entry.key, entry.value);
         } else if (entry.value is bool) {
           await prefs.setBool(entry.key, entry.value);
         } else if (entry.value is int) {
           await prefs.setInt(entry.key, entry.value);
         }
       }
     } else {
       await prefs.clear();
     }
     
     // Clear caches
     clearAllCaches();
     
     // Clear temporary files
     await _cleanupTempFiles();
     
     onStatus?.call('Pembersihan selesai');
     debugPrint('StorageService: App data cleaned successfully');
     
   } catch (e) {
     debugPrint('StorageService: Error cleaning app data: $e');
     onStatus?.call('Ralat semasa pembersihan: $e');
   }
 }

 /// Sync with Google Drive manually
 Future<bool> syncWithGoogleDrive({
   void Function(String)? onStatus,
   void Function(double)? onProgress,
 }) async {
   if (!driveService.isSignedIn) {
     onStatus?.call('Sila log masuk ke Google Drive terlebih dahulu');
     return false;
   }

   try {
     onStatus?.call('Menyegerakkan dengan Google Drive...');
     
     // Subscribe to progress updates
     final progressSubscription = driveService.syncProgressStream.listen((progress) {
       onProgress?.call(progress);
     });

     // Upload local changes
     onStatus?.call('Memuat naik perubahan tempatan...');
     await driveService.syncToDrive();
     
     // Download remote changes
     onStatus?.call('Memuat turun perubahan dari Drive...');
     await driveService.syncFromDrive();
     
     progressSubscription.cancel();
     onStatus?.call('Penyegerakan selesai!');
     return true;
     
   } catch (e) {
     debugPrint('StorageService: Sync error: $e');
     onStatus?.call('Ralat penyegerakan: $e');
     return false;
   }
 }

 // Path getters with null safety
 String get basePath => kIsWeb ? 'web_storage' : (_masjidKuDirectory?.path ?? '');
 String get imagePath => '$basePath/$imageFolder';
 String get videoPath => '$basePath/$videoFolder';
 String get backupPath => '$basePath/$backupFolder';
 String get cachePath => '$basePath/$cacheFolder';
 String get tempPath => '$basePath/$tempFolder';
 String get announcementPath => kIsWeb ? announcementFile : '$basePath/$announcementFile';
 String get lecturePath => kIsWeb ? lectureFile : '$basePath/$lectureFile';
 String get qariahPath => kIsWeb ? qariahFile : '$basePath/$qariahFile';
 String get masjidPath => kIsWeb ? masjidFile : '$basePath/$masjidFile';
 String get ajkPath => kIsWeb ? ajkFile : '$basePath/$ajkFile';
 String get khairatPath => kIsWeb ? khairatFile : '$basePath/$khairatFile';
 String get adminLogPath => kIsWeb ? adminLogFile : '$basePath/$adminLogFile';
 String get settingsPath => kIsWeb ? settingsFile : '$basePath/$settingsFile';
 
 /// Get masjid-specific paths
 String getMasjidDataPath(String masjidId) {
   return kIsWeb 
       ? 'masjid_$masjidId' 
       : '${_masjidKuDirectory?.path ?? ''}/masjid_data/$masjidId';
 }
 
 /// Create masjid-specific directory
 Future<void> createMasjidDirectory(String masjidId) async {
   if (!kIsWeb && _masjidKuDirectory != null) {
     final dir = io.Directory(getMasjidDataPath(masjidId));
     if (!await dir.exists()) {
       await dir.create(recursive: true);
     }
   }
 }
 
 /// Get current storage mode
 StorageMode get storageMode => _storageMode;
 
 /// Check if Google Drive is enabled
 bool get isGoogleDriveEnabled => _useGoogleDrive && driveService.isSignedIn;
 
 /// Get Google Drive sync state
 Stream<SyncState> get googleDriveSyncState => driveService.syncStateStream;
}

/// Storage modes
enum StorageMode {
 local,           // Local storage only
 googleDrive,     // Google Drive primary, local cache
 hybrid,          // Both local and Drive with sync
}