import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:googleapis_auth/auth_io.dart' as auth;
import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:dio_cache_interceptor_hive_store/dio_cache_interceptor_hive_store.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:rxdart/rxdart.dart';
import '../models.dart';
import 'storage_service.dart';

/// Meta-analytical Google Drive service implementing sophisticated cloud storage
/// paradigms with bidirectional synchronization and conflict resolution
class GoogleDriveService {
  static final GoogleDriveService instance = GoogleDriveService._internal();
  GoogleDriveService._internal();

  // Google Sign-In configuration
  static const _scopes = [drive.DriveApi.driveFileScope];
  late GoogleSignIn _googleSignIn;
  
  // Drive API instance
  drive.DriveApi? _driveApi;
  GoogleSignInAccount? _currentUser;
  
  // Dio for optimized networking
  late Dio _dio;
  late CacheOptions _cacheOptions;
  
  // Synchronization state
  final _syncStateController = BehaviorSubject<SyncState>.seeded(SyncState.idle);
  final _syncProgressController = BehaviorSubject<double>.seeded(0.0);
  
  // Sync metadata
  static const String _appFolderId = 'MasjidKu';
  String? _appFolderDriveId;
  
  // Offline queue for operations
  late Box<Map> _syncQueueBox;
  final _syncQueue = <SyncOperation>[];
  Timer? _syncTimer;
  
  // File cache for tracking modifications
  final Map<String, String> _fileCache = {};
  
  // Conflict resolution strategy
  ConflictResolutionStrategy _conflictStrategy = ConflictResolutionStrategy.lastWriteWins;
  
  // Web client ID configuration (replace with your actual client ID)
  static const String? _webClientId = 'YOUR_CLIENT_ID.apps.googleusercontent.com';
  
  /// Stream for sync state monitoring
  Stream<SyncState> get syncStateStream => _syncStateController.stream;
  Stream<double> get syncProgressStream => _syncProgressController.stream;
  
  /// Current sync state
  SyncState get currentSyncState => _syncStateController.value;
  bool get isSignedIn => _currentUser != null;
  String? get userEmail => _currentUser?.email;

  /// Initialize Google Drive service with authentication
  Future<void> initialize() async {
    try {
      // Initialize Google Sign-In with platform-specific configuration
      _googleSignIn = GoogleSignIn(
        scopes: _scopes,
        clientId: kIsWeb ? _webClientId : null,
      );
      
      await _initializeHive();
      await _initializeDio();
      await _initializeGoogleSignIn();
      _startSyncTimer();
      
      debugPrint('GoogleDriveService: Initialization complete');
    } catch (e) {
      debugPrint('GoogleDriveService: Initialization error: $e');
      // Service can still function without Google Drive
    }
  }

  /// Initialize Hive for offline caching
  Future<void> _initializeHive() async {
    if (!Hive.isBoxOpen('sync_queue')) {
      _syncQueueBox = await Hive.openBox<Map>('sync_queue');
    } else {
      _syncQueueBox = Hive.box<Map>('sync_queue');
    }
    
    // Load pending operations
    for (final item in _syncQueueBox.values) {
      _syncQueue.add(SyncOperation.fromMap(item));
    }
  }

  /// Initialize Dio with caching
  Future<void> _initializeDio() async {
    final cacheStore = HiveCacheStore(null); // Let HiveCacheStore manage its own box
    
    _cacheOptions = CacheOptions(
      store: cacheStore,
      policy: CachePolicy.refreshForceCache,
      hitCacheOnErrorExcept: [401, 403],
      maxStale: const Duration(days: 7),
      priority: CachePriority.high,
      keyBuilder: CacheOptions.defaultCacheKeyBuilder,
      allowPostMethod: false,
    );

    _dio = Dio()
      ..interceptors.add(DioCacheInterceptor(options: _cacheOptions));
  }

  /// Initialize Google Sign-In
  Future<void> _initializeGoogleSignIn() async {
    _googleSignIn.onCurrentUserChanged.listen((GoogleSignInAccount? account) async {
      _currentUser = account;
      
      if (account != null) {
        await _initializeDriveApi(account);
        await _ensureAppFolder();
        _triggerFullSync();
      } else {
        _driveApi = null;
        _appFolderDriveId = null;
      }
    });

    // Silent sign-in attempt
    try {
      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        _currentUser = account;
        await _initializeDriveApi(account);
        await _ensureAppFolder();
      }
    } catch (e) {
      debugPrint('GoogleDriveService: Silent sign-in failed: $e');
    }
  }

  /// Initialize Drive API with authenticated client
  Future<void> _initializeDriveApi(GoogleSignInAccount account) async {
    final authHeaders = await account.authHeaders;
    final authenticateClient = GoogleAuthClient(authHeaders);
    _driveApi = drive.DriveApi(authenticateClient);
  }

  /// Start synchronization timer
  void _startSyncTimer() {
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (isSignedIn && _syncQueue.isNotEmpty) {
        _processSyncQueue();
      }
    });
  }

  /// Sign in to Google Drive
  Future<bool> signIn() async {
    try {
      _syncStateController.add(SyncState.authenticating);
      
      final account = await _googleSignIn.signIn();
      if (account == null) {
        _syncStateController.add(SyncState.idle);
        return false;
      }
      
      _currentUser = account;
      await _initializeDriveApi(account);
      await _ensureAppFolder();
      
      _syncStateController.add(SyncState.idle);
      _triggerFullSync();
      
      return true;
    } catch (e) {
      debugPrint('GoogleDriveService: Sign in error: $e');
      _syncStateController.add(SyncState.error);
      return false;
    }
  }

  /// Sign out from Google Drive
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    _currentUser = null;
    _driveApi = null;
    _appFolderDriveId = null;
    _syncStateController.add(SyncState.idle);
  }

  /// Ensure app folder exists in Drive
  Future<void> _ensureAppFolder() async {
    if (_driveApi == null) return;

    try {
      // Search for existing folder
      final query = "name='$_appFolderId' and mimeType='application/vnd.google-apps.folder' and trashed=false";
      final fileList = await _driveApi!.files.list(
        q: query,
        spaces: 'drive',
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        _appFolderDriveId = fileList.files!.first.id;
      } else {
        // Create folder
        final folder = drive.File()
          ..name = _appFolderId
          ..mimeType = 'application/vnd.google-apps.folder';

        final created = await _driveApi!.files.create(folder);
        _appFolderDriveId = created.id;
      }
    } catch (e) {
      debugPrint('GoogleDriveService: Ensure folder error: $e');
    }
  }

  /// Upload file to Google Drive with conflict resolution
  Future<String?> uploadFile({
    required String fileName,
    required Uint8List content,
    String? folderId,
    String? mimeType,
    Map<String, String>? metadata,
  }) async {
    if (_driveApi == null || _appFolderDriveId == null) {
      // Queue for later
      _queueOperation(SyncOperation(
        type: OperationType.upload,
        fileName: fileName,
        content: content,
        metadata: metadata,
        timestamp: DateTime.now(),
      ));
      return null;
    }

    try {
      _syncStateController.add(SyncState.uploading);
      
      // Check for existing file
      final existingId = await _findFileId(fileName, folderId ?? _appFolderDriveId!);
      
      final file = drive.File()
        ..name = fileName
        ..parents = [folderId ?? _appFolderDriveId!];
      
      if (metadata != null) {
        file.properties = metadata;
      }

      final media = drive.Media(
        Stream.value(content),
        content.length,
        contentType: mimeType ?? 'application/octet-stream',
      );

      drive.File result;
      if (existingId != null) {
        // Update existing file
        result = await _driveApi!.files.update(
          file,
          existingId,
          uploadMedia: media,
        );
      } else {
        // Create new file
        result = await _driveApi!.files.create(
          file,
          uploadMedia: media,
        );
      }

      _syncStateController.add(SyncState.idle);
      return result.id;
    } catch (e) {
      debugPrint('GoogleDriveService: Upload error: $e');
      _syncStateController.add(SyncState.error);
      
      // Queue for retry
      _queueOperation(SyncOperation(
        type: OperationType.upload,
        fileName: fileName,
        content: content,
        metadata: metadata,
        timestamp: DateTime.now(),
      ));
      
      return null;
    }
  }

  /// Download file from Google Drive
  Future<Uint8List?> downloadFile(String fileId) async {
    if (_driveApi == null) return null;

    try {
      _syncStateController.add(SyncState.downloading);
      
      // Try cache first
      final cacheKey = 'drive_file_$fileId';
      final cachedResponse = await _dio.get(
        cacheKey,
        options: Options(
          extra: {
            'cache': true,
          },
        ),
      ).catchError((_) => null);
      
      if (cachedResponse != null && cachedResponse.data != null) {
        _syncStateController.add(SyncState.idle);
        return Uint8List.fromList(cachedResponse.data);
      }

      // Download from Drive
      final media = await _driveApi!.files.get(
        fileId,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;

      final bytes = <int>[];
      await for (final chunk in media.stream) {
        bytes.addAll(chunk);
      }

      final content = Uint8List.fromList(bytes);
      
      // Cache the content
      await _dio.put(
        cacheKey,
        data: content,
        options: Options(
          extra: {
            'cache': true,
          },
        ),
      ).catchError((_) => null);

      _syncStateController.add(SyncState.idle);
      return content;
    } catch (e) {
      debugPrint('GoogleDriveService: Download error: $e');
      _syncStateController.add(SyncState.error);
      return null;
    }
  }

  /// List files in a folder
  Future<List<drive.File>> listFiles({
    String? folderId,
    String? query,
    int maxResults = 100,
  }) async {
    if (_driveApi == null) return [];

    try {
      final parentId = folderId ?? _appFolderDriveId;
      var q = "trashed=false";
      
      if (parentId != null) {
        q += " and '$parentId' in parents";
      }
      
      if (query != null) {
        q += " and $query";
      }

      final fileList = await _driveApi!.files.list(
        q: q,
        pageSize: maxResults,
        $fields: 'files(id, name, mimeType, modifiedTime, size, properties)',
      );

      return fileList.files ?? [];
    } catch (e) {
      debugPrint('GoogleDriveService: List files error: $e');
      return [];
    }
  }

  /// Delete file from Google Drive
  Future<bool> deleteFile(String fileId) async {
    if (_driveApi == null) {
      _queueOperation(SyncOperation(
        type: OperationType.delete,
        fileId: fileId,
        timestamp: DateTime.now(),
      ));
      return false;
    }

    try {
      await _driveApi!.files.delete(fileId);
      return true;
    } catch (e) {
      debugPrint('GoogleDriveService: Delete error: $e');
      
      _queueOperation(SyncOperation(
        type: OperationType.delete,
        fileId: fileId,
        timestamp: DateTime.now(),
      ));
      
      return false;
    }
  }

  /// Watch for file changes with callback
  Future<void> watchForChanges({
    required String fileName,
    required Function(Uint8List) onChanged,
    Duration interval = const Duration(seconds: 30),
  }) async {
    if (!isSignedIn || _driveApi == null) return;
    
    Timer.periodic(interval, (timer) async {
      try {
        // Find the file in app folder
        final query = "name='$fileName' and '$_appFolderDriveId' in parents and trashed=false";
        final fileList = await _driveApi!.files.list(
          q: query,
          pageSize: 1,
          $fields: 'files(id, name, modifiedTime)',
        );
        
        if (fileList.files != null && fileList.files!.isNotEmpty) {
          final file = fileList.files!.first;
          if (file.id != null) {
            // Check if file has been modified
            final cacheKey = 'drive_file_${file.id}_modified';
            final lastModified = _fileCache[cacheKey];
            final currentModified = file.modifiedTime?.toIso8601String() ?? '';
            
            if (lastModified != currentModified) {
              // File has been modified, download it
              final content = await downloadFile(file.id!);
              if (content != null) {
                _fileCache[cacheKey] = currentModified;
                onChanged(content);
                debugPrint('GoogleDriveService: File $fileName changed, triggering callback');
              }
            }
          }
        }
      } catch (e) {
        debugPrint('GoogleDriveService: Watch file error: $e');
      }
    });
  }

  /// Create masjid-specific folder
  Future<String?> createMasjidFolder(String masjidId) async {
    if (_driveApi == null || _appFolderDriveId == null) return null;
    
    try {
      // Check if folder exists
      final query = "name='masjid_$masjidId' and '$_appFolderDriveId' in parents and mimeType='application/vnd.google-apps.folder' and trashed=false";
      final fileList = await _driveApi!.files.list(
        q: query,
        pageSize: 1,
      );
      
      if (fileList.files != null && fileList.files!.isNotEmpty) {
        return fileList.files!.first.id;
      }
      
      // Create folder
      final folder = drive.File()
        ..name = 'masjid_$masjidId'
        ..mimeType = 'application/vnd.google-apps.folder'
        ..parents = [_appFolderDriveId!];
      
      final created = await _driveApi!.files.create(folder);
      return created.id;
    } catch (e) {
      debugPrint('GoogleDriveService: Create masjid folder error: $e');
      return null;
    }
  }

  /// Find file ID by name
  Future<String?> _findFileId(String fileName, String parentId) async {
    if (_driveApi == null) return null;

    try {
      final query = "name='$fileName' and '$parentId' in parents and trashed=false";
      final fileList = await _driveApi!.files.list(
        q: query,
        pageSize: 1,
      );

      if (fileList.files != null && fileList.files!.isNotEmpty) {
        return fileList.files!.first.id;
      }
      
      return null;
    } catch (e) {
      debugPrint('GoogleDriveService: Find file error: $e');
      return null;
    }
  }

  /// Sync local data to Google Drive
  Future<void> syncToDrive() async {
    if (!isSignedIn || _driveApi == null) return;

    _syncStateController.add(SyncState.syncing);
    _syncProgressController.add(0.0);

    try {
      // Create folder structure
      await _createDriveFolderStructure();

      // Sync data files
      await _syncDataFiles();
      _syncProgressController.add(0.5);

      // Sync media files
      await _syncMediaFiles();
      _syncProgressController.add(1.0);

      _syncStateController.add(SyncState.idle);
    } catch (e) {
      debugPrint('GoogleDriveService: Sync to drive error: $e');
      _syncStateController.add(SyncState.error);
    }
  }

  /// Sync from Google Drive to local
  Future<void> syncFromDrive() async {
    if (!isSignedIn || _driveApi == null) return;

    _syncStateController.add(SyncState.syncing);
    _syncProgressController.add(0.0);

    try {
      // Download and merge data files
      await _downloadDataFiles();
      _syncProgressController.add(0.5);

      // Download media files
      await _downloadMediaFiles();
      _syncProgressController.add(1.0);

      _syncStateController.add(SyncState.idle);
    } catch (e) {
      debugPrint('GoogleDriveService: Sync from drive error: $e');
      _syncStateController.add(SyncState.error);
    }
  }

  /// Create Drive folder structure mirroring local
  Future<void> _createDriveFolderStructure() async {
    if (_driveApi == null || _appFolderDriveId == null) return;

    final folders = [
      'data',
      'media',
      'media/images',
      'media/videos',
      'backup',
      'exports',
    ];

    for (final folderPath in folders) {
      final parts = folderPath.split('/');
      String parentId = _appFolderDriveId!;

      for (final part in parts) {
        final existingId = await _findFileId(part, parentId);
        
        if (existingId != null) {
          parentId = existingId;
        } else {
          final folder = drive.File()
            ..name = part
            ..mimeType = 'application/vnd.google-apps.folder'
            ..parents = [parentId];

          final created = await _driveApi!.files.create(folder);
          parentId = created.id!;
        }
      }
    }
  }

  /// Sync data files with conflict resolution
  Future<void> _syncDataFiles() async {
    final storage = StorageService.instance;

    final dataFiles = [
      'masjid.json',
      'data_qariah.csv',
      'pengumuman.txt',
      'kuliah.json',
      'ajk.json',
      'khairat.json',
      'admin_log.json',
      'settings.json',
    ];

    final dataFolderId = await _findFileId('data', _appFolderDriveId!);
    if (dataFolderId == null) return;

    for (final fileName in dataFiles) {
      try {
        final localContent = await storage.readTextFile(
          storage.basePath.isEmpty ? fileName : '${storage.basePath}/$fileName'
        );
        
        if (localContent != null) {
          await uploadFile(
            fileName: fileName,
            content: Uint8List.fromList(utf8.encode(localContent)),
            folderId: dataFolderId,
            mimeType: 'application/json',
            metadata: {
              'lastModified': DateTime.now().toIso8601String(),
              'deviceId': 'local',
            },
          );
        }
      } catch (e) {
        debugPrint('GoogleDriveService: Sync file $fileName error: $e');
      }
    }
  }

  /// Sync media files intelligently
  Future<void> _syncMediaFiles() async {
    // Implementation for media sync with compression and chunking
    // This is a placeholder for the complex media sync logic
  }

  /// Download data files from Drive
  Future<void> _downloadDataFiles() async {
    final storage = StorageService.instance;

    final dataFolderId = await _findFileId('data', _appFolderDriveId!);
    if (dataFolderId == null) return;

    final files = await listFiles(folderId: dataFolderId);
    
    for (final file in files) {
      if (file.id == null || file.name == null) continue;
      
      try {
        final content = await downloadFile(file.id!);
        if (content != null) {
          final text = utf8.decode(content);
          
          // Apply conflict resolution
          await _resolveConflictAndSave(file.name!, text, file.properties);
        }
      } catch (e) {
        debugPrint('GoogleDriveService: Download file ${file.name} error: $e');
      }
    }
  }

  /// Download media files from Drive
  Future<void> _downloadMediaFiles() async {
    // Implementation for media download with progressive loading
  }

  /// Resolve conflicts between local and cloud data
  Future<void> _resolveConflictAndSave(
    String fileName,
    String cloudContent,
    Map<String, String?>? metadata,
  ) async {
    final storage = StorageService.instance;

    final localPath = storage.basePath.isEmpty ? fileName : '${storage.basePath}/$fileName';
    final localContent = await storage.readTextFile(localPath);
    
    if (localContent == null) {
      // No local file, save cloud version
      await storage.writeTextFile(localPath, cloudContent);
      return;
    }

    // Apply conflict resolution strategy
    String resolvedContent;
    
    switch (_conflictStrategy) {
      case ConflictResolutionStrategy.lastWriteWins:
        // Compare timestamps if available
        resolvedContent = cloudContent; // Simplified for now
        break;
        
      case ConflictResolutionStrategy.merge:
        resolvedContent = await _mergeContents(fileName, localContent, cloudContent);
        break;
        
      case ConflictResolutionStrategy.localFirst:
        resolvedContent = localContent;
        break;
        
      case ConflictResolutionStrategy.cloudFirst:
        resolvedContent = cloudContent;
        break;
    }
    
    await storage.writeTextFile(localPath, resolvedContent);
  }

  /// Merge contents intelligently based on file type
  Future<String> _mergeContents(String fileName, String local, String cloud) async {
    // Implement intelligent merging based on file type
    // For now, return cloud version
    return cloud;
  }

  /// Queue operation for offline execution
  void _queueOperation(SyncOperation operation) {
    _syncQueue.add(operation);
    _syncQueueBox.add(operation.toMap());
  }

  /// Process sync queue
  Future<void> _processSyncQueue() async {
    if (_syncQueue.isEmpty || !isSignedIn) return;

    final operations = List<SyncOperation>.from(_syncQueue);
    _syncQueue.clear();
    await _syncQueueBox.clear();

    for (final operation in operations) {
      try {
        switch (operation.type) {
          case OperationType.upload:
            if (operation.content != null && operation.fileName != null) {
              await uploadFile(
                fileName: operation.fileName!,
                content: operation.content!,
                metadata: operation.metadata,
              );
            }
            break;
            
          case OperationType.delete:
            if (operation.fileId != null) {
              await deleteFile(operation.fileId!);
            }
            break;
            
          case OperationType.download:
            // Handle download operations
            break;
        }
      } catch (e) {
        // Re-queue failed operation
        _queueOperation(operation);
      }
    }
  }

  /// Trigger full synchronization
  void _triggerFullSync() {
    Future.delayed(const Duration(seconds: 2), () async {
      await syncToDrive();
      await syncFromDrive();
    });
  }

  /// Get sync statistics
  Map<String, dynamic> getSyncStatistics() {
    return {
      'isSignedIn': isSignedIn,
      'userEmail': userEmail,
      'syncState': currentSyncState.toString(),
      'queuedOperations': _syncQueue.length,
      'lastSync': DateTime.now(), // Should track actual last sync
    };
  }

  /// Dispose resources
  void dispose() {
    _syncTimer?.cancel();
    _syncStateController.close();
    _syncProgressController.close();
    _syncQueueBox.close();
  }
}

/// Google Auth Client for API access
class GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  GoogleAuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _client.send(request..headers.addAll(_headers));
  }
}

/// Sync operation model
class SyncOperation {
  final OperationType type;
  final String? fileName;
  final String? fileId;
  final Uint8List? content;
  final Map<String, String>? metadata;
  final DateTime timestamp;

  SyncOperation({
    required this.type,
    this.fileName,
    this.fileId,
    this.content,
    this.metadata,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
    'type': type.index,
    'fileName': fileName,
    'fileId': fileId,
    'content': content?.toList(),
    'metadata': metadata,
    'timestamp': timestamp.toIso8601String(),
  };

  factory SyncOperation.fromMap(Map map) => SyncOperation(
    type: OperationType.values[map['type'] as int],
    fileName: map['fileName'] as String?,
    fileId: map['fileId'] as String?,
    content: map['content'] != null 
        ? Uint8List.fromList((map['content'] as List).cast<int>())
        : null,
    metadata: (map['metadata'] as Map?)?.cast<String, String>(),
    timestamp: DateTime.parse(map['timestamp'] as String),
  );
}

/// Operation types
enum OperationType { upload, download, delete }

/// Sync states
enum SyncState { 
  idle, 
  authenticating,
  syncing, 
  uploading, 
  downloading, 
  error 
}

/// Conflict resolution strategies
enum ConflictResolutionStrategy {
  lastWriteWins,
  merge,
  localFirst,
  cloudFirst,
}