import 'package:flutter/material.dart';
import '../models.dart';
import '../services/pengumuman_service.dart';
import '../services/whatsapp_service.dart';
import '../services/masjid_service.dart';
import 'package:intl/intl.dart';

/// Meta-analytical announcement interface implementing sophisticated temporal
/// communication paradigms with multi-dimensional broadcasting strategies
class PengumumanScreen extends StatefulWidget {
  const PengumumanScreen({Key? key}) : super(key: key);

  @override
  State<PengumumanScreen> createState() => _PengumumanScreenState();
}

class _PengumumanScreenState extends State<PengumumanScreen> {
  final PengumumanService _pengumumanService = PengumumanService.instance;
  final WhatsAppService _whatsappService = WhatsAppService.instance;
  final MasjidService _masjidService = MasjidService.instance;
  
  // Strategic state architecture
  bool _isLoading = true;
  bool _isAdmin = false;
  Masjid? _currentMasjid;
  
  // Form controllers with validation framework
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  DateTime? _selectedExpiry;
  bool _isPinned = false;

  @override
  void initState() {
    super.initState();
    _initializeData();
  }

  /// Strategic data initialization
  Future<void> _initializeData() async {
    setState(() => _isLoading = true);
    
    await _pengumumanService.initialize();
    _currentMasjid = await _masjidService.getCurrentMasjid();
    _isAdmin = await _masjidService.isCurrentUserAdmin();
    
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengumuman Masjid'),
        elevation: 2,
        actions: [
          // Strategic action orchestration
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: _shareAllAnnouncements,
            tooltip: 'Kongsi Semua',
          ),
          if (_isAdmin) ...[
            PopupMenuButton<String>(
              onSelected: _handleMenuAction,
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'statistics',
                  child: ListTile(
                    leading: Icon(Icons.analytics),
                    title: Text('Statistik'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'export',
                  child: ListTile(
                    leading: Icon(Icons.upload_file),
                    title: Text('Eksport'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'import',
                  child: ListTile(
                    leading: Icon(Icons.download),
                    title: Text('Import'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: _buildBody(),
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _showAddAnnouncementDialog,
              icon: const Icon(Icons.add_alert),
              label: const Text('Tambah Pengumuman'),
            )
          : null,
    );
  }

  /// Strategic body architecture
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final announcements = _pengumumanService.activeAnnouncements;

    if (announcements.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: _isAdmin ? 80 : 16,
      ),
      itemCount: announcements.length,
      itemBuilder: (context, index) {
        final announcement = announcements[index];
        return _buildAnnouncementCard(announcement);
      },
    );
  }

  /// Empty state with actionable guidance
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.campaign_outlined,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'Tiada pengumuman aktif',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _isAdmin 
                ? 'Tekan butang + untuk menambah'
                : 'Pengumuman akan dipaparkan di sini',
            style: TextStyle(color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  /// Sophisticated announcement card rendering
  Widget _buildAnnouncementCard(Announcement announcement) {
    final isExpiringSoon = announcement.expiresAt != null &&
        announcement.expiresAt!.difference(DateTime.now()).inDays <= 3;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: announcement.isPinned ? 4 : 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with temporal indicators
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: announcement.isPinned
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                if (announcement.isPinned)
                  const Icon(Icons.push_pin, size: 20),
                if (announcement.isPinned)
                  const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    announcement.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (_isAdmin)
                  PopupMenuButton<String>(
                    onSelected: (value) => _handleAnnouncementAction(
                      value,
                      announcement,
                    ),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'pin',
                        child: ListTile(
                          leading: Icon(
                            announcement.isPinned
                                ? Icons.push_pin_outlined
                                : Icons.push_pin,
                          ),
                          title: Text(
                            announcement.isPinned ? 'Nyahpin' : 'Pin',
                          ),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: ListTile(
                          leading: Icon(Icons.edit),
                          title: Text('Edit'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: ListTile(
                          leading: Icon(Icons.delete, color: Colors.red),
                          title: Text('Padam', style: TextStyle(color: Colors.red)),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          
          // Content
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  announcement.content,
                  style: const TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                
                // Metadata row
                Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 16,
                      color: Colors.grey[600],
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDate(announcement.createdAt),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                    if (announcement.expiresAt != null) ...[
                      const SizedBox(width: 16),
                      Icon(
                        Icons.event_busy,
                        size: 16,
                        color: isExpiringSoon ? Colors.orange : Colors.grey[600],
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Tamat: ${_formatDate(announcement.expiresAt!)}',
                        style: TextStyle(
                          fontSize: 14,
                          color: isExpiringSoon ? Colors.orange : Colors.grey[600],
                        ),
                      ),
                    ],
                  ],
                ),
                
                const SizedBox(height: 12),
                
                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _shareAnnouncement(announcement),
                      icon: const Icon(Icons.share, size: 20),
                      label: const Text('Kongsi'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => _sendViaWhatsApp(announcement),
                      icon: const Icon(Icons.send, size: 20),
                      label: const Text('WhatsApp'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Handle announcement actions
  void _handleAnnouncementAction(String action, Announcement announcement) {
    switch (action) {
      case 'pin':
        _togglePin(announcement);
        break;
      case 'edit':
        _showEditAnnouncementDialog(announcement);
        break;
      case 'delete':
        _deleteAnnouncement(announcement);
        break;
    }
  }

  /// Handle menu actions
  void _handleMenuAction(String action) {
    switch (action) {
      case 'statistics':
        _showStatistics();
        break;
      case 'export':
        _exportAnnouncements();
        break;
      case 'import':
        _importAnnouncements();
        break;
    }
  }

  /// Show add announcement dialog
  Future<void> _showAddAnnouncementDialog() async {
    _titleController.clear();
    _contentController.clear();
    _selectedExpiry = null;
    _isPinned = false;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tambah Pengumuman'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tajuk *',
                    prefixIcon: Icon(Icons.title),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                
                TextField(
                  controller: _contentController,
                  decoration: const InputDecoration(
                    labelText: 'Kandungan *',
                    prefixIcon: Icon(Icons.description),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                
                ListTile(
                  leading: const Icon(Icons.event),
                  title: const Text('Tarikh Tamat'),
                  subtitle: Text(
                    _selectedExpiry != null
                        ? DateFormat('dd/MM/yyyy').format(_selectedExpiry!)
                        : 'Tidak ditetapkan',
                  ),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now().add(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    
                    if (date != null) {
                      setDialogState(() {
                        _selectedExpiry = date;
                      });
                    }
                  },
                ),
                
                SwitchListTile(
                  title: const Text('Pin Pengumuman'),
                  subtitle: const Text('Letakkan di atas senarai'),
                  value: _isPinned,
                  onChanged: (value) {
                    setDialogState(() {
                      _isPinned = value;
                    });
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (_titleController.text.isEmpty ||
                    _contentController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sila isi semua maklumat wajib'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Tambah'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final announcement = Announcement(
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        expiresAt: _selectedExpiry,
        isPinned: _isPinned,
        masjidId: _currentMasjid?.id,
      );

      final success = await _pengumumanService.addAnnouncement(announcement);
      
      if (success) {
        setState(() {});
        _showSnackBar('Pengumuman telah ditambah');
      } else {
        _showSnackBar('Gagal menambah pengumuman', isError: true);
      }
    }
  }

  /// Show edit announcement dialog
  Future<void> _showEditAnnouncementDialog(Announcement announcement) async {
    _titleController.text = announcement.title;
    _contentController.text = announcement.content;
    _selectedExpiry = announcement.expiresAt;
    _isPinned = announcement.isPinned;

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit Pengumuman'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Tajuk *',
                    prefixIcon: Icon(Icons.title),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                
                TextField(
                  controller: _contentController,
                  decoration: const InputDecoration(
                    labelText: 'Kandungan *',
                    prefixIcon: Icon(Icons.description),
                    alignLabelWithHint: true,
                  ),
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                
                ListTile(
                  leading: const Icon(Icons.event),
                  title: const Text('Tarikh Tamat'),
                  subtitle: Text(
                    _selectedExpiry != null
                        ? DateFormat('dd/MM/yyyy').format(_selectedExpiry!)
                        : 'Tidak ditetapkan',
                  ),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _selectedExpiry ?? 
                          DateTime.now().add(const Duration(days: 7)),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    
                    if (date != null) {
                      setDialogState(() {
                        _selectedExpiry = date;
                      });
                    }
                  },
                ),
                
                SwitchListTile(
                  title: const Text('Pin Pengumuman'),
                  subtitle: const Text('Letakkan di atas senarai'),
                  value: _isPinned,
                  onChanged: (value) {
                    setDialogState(() {
                      _isPinned = value;
                    });
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (_titleController.text.isEmpty ||
                    _contentController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Sila isi semua maklumat wajib'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                Navigator.pop(context, true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      final updated = Announcement(
        id: announcement.id,
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        createdAt: announcement.createdAt,
        expiresAt: _selectedExpiry,
        isPinned: _isPinned,
        masjidId: announcement.masjidId,
      );

      final success = await _pengumumanService.updateAnnouncement(
        announcement.id,
        updated,
      );
      
      if (success) {
        setState(() {});
        _showSnackBar('Pengumuman telah dikemaskini');
      } else {
        _showSnackBar('Gagal mengemas kini pengumuman', isError: true);
      }
    }
  }

  /// Toggle announcement pin status
  Future<void> _togglePin(Announcement announcement) async {
    final success = await _pengumumanService.togglePin(announcement.id);
    
    if (success) {
      setState(() {});
      _showSnackBar(
        announcement.isPinned
            ? 'Pengumuman telah dinyahpin'
            : 'Pengumuman telah dipin',
      );
    } else {
      _showSnackBar('Gagal mengemas kini status pin', isError: true);
    }
  }

  /// Delete announcement
  Future<void> _deleteAnnouncement(Announcement announcement) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Padam Pengumuman?'),
        content: Text('Adakah anda pasti untuk memadam "${announcement.title}"?'),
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
      final success = await _pengumumanService.deleteAnnouncement(announcement.id);
      
      if (success) {
        setState(() {});
        _showSnackBar('Pengumuman telah dipadam');
      } else {
        _showSnackBar('Gagal memadam pengumuman', isError: true);
      }
    }
  }

  /// Share individual announcement
  Future<void> _shareAnnouncement(Announcement announcement) async {
    final text = '''
📢 *${announcement.title}*

${announcement.content}

_Dikemaskini: ${DateFormat('dd/MM/yyyy HH:mm').format(announcement.createdAt)}_
    ''';
    
    await _whatsappService.shareText(text.trim());
  }

  /// Send announcement via WhatsApp
  Future<void> _sendViaWhatsApp(Announcement announcement) async {
    final message = _whatsappService.generateAnnouncementMessage({
      'Tajuk': announcement.title,
      'Pengumuman': announcement.content,
      'Tarikh': DateFormat('dd/MM/yyyy HH:mm').format(announcement.createdAt),
    });
    
    final success = await _whatsappService.broadcastMessage(message);
    
    if (success) {
      _showSnackBar('Pengumuman telah dihantar');
    } else {
      _showSnackBar('Gagal menghantar pengumuman', isError: true);
    }
  }

  /// Share all announcements
  Future<void> _shareAllAnnouncements() async {
    final text = _pengumumanService.generateFormattedList();
    await _whatsappService.shareText(text);
  }

  /// Show statistics
  void _showStatistics() {
    final stats = _pengumumanService.getStatistics();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Statistik Pengumuman'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatRow('Jumlah Pengumuman', stats['total'].toString()),
            _buildStatRow('Pengumuman Aktif', stats['active'].toString()),
            _buildStatRow('Pengumuman Dipin', stats['pinned'].toString()),
            _buildStatRow('Pengumuman Tamat', stats['expired'].toString()),
            _buildStatRow('Bulan Ini', stats['thisMonth'].toString()),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  /// Build statistics row
  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  /// Export announcements
  Future<void> _exportAnnouncements() async {
    // TODO: Implement export functionality
    _showSnackBar('Fungsi eksport dalam pembangunan');
  }

  /// Import announcements
  Future<void> _importAnnouncements() async {
    // TODO: Implement import functionality
    _showSnackBar('Fungsi import dalam pembangunan');
  }

  /// Format date for display
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = date.difference(now);
    
    if (difference.inDays == 0) {
      if (date.day == now.day) {
        return 'Hari ini, ${DateFormat('HH:mm').format(date)}';
      } else if (date.day == now.day - 1) {
        return 'Semalam, ${DateFormat('HH:mm').format(date)}';
      }
    } else if (difference.inDays == 1) {
      return 'Esok, ${DateFormat('HH:mm').format(date)}';
    } else if (difference.inDays > 1 && difference.inDays < 7) {
      return DateFormat('EEEE, HH:mm', 'ms').format(date);
    }
    
    return DateFormat('dd/MM/yyyy').format(date);
  }

  /// Show snackbar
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
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }
}