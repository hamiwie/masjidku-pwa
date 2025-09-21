import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart' as picker;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart' as share;
import '../models.dart';
import '../services/media_service.dart';
import '../services/masjid_service.dart';
import 'package:intl/intl.dart';

// Platform-specific imports
import 'dart:io' show File;

class GaleriScreen extends StatefulWidget {
  const GaleriScreen({Key? key}) : super(key: key);

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> with SingleTickerProviderStateMixin {
  final MediaService _mediaService = MediaService.instance;
  final MasjidService _masjidService = MasjidService.instance;
  final ImagePicker _imagePicker = ImagePicker();
  
  late TabController _tabController;
  List<MediaMetadata> _images = [];
  List<MediaMetadata> _videos = [];
  Masjid? _currentMasjid;
  bool _isLoading = true;
  bool _isAdmin = false;
  bool _isSelectionMode = false;
  final Set<String> _selectedItems = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    _currentMasjid = await _masjidService.getCurrentMasjid();
    _isAdmin = await _masjidService.isCurrentUserAdmin();
    
    if (_currentMasjid != null) {
      final allMedia = await _mediaService.getAllMedia(_currentMasjid!.id);
      
      _images = allMedia
          .where((m) => m.type == MediaType.image)
          .toList()
        ..sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
      
      _videos = allMedia
          .where((m) => m.type == MediaType.video)
          .toList()
        ..sort((a, b) => b.capturedAt.compareTo(a.capturedAt));
    }
    
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isSelectionMode 
            ? '${_selectedItems.length} dipilih' 
            : 'Galeri'),
        elevation: 2,
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: _exitSelectionMode,
              )
            : null,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Gambar', icon: Icon(Icons.photo)),
            Tab(text: 'Video', icon: Icon(Icons.videocam)),
          ],
        ),
        actions: [
          if (_isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all),
              onPressed: _selectAll,
              tooltip: 'Pilih Semua',
            ),
            IconButton(
              icon: const Icon(Icons.share),
              onPressed: _selectedItems.isEmpty ? null : _shareSelected,
              tooltip: 'Kongsi',
            ),
            if (_isAdmin)
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: _selectedItems.isEmpty ? null : _deleteSelected,
                tooltip: 'Padam',
              ),
          ] else ...[
            if (_isAdmin)
              IconButton(
                icon: const Icon(Icons.add_photo_alternate),
                onPressed: _showUploadOptions,
                tooltip: 'Muat Naik',
              ),
          ],
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildMediaGrid(_images),
                _buildMediaGrid(_videos),
              ],
            ),
    );
  }

  Widget _buildMediaGrid(List<MediaMetadata> mediaList) {
    if (mediaList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _tabController.index == 0 ? Icons.photo : Icons.videocam,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              _tabController.index == 0 
                  ? 'Tiada gambar'
                  : 'Tiada video',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            if (_isAdmin) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _showUploadOptions,
                icon: const Icon(Icons.upload),
                label: Text(
                  _tabController.index == 0 
                      ? 'Muat Naik Gambar'
                      : 'Muat Naik Video',
                ),
              ),
            ],
          ],
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 4,
        mainAxisSpacing: 4,
      ),
      itemCount: mediaList.length,
      itemBuilder: (context, index) {
        final media = mediaList[index];
        final isSelected = _selectedItems.contains(media.id);
        
        return GestureDetector(
          onTap: () {
            if (_isSelectionMode) {
              setState(() {
                if (isSelected) {
                  _selectedItems.remove(media.id);
                  if (_selectedItems.isEmpty) {
                    _isSelectionMode = false;
                  }
                } else {
                  _selectedItems.add(media.id);
                }
              });
            } else {
              _viewMedia(media);
            }
          },
          onLongPress: () {
            if (!_isSelectionMode) {
              setState(() {
                _isSelectionMode = true;
                _selectedItems.add(media.id);
              });
            }
          },
          child: Stack(
            fit: StackFit.expand,
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey[200],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: media.type == MediaType.image
                      ? _buildMediaImage(media)
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            Container(
                              color: Colors.black,
                              child: const Center(
                                child: Icon(
                                  Icons.play_circle_outline,
                                  size: 48,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 4,
                              left: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'VIDEO',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              
              // Selection overlay
              if (_isSelectionMode)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: isSelected
                          ? Colors.blue.withOpacity(0.3)
                          : Colors.transparent,
                    ),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? Colors.blue : Colors.white,
                            border: Border.all(
                              color: isSelected ? Colors.blue : Colors.grey,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.check,
                            size: 16,
                            color: isSelected ? Colors.white : Colors.transparent,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              
              // Admin badge
              if (_isAdmin && !_isSelectionMode)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      media.formattedSize,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMediaImage(MediaMetadata media) {
    if (kIsWeb) {
      // Web doesn't have local file access
      return const Center(
        child: Icon(Icons.broken_image, size: 40),
      );
    } else {
      // Mobile platform - use actual dart:io File
      return Image.file(
        File(media.path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return const Center(
            child: Icon(Icons.broken_image, size: 40),
          );
        },
      );
    }
  }

  Future<void> _showUploadOptions() async {
    final isImageTab = _tabController.index == 0;
    
    await showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: Text(isImageTab ? 'Ambil Gambar' : 'Rakam Video'),
              onTap: () {
                Navigator.pop(context);
                _captureMedia(isImageTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: Text(isImageTab ? 'Pilih dari Galeri' : 'Pilih Video'),
              onTap: () {
                Navigator.pop(context);
                _pickFromGallery(isImageTab);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder_open),
              title: const Text('Pilih dari Fail'),
              onTap: () {
                Navigator.pop(context);
                _pickFromFiles(isImageTab);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _captureMedia(bool isImage) async {
    try {
      if (isImage) {
        final XFile? photo = await _imagePicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 85,
        );
        
        if (photo != null) {
          await _saveMedia(photo.path, MediaType.image);
        }
      } else {
        final XFile? video = await _imagePicker.pickVideo(
          source: ImageSource.camera,
          maxDuration: const Duration(minutes: 10),
        );
        
        if (video != null) {
          await _saveMedia(video.path, MediaType.video);
        }
      }
    } catch (e) {
      _showSnackBar('Gagal merakam media: $e', isError: true);
    }
  }

  Future<void> _pickFromGallery(bool isImage) async {
    try {
      if (isImage) {
        final List<XFile> images = await _imagePicker.pickMultiImage(
          imageQuality: 85,
        );
        
        for (final image in images) {
          await _saveMedia(image.path, MediaType.image);
        }
      } else {
        final XFile? video = await _imagePicker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 10),
        );
        
        if (video != null) {
          await _saveMedia(video.path, MediaType.video);
        }
      }
    } catch (e) {
      _showSnackBar('Gagal memilih media: $e', isError: true);
    }
  }

  Future<void> _pickFromFiles(bool isImage) async {
    try {
      final result = await picker.FilePicker.platform.pickFiles(
        type: picker.FileType.custom,
        allowedExtensions: isImage
            ? ['jpg', 'jpeg', 'png', 'gif', 'webp']
            : ['mp4', 'mov', 'avi', 'mkv', '3gp'],
        allowMultiple: true,
      );
      
      if (result != null) {
        for (final file in result.files) {
          if (file.path != null) {
            await _saveMedia(
              file.path!,
              isImage ? MediaType.image : MediaType.video,
            );
          }
        }
      }
    } catch (e) {
      _showSnackBar('Gagal memilih fail: $e', isError: true);
    }
  }

  Future<void> _saveMedia(String path, MediaType type) async {
    try {
      if (kIsWeb) {
        _showSnackBar('Upload media pada platform web dalam pembangunan');
        return;
      }
      
      // Import dart:io File only when not on web
      final file = File(path);
      final metadata = await _mediaService.saveMedia(
        file as dynamic, // Type erasure for cross-platform compatibility
        type,
        masjidId: _currentMasjid!.id,
      );
      
      if (metadata != null) {
        setState(() {
          if (type == MediaType.image) {
            _images.insert(0, metadata);
          } else {
            _videos.insert(0, metadata);
          }
        });
        
        _showSnackBar('Media telah dimuat naik');
      }
    } catch (e) {
      _showSnackBar('Gagal menyimpan media: $e', isError: true);
    }
  }

  void _viewMedia(MediaMetadata media) {
    if (media.type == MediaType.image) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => _ImageViewerScreen(
            media: media,
            onDelete: _isAdmin
                ? () async {
                    await _deleteMedia(media);
                    Navigator.pop(context);
                  }
                : null,
          ),
        ),
      );
    } else {
      // TODO: Implement video player
      _showSnackBar('Pemain video dalam pembangunan');
    }
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedItems.clear();
    });
  }

  void _selectAll() {
    setState(() {
      _selectedItems.clear();
      final currentList = _tabController.index == 0 ? _images : _videos;
      _selectedItems.addAll(currentList.map((m) => m.id));
    });
  }

  Future<void> _shareSelected() async {
    final selectedMedia = (_tabController.index == 0 ? _images : _videos)
        .where((m) => _selectedItems.contains(m.id))
        .toList();
    
    if (selectedMedia.isEmpty) return;
    
    if (kIsWeb) {
      _showSnackBar('Kongsi media pada platform web dalam pembangunan');
      return;
    }
    
    final paths = selectedMedia.map((m) => m.path).toList();
    
    try {
      await share.Share.shareXFiles(
        paths.map((p) => share.XFile(p)).toList(),
        text: 'Media dari ${_currentMasjid?.name ?? "Masjid"}',
      );
    } catch (e) {
      _showSnackBar('Gagal berkongsi media', isError: true);
    }
  }

  Future<void> _deleteSelected() async {
    final selectedMedia = (_tabController.index == 0 ? _images : _videos)
        .where((m) => _selectedItems.contains(m.id))
        .toList();
    
    if (selectedMedia.isEmpty) return;
    
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Padam Media?'),
        content: Text('Adakah anda pasti untuk memadam ${selectedMedia.length} item?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Padam'),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      for (final media in selectedMedia) {
        await _deleteMedia(media);
      }
      
      _exitSelectionMode();
      _showSnackBar('${selectedMedia.length} item telah dipadam');
    }
  }

  Future<void> _deleteMedia(MediaMetadata media) async {
    await _mediaService.deleteMedia(media.id);
    
    setState(() {
      if (media.type == MediaType.image) {
        _images.removeWhere((m) => m.id == media.id);
      } else {
        _videos.removeWhere((m) => m.id == media.id);
      }
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
}

// Image viewer screen
class _ImageViewerScreen extends StatelessWidget {
  final MediaMetadata media;
  final VoidCallback? onDelete;

  const _ImageViewerScreen({
    Key? key,
    required this.media,
    this.onDelete,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(
          DateFormat('dd/MM/yyyy HH:mm').format(media.capturedAt),
          style: const TextStyle(color: Colors.white),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () async {
              if (kIsWeb) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Kongsi pada platform web dalam pembangunan'),
                  ),
                );
                return;
              }
              await share.Share.shareXFiles([share.XFile(media.path)]);
            },
          ),
          if (onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Padam Gambar?'),
                    content: const Text('Adakah anda pasti untuk memadam gambar ini?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Batal'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        child: const Text('Padam'),
                      ),
                    ],
                  ),
                );
                
                if (confirm == true) {
                  onDelete!();
                }
              },
            ),
        ],
      ),
      body: InteractiveViewer(
        child: Center(
          child: kIsWeb
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.image_not_supported, size: 64, color: Colors.white),
                    SizedBox(height: 16),
                    Text(
                      'Paparan gambar tidak disokong pada web',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                )
              : Image.file(
                  File(media.path),
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.broken_image, size: 64, color: Colors.white),
                          SizedBox(height: 16),
                          Text(
                            'Gagal memuatkan gambar',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}