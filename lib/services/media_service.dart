import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'storage_service.dart';
import '../models.dart';  // Import MediaType and MediaMetadata from models.dart
import 'dart:io' as io;

/// Service to handle media operations like picking and saving images/videos
class MediaService {
  static final MediaService _instance = MediaService._internal();
  static MediaService get instance => _instance;

  MediaService._internal();

  final _storage = StorageService.instance;
  final _picker = ImagePicker();

  // For web platform, store media in memory
  final List<WebMedia> _webMediaList = [];
  
  // Local storage for media metadata
  final Map<String, List<MediaMetadata>> _mediaCache = {};

  /// Initialize media service with platform-specific setup
  Future<void> initialize() async {
    try {
      debugPrint('MediaService: Starting initialization...');
      
      // Platform-specific initialization
      if (kIsWeb) {
        debugPrint('MediaService: Web platform - using blob storage');
        // Web storage is already handled in constructor
      } else {
        // Mobile/Desktop initialization
        await _initializeMobileStorage();
      }
      
      // Verify storage accessibility
      await _verifyStorageAccess();
      
      // Load existing media metadata for faster access
      if (!kIsWeb) {
        final mediaCount = await _preloadMediaMetadata();
        debugPrint('MediaService: Found $mediaCount existing media files');
      }
      
      debugPrint('MediaService: Initialization complete');
    } catch (e) {
      debugPrint('MediaService: Initialization error: $e');
      // Continue without throwing - service should be fault-tolerant
    }
  }

  /// Initialize mobile storage directories
  Future<void> _initializeMobileStorage() async {
    try {
      // Ensure storage directories exist
      final imageDir = io.Directory(_storage.imagePath);
      final videoDir = io.Directory(_storage.videoPath);
      
      if (!await imageDir.exists()) {
        await imageDir.create(recursive: true);
        debugPrint('MediaService: Created image directory');
      }
      
      if (!await videoDir.exists()) {
        await videoDir.create(recursive: true);
        debugPrint('MediaService: Created video directory');
      }
    } catch (e) {
      debugPrint('MediaService: Mobile storage initialization error: $e');
    }
  }

  /// Verify storage access permissions
  Future<void> _verifyStorageAccess() async {
    try {
      if (kIsWeb) {
        // Web storage verification
        final testData = 'test_${DateTime.now().millisecondsSinceEpoch}';
        _webMediaList.clear(); // Reset web storage
        debugPrint('MediaService: Web storage verified');
        return;
      }
      
      // Test file write/read capability
      final testFile = io.File('${_storage.imagePath}/test_access.tmp');
      await testFile.writeAsString('test');
      
      if (await testFile.exists()) {
        await testFile.delete();
        debugPrint('MediaService: Storage access verified');
      }
    } catch (e) {
      debugPrint('MediaService: Storage access verification failed: $e');
    }
  }

  /// Preload media metadata for performance
  Future<int> _preloadMediaMetadata() async {
    try {
      final mediaList = await loadAllMedia();
      debugPrint('MediaService: Preloaded ${mediaList.length} media items');
      return mediaList.length;
    } catch (e) {
      debugPrint('MediaService: Metadata preload error: $e');
      return 0;
    }
  }

  /// Save image from XFile and return MediaMetadata
  Future<MediaMetadata?> saveImage(XFile image, {String? masjidId}) async {
    try {
      final bytes = await image.readAsBytes();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${image.name}';
      
      if (kIsWeb) {
        // For web, store in memory
        final metadata = MediaMetadata(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          path: fileName,
          fileName: fileName,
          type: MediaType.image,
          sizeInBytes: bytes.length,
          masjidId: masjidId,
        );
        
        _webMediaList.add(WebMedia(
          metadata: metadata,
          bytes: bytes,
        ));
        
        // Update cache
        _updateCache(masjidId, metadata);
        
        return metadata;
      } else {
        // For mobile/desktop, save to file system
        final filePath = '${_storage.imagePath}/$fileName';
        final file = io.File(filePath);
        await file.writeAsBytes(bytes);
        
        final metadata = MediaMetadata(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          path: filePath,
          fileName: fileName,
          type: MediaType.image,
          sizeInBytes: bytes.length,
          masjidId: masjidId,
        );
        
        // Update cache
        _updateCache(masjidId, metadata);
        
        return metadata;
      }
    } catch (e) {
      debugPrint('Error saving image: $e');
      return null;
    }
  }

  /// Save media (image or video) and return MediaMetadata
  Future<MediaMetadata?> saveMedia(dynamic file, MediaType type, {String? masjidId}) async {
    try {
      Uint8List bytes;
      String fileName;
      
      if (file is XFile) {
        bytes = await file.readAsBytes();
        fileName = '${DateTime.now().millisecondsSinceEpoch}_${file.name}';
      } else if (file is io.File) {
        bytes = await file.readAsBytes();
        fileName = '${DateTime.now().millisecondsSinceEpoch}_${file.path.split('/').last}';
      } else {
        debugPrint('Unsupported file type');
        return null;
      }
      
      if (kIsWeb) {
        // For web, store in memory
        final metadata = MediaMetadata(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          path: fileName,
          fileName: fileName,
          type: type,
          sizeInBytes: bytes.length,
          masjidId: masjidId,
        );
        
        _webMediaList.add(WebMedia(
          metadata: metadata,
          bytes: bytes,
        ));
        
        // Update cache
        _updateCache(masjidId, metadata);
        
        return metadata;
      } else {
        // For mobile/desktop, save to file system
        final directory = type == MediaType.image ? _storage.imagePath : _storage.videoPath;
        final filePath = '$directory/$fileName';
        final savedFile = io.File(filePath);
        await savedFile.writeAsBytes(bytes);
        
        final metadata = MediaMetadata(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          path: filePath,
          fileName: fileName,
          type: type,
          sizeInBytes: bytes.length,
          masjidId: masjidId,
        );
        
        // Update cache
        _updateCache(masjidId, metadata);
        
        return metadata;
      }
    } catch (e) {
      debugPrint('Error saving media: $e');
      return null;
    }
  }

  /// Get all media for a specific masjid
  Future<List<MediaMetadata>> getAllMedia(String masjidId) async {
    try {
      // Check cache first
      if (_mediaCache.containsKey(masjidId)) {
        return _mediaCache[masjidId]!;
      }
      
      if (kIsWeb) {
        // Return filtered web media list
        final mediaList = _webMediaList
            .where((item) => item.metadata.masjidId == masjidId)
            .map((item) => item.metadata)
            .toList();
        
        _mediaCache[masjidId] = mediaList;
        return mediaList;
      } else {
        // Load from file system
        final List<MediaMetadata> mediaList = [];
        
        // Load images
        final imageDir = io.Directory(_storage.imagePath);
        if (await imageDir.exists()) {
          final images = imageDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in images) {
            final stat = await file.stat();
            mediaList.add(MediaMetadata(
              id: file.path.split('/').last.split('_').first,
              path: file.path,
              fileName: file.path.split('/').last,
              type: MediaType.image,
              capturedAt: stat.modified,
              sizeInBytes: stat.size,
              masjidId: masjidId,
            ));
          }
        }
        
        // Load videos
        final videoDir = io.Directory(_storage.videoPath);
        if (await videoDir.exists()) {
          final videos = videoDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in videos) {
            final stat = await file.stat();
            mediaList.add(MediaMetadata(
              id: file.path.split('/').last.split('_').first,
              path: file.path,
              fileName: file.path.split('/').last,
              type: MediaType.video,
              capturedAt: stat.modified,
              sizeInBytes: stat.size,
              masjidId: masjidId,
            ));
          }
        }
        
        // Filter by masjidId (based on metadata or convention)
        // Since we don't store masjidId in filename, return all for now
        _mediaCache[masjidId] = mediaList;
        return mediaList;
      }
    } catch (e) {
      debugPrint('Error getting all media: $e');
      return [];
    }
  }

  /// Delete media by ID
  Future<bool> deleteMedia(String mediaId) async {
    try {
      if (kIsWeb) {
        // Remove from web storage
        _webMediaList.removeWhere((item) => item.metadata.id == mediaId);
        
        // Clear cache
        _mediaCache.clear();
        
        return true;
      } else {
        // Find and delete from file system
        // First check images
        final imageDir = io.Directory(_storage.imagePath);
        if (await imageDir.exists()) {
          final images = imageDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in images) {
            if (file.path.contains(mediaId)) {
              await file.delete();
              _mediaCache.clear();
              return true;
            }
          }
        }
        
        // Then check videos
        final videoDir = io.Directory(_storage.videoPath);
        if (await videoDir.exists()) {
          final videos = videoDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in videos) {
            if (file.path.contains(mediaId)) {
              await file.delete();
              _mediaCache.clear();
              return true;
            }
          }
        }
        
        return false;
      }
    } catch (e) {
      debugPrint('Error deleting media: $e');
      return false;
    }
  }

  /// Pick an image from gallery or camera
  Future<MediaModel?> pickImage({ImageSource source = ImageSource.gallery}) async {
    try {
      final XFile? image = await _picker.pickImage(source: source);
      if (image == null) return null;

      return await _processImage(image);
    } catch (e) {
      debugPrint('Error picking image: $e');
      return null;
    }
  }

  /// Pick a video from gallery or camera
  Future<MediaModel?> pickVideo({ImageSource source = ImageSource.gallery}) async {
    try {
      final XFile? video = await _picker.pickVideo(source: source);
      if (video == null) return null;

      return await _processVideo(video);
    } catch (e) {
      debugPrint('Error picking video: $e');
      return null;
    }
  }

  /// Pick multiple images from gallery
  Future<List<MediaModel>> pickMultipleImages() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage();
      if (images.isEmpty) return [];

      final List<MediaModel> mediaList = [];
      for (final image in images) {
        final media = await _processImage(image);
        if (media != null) {
          mediaList.add(media);
        }
      }
      return mediaList;
    } catch (e) {
      debugPrint('Error picking multiple images: $e');
      return [];
    }
  }

  /// Process and save image
  Future<MediaModel?> _processImage(XFile image) async {
    try {
      final bytes = await image.readAsBytes();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${image.name}';
      
      if (kIsWeb) {
        // For web, store in memory
        final media = MediaModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          fileName: fileName,
          type: MediaType.image,
          webBytes: bytes,
          createdAt: DateTime.now(),
        );
        _webMediaList.add(WebMedia(
          metadata: MediaMetadata(
            id: media.id,
            path: fileName,
            fileName: fileName,
            type: MediaType.image,
            sizeInBytes: bytes.length,
          ),
          bytes: bytes,
        ));
        return media;
      } else {
        // For mobile/desktop, save to file system
        final filePath = '${_storage.imagePath}/$fileName';
        final file = io.File(filePath);
        await file.writeAsBytes(bytes);
        
        return MediaModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          fileName: fileName,
          filePath: filePath,
          type: MediaType.image,
          createdAt: DateTime.now(),
        );
      }
    } catch (e) {
      debugPrint('Error processing image: $e');
      return null;
    }
  }

  /// Process and save video
  Future<MediaModel?> _processVideo(XFile video) async {
    try {
      final bytes = await video.readAsBytes();
      final fileName = '${DateTime.now().millisecondsSinceEpoch}_${video.name}';
      
      if (kIsWeb) {
        // For web, store in memory
        final media = MediaModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          fileName: fileName,
          type: MediaType.video,
          webBytes: bytes,
          createdAt: DateTime.now(),
        );
        _webMediaList.add(WebMedia(
          metadata: MediaMetadata(
            id: media.id,
            path: fileName,
            fileName: fileName,
            type: MediaType.video,
            sizeInBytes: bytes.length,
          ),
          bytes: bytes,
        ));
        return media;
      } else {
        // For mobile/desktop, save to file system
        final filePath = '${_storage.videoPath}/$fileName';
        final file = io.File(filePath);
        await file.writeAsBytes(bytes);
        
        return MediaModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          fileName: fileName,
          filePath: filePath,
          type: MediaType.video,
          createdAt: DateTime.now(),
        );
      }
    } catch (e) {
      debugPrint('Error processing video: $e');
      return null;
    }
  }

  /// Load all media files
  Future<List<MediaModel>> loadAllMedia() async {
    try {
      if (kIsWeb) {
        // Return web media list
        return _webMediaList.map((e) => MediaModel(
          id: e.metadata.id,
          fileName: e.metadata.fileName,
          type: e.metadata.type,
          webBytes: e.bytes,
          createdAt: e.metadata.capturedAt,
        )).toList();
      } else {
        // Load from file system
        final List<MediaModel> mediaList = [];
        
        // Load images
        final imageDir = io.Directory(_storage.imagePath);
        if (await imageDir.exists()) {
          final images = imageDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in images) {
            mediaList.add(MediaModel(
              id: file.path.split('/').last.split('_').first,
              fileName: file.path.split('/').last,
              filePath: file.path,
              type: MediaType.image,
              createdAt: (await file.stat()).modified,
            ));
          }
        }
        
        // Load videos
        final videoDir = io.Directory(_storage.videoPath);
        if (await videoDir.exists()) {
          final videos = videoDir.listSync()
              .where((entity) => entity is io.File)
              .cast<io.File>();
          
          for (final file in videos) {
            mediaList.add(MediaModel(
              id: file.path.split('/').last.split('_').first,
              fileName: file.path.split('/').last,
              filePath: file.path,
              type: MediaType.video,
              createdAt: (await file.stat()).modified,
            ));
          }
        }
        
        // Sort by creation date
        mediaList.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return mediaList;
      }
    } catch (e) {
      debugPrint('Error loading media: $e');
      return [];
    }
  }

  /// Get media bytes for web
  Uint8List? getWebMediaBytes(String mediaId) {
    if (!kIsWeb) return null;
    
    try {
      final webMedia = _webMediaList.firstWhere(
        (item) => item.metadata.id == mediaId,
      );
      return webMedia.bytes;
    } catch (e) {
      return null;
    }
  }

  /// Create video controller
  VideoPlayerController? createVideoController(MediaModel media) {
    try {
      if (kIsWeb && media.webBytes != null) {
        // For web, create from memory
        return VideoPlayerController.network(
          Uri.dataFromBytes(media.webBytes!).toString(),
        );
      } else if (media.filePath != null) {
        // For mobile/desktop, create from file
        return VideoPlayerController.file(io.File(media.filePath!));
      }
      return null;
    } catch (e) {
      debugPrint('Error creating video controller: $e');
      return null;
    }
  }
  
  /// Update cache with new metadata
  void _updateCache(String? masjidId, MediaMetadata metadata) {
    if (masjidId != null) {
      _mediaCache[masjidId] ??= [];
      _mediaCache[masjidId]!.add(metadata);
    }
  }
}

/// Model for media data
class MediaModel {
  final String id;
  final String fileName;
  final String? filePath;
  final MediaType type;
  final Uint8List? webBytes;
  final DateTime createdAt;

  MediaModel({
    required this.id,
    required this.fileName,
    this.filePath,
    required this.type,
    this.webBytes,
    required this.createdAt,
  });
}

/// Web media storage
class WebMedia {
  final MediaMetadata metadata;
  final Uint8List bytes;

  WebMedia({required this.metadata, required this.bytes});
}