import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models.dart';
import '../../services/qariah_service.dart';
import '../../services/whatsapp_service.dart';
import 'package:share_plus/share_plus.dart';

/// Meta-analytical qariah management interface with Malaysian localization
class QariahScreen extends StatefulWidget {
  const QariahScreen({Key? key}) : super(key: key);

  @override
  State<QariahScreen> createState() => _QariahScreenState();
}

class _QariahScreenState extends State<QariahScreen> 
    with SingleTickerProviderStateMixin {
  final QariahService _qariahService = QariahService.instance;
  final WhatsAppService _whatsappService = WhatsAppService.instance;
  
  // Strategic state management architecture
  bool _isLoading = true;
  String _searchQuery = '';
  late TabController _tabController;
  
  // Form controllers with validation framework
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _icController = TextEditingController();
  final _addressController = TextEditingController();
  final _postcodeController = TextEditingController();
  
  // Dropdown selections
  String? _selectedState;
  
  // Real-time statistics
  Map<String, dynamic> _statistics = {};
  
  // Stream subscriptions
  StreamSubscription<List<Qariah>>? _qariahStreamSubscription;
  StreamSubscription<QariahChangeEvent>? _changeStreamSubscription;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      setState(() {}); // Rebuild when tab changes
    });
    _initializeData();
    
    // Listen to real-time changes
    _changeStreamSubscription = _qariahService.changeStream.listen((event) {
      if (mounted) {
        _showChangeNotification(event);
        _updateStatistics();
      }
    });
  }

  /// Strategic data initialization with error resilience
  Future<void> _initializeData() async {
    setState(() => _isLoading = true);
    
    await _qariahService.initialize();
    _updateStatistics();
    
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  void _updateStatistics() {
    if (mounted) {
      setState(() {
        _statistics = _qariahService.getStatistics();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Direktori Anak Qariah'),
            Text(
              'Masjid Al-Taqwa Malaysia',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        elevation: 2,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Senarai', icon: Icon(Icons.people)),
            Tab(text: 'Statistik', icon: Icon(Icons.analytics)),
          ],
        ),
        actions: [
          // Real-time indicator
          StreamBuilder<List<Qariah>>(
            stream: _qariahService.qariahStream,
            builder: (context, snapshot) {
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.sync, size: 16, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(
                      '${snapshot.data?.length ?? 0}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // Multi-dimensional action menu
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'export',
                child: ListTile(
                  leading: Icon(Icons.upload_file),
                  title: Text('Eksport CSV'),
                  dense: true,
                ),
              ),
              const PopupMenuItem(
                value: 'backup',
                child: ListTile(
                  leading: Icon(Icons.backup),
                  title: Text('Backup Data'),
                  dense: true,
                ),
              ),
              const PopupMenuItem(
                value: 'help',
                child: ListTile(
                  leading: Icon(Icons.help),
                  title: Text('Bantuan Import'),
                  dense: true,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          _buildBody(),
          // Floating action button positioned above content
          if (_tabController.index == 0)
            Positioned(
              bottom: 16,
              right: 16,
              child: FloatingActionButton.extended(
                onPressed: _showAddQariahDialog,
                icon: const Icon(Icons.person_add),
                label: const Text('Tambah Ahli'),
              ),
            ),
        ],
      ),
    );
  }

  /// Strategic body architecture with conditional rendering
  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _buildListTab(),
        _buildStatisticsTab(),
      ],
    );
  }

  /// List tab with real-time updates
  Widget _buildListTab() {
    return Column(
      children: [
        // Malaysian-style search bar
        _buildMalaysianSearchBar(),
        
        // Real-time list
        Expanded(
          child: StreamBuilder<List<Qariah>>(
            stream: _qariahService.qariahStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final qariahs = _searchQuery.isEmpty
                  ? snapshot.data!
                  : _qariahService.searchQariah(_searchQuery);
              
              if (qariahs.isEmpty) {
                return _buildEmptyState();
              }
              
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 80), // Extra padding for FAB
                itemCount: qariahs.length,
                itemBuilder: (context, index) {
                  final qariah = qariahs[index];
                 return _buildMalaysianQariahCard(qariah);
               },
             );
           },
         ),
       ),
     ],
   );
 }

 /// Malaysian-styled search bar
 Widget _buildMalaysianSearchBar() {
   return Container(
     padding: const EdgeInsets.all(16),
     decoration: BoxDecoration(
       color: Theme.of(context).colorScheme.surface,
       boxShadow: [
         BoxShadow(
           color: Colors.black.withOpacity(0.05),
           blurRadius: 4,
           offset: const Offset(0, 2),
         ),
       ],
     ),
     child: TextField(
       onChanged: (value) => setState(() => _searchQuery = value),
       decoration: InputDecoration(
         hintText: 'Cari nama, no. K/P, telefon, atau negeri...',
         prefixIcon: const Icon(Icons.search),
         suffixIcon: _searchQuery.isNotEmpty
             ? IconButton(
                 icon: const Icon(Icons.clear),
                 onPressed: () => setState(() => _searchQuery = ''),
               )
             : null,
         border: OutlineInputBorder(
           borderRadius: BorderRadius.circular(12),
           borderSide: BorderSide(color: Colors.grey[300]!),
         ),
         filled: true,
         fillColor: Colors.grey[50],
       ),
     ),
   );
 }

 /// Malaysian qariah card with complete info
 Widget _buildMalaysianQariahCard(Qariah qariah) {
   return Card(
     margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
     elevation: 2,
     child: InkWell(
       onTap: () => _showQariahDetails(qariah),
       borderRadius: BorderRadius.circular(12),
       child: Padding(
         padding: const EdgeInsets.all(16),
         child: Row(
           children: [
             // Avatar with initial
             CircleAvatar(
               radius: 28,
               backgroundColor: _getAvatarColor(qariah),
               child: Text(
                 qariah.name.isNotEmpty ? qariah.name[0].toUpperCase() : '?',
                 style: const TextStyle(
                   fontSize: 24,
                   fontWeight: FontWeight.bold,
                   color: Colors.white,
                 ),
               ),
             ),
             const SizedBox(width: 16),
             
             // Info section
             Expanded(
               child: Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   // Name and badge
                   Row(
                     children: [
                       Expanded(
                         child: Text(
                           qariah.name,
                           style: const TextStyle(
                             fontSize: 16,
                             fontWeight: FontWeight.bold,
                           ),
                         ),
                       ),
                       if (qariah.isWargaEmas)
                         Container(
                           padding: const EdgeInsets.symmetric(
                             horizontal: 8,
                             vertical: 2,
                           ),
                           decoration: BoxDecoration(
                             color: Colors.amber,
                             borderRadius: BorderRadius.circular(12),
                           ),
                           child: const Text(
                             'Warga Emas',
                             style: TextStyle(
                               fontSize: 10,
                               fontWeight: FontWeight.bold,
                               color: Colors.white,
                             ),
                           ),
                         ),
                     ],
                   ),
                   const SizedBox(height: 4),
                   
                   // IC and Phone
                   if (qariah.icNumber != null) ...[
                     Row(
                       children: [
                         Icon(Icons.badge, size: 14, color: Colors.grey[600]),
                         const SizedBox(width: 4),
                         Text(
                           _qariahService.formatMalaysianIC(qariah.icNumber!),
                           style: TextStyle(
                             fontSize: 13,
                             color: Colors.grey[700],
                           ),
                         ),
                       ],
                     ),
                     const SizedBox(height: 2),
                   ],
                   Row(
                     children: [
                       Icon(Icons.phone, size: 14, color: Colors.grey[600]),
                       const SizedBox(width: 4),
                       Text(
                         _qariahService.formatMalaysianPhone(qariah.phoneNumber),
                         style: TextStyle(
                           fontSize: 13,
                           color: Colors.grey[700],
                         ),
                       ),
                     ],
                   ),
                   
                   // State and age
                   if (qariah.state != null || qariah.age != null) ...[
                     const SizedBox(height: 4),
                     Row(
                       children: [
                         if (qariah.state != null) ...[
                           Icon(Icons.location_on, size: 14, color: Colors.grey[600]),
                           const SizedBox(width: 4),
                           Text(
                             qariah.state!,
                             style: TextStyle(
                               fontSize: 12,
                               color: Colors.grey[600],
                             ),
                           ),
                         ],
                         if (qariah.age != null) ...[
                           const SizedBox(width: 16),
                           Icon(Icons.cake, size: 14, color: Colors.grey[600]),
                           const SizedBox(width: 4),
                           Text(
                             '${qariah.age} tahun',
                             style: TextStyle(
                               fontSize: 12,
                               color: Colors.grey[600],
                             ),
                           ),
                         ],
                       ],
                     ),
                   ],
                 ],
               ),
             ),
             
             // Actions
             Column(
               mainAxisSize: MainAxisSize.min,
               children: [
                 IconButton(
                   icon: const Icon(Icons.message, color: Colors.green),
                   onPressed: () => _sendWhatsApp(qariah),
                   tooltip: 'WhatsApp',
                 ),
                 PopupMenuButton<String>(
                   onSelected: (action) => _handleQariahAction(action, qariah),
                   itemBuilder: (context) => [
                     const PopupMenuItem(
                       value: 'edit',
                       child: ListTile(
                         leading: Icon(Icons.edit),
                         title: Text('Kemaskini'),
                         dense: true,
                       ),
                     ),
                     const PopupMenuItem(
                       value: 'delete',
                       child: ListTile(
                         leading: Icon(Icons.delete, color: Colors.red),
                         title: Text('Padam', style: TextStyle(color: Colors.red)),
                         dense: true,
                       ),
                     ),
                   ],
                 ),
               ],
             ),
           ],
         ),
       ),
     ),
   );
 }

 /// Get avatar color based on membership
 Color _getAvatarColor(Qariah qariah) {
   if (qariah.isWargaEmas) return Colors.amber;
   return Theme.of(context).colorScheme.primary;
 }

 /// Statistics tab
 Widget _buildStatisticsTab() {
   return SingleChildScrollView(
     padding: const EdgeInsets.all(16),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         // Overall stats cards
         _buildStatsGrid(),
         
         const SizedBox(height: 24),
         
         // State distribution
         if (_statistics['byState'] != null)
           _buildStateDistribution(),
       ],
     ),
   );
 }

 Widget _buildStatsGrid() {
   return GridView.count(
     shrinkWrap: true,
     physics: const NeverScrollableScrollPhysics(),
     crossAxisCount: 2,
     childAspectRatio: 1.8,
     crossAxisSpacing: 16,
     mainAxisSpacing: 16,
     children: [
       _buildStatCard(
         'Jumlah Ahli',
         _statistics['total']?.toString() ?? '0',
         Icons.people,
         Colors.blue,
       ),
       _buildStatCard(
         'Warga Emas',
         _statistics['wargaEmas']?.toString() ?? '0',
         Icons.elderly,
         Colors.amber,
       ),
       _buildStatCard(
         'Bulan Ini',
         _statistics['registeredThisMonth']?.toString() ?? '0',
         Icons.calendar_month,
         Colors.green,
       ),
       _buildStatCard(
         'Tahun Ini',
         _statistics['registeredThisYear']?.toString() ?? '0',
         Icons.calendar_today,
         Colors.purple,
       ),
     ],
   );
 }

 Widget _buildStatCard(String title, String value, IconData icon, Color color) {
   return Card(
     elevation: 2,
     child: Container(
       padding: const EdgeInsets.all(16),
       decoration: BoxDecoration(
         borderRadius: BorderRadius.circular(12),
         gradient: LinearGradient(
           colors: [color.withOpacity(0.1), color.withOpacity(0.05)],
           begin: Alignment.topLeft,
           end: Alignment.bottomRight,
         ),
       ),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         mainAxisAlignment: MainAxisAlignment.spaceBetween,
         children: [
           Icon(icon, color: color, size: 28),
           Column(
             crossAxisAlignment: CrossAxisAlignment.start,
             children: [
               Text(
                 value,
                 style: TextStyle(
                   fontSize: 24,
                   fontWeight: FontWeight.bold,
                   color: color,
                 ),
               ),
               Text(
                 title,
                 style: TextStyle(
                   fontSize: 12,
                   color: Colors.grey[600],
                 ),
               ),
             ],
           ),
         ],
       ),
     ),
   );
 }

 Widget _buildStateDistribution() {
   final byState = _statistics['byState'] as Map<String, int>? ?? {};
   
   if (byState.isEmpty) return const SizedBox.shrink();
   
   return Card(
     child: Padding(
       padding: const EdgeInsets.all(16),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           const Text(
             'Taburan Mengikut Negeri',
             style: TextStyle(
               fontSize: 18,
               fontWeight: FontWeight.bold,
             ),
           ),
           const SizedBox(height: 16),
           ...byState.entries.map((entry) => Padding(
             padding: const EdgeInsets.symmetric(vertical: 4),
             child: Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text(entry.key),
                 Text(
                   entry.value.toString(),
                   style: const TextStyle(fontWeight: FontWeight.bold),
                 ),
               ],
             ),
           )).toList(),
         ],
       ),
     ),
   );
 }

 /// Empty state with actionable guidance
 Widget _buildEmptyState() {
   return Center(
     child: Column(
       mainAxisAlignment: MainAxisAlignment.center,
       children: [
         Icon(
           Icons.people_outline,
           size: 80,
           color: Colors.grey[400],
         ),
         const SizedBox(height: 16),
         Text(
           _searchQuery.isEmpty
               ? 'Tiada data anak qariah'
               : 'Tiada hasil carian',
           style: Theme.of(context).textTheme.titleLarge?.copyWith(
             color: Colors.grey[600],
           ),
         ),
         const SizedBox(height: 8),
         Text(
           _searchQuery.isEmpty
               ? 'Tekan butang + untuk menambah'
               : 'Cuba carian yang lain',
           style: TextStyle(color: Colors.grey[500]),
         ),
       ],
     ),
   );
 }

 /// Add/Edit dialog with Malaysian fields
 Future<void> _showAddQariahDialog([Qariah? existing]) async {
   _clearControllers();
   
   if (existing != null) {
     _nameController.text = existing.name;
     _phoneController.text = existing.phoneNumber;
     _icController.text = existing.icNumber ?? '';
     _addressController.text = existing.address ?? '';
     _postcodeController.text = existing.postcode ?? '';
     _selectedState = existing.state;
   }
   
   final result = await showDialog<bool>(
     context: context,
     barrierDismissible: false,
     builder: (context) => Dialog(
       child: Container(
         constraints: const BoxConstraints(maxWidth: 500),
         child: SingleChildScrollView(
           child: Padding(
             padding: const EdgeInsets.all(24),
             child: Form(
               key: _formKey,
               child: Column(
                 mainAxisSize: MainAxisSize.min,
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   Text(
                     existing == null ? 'Tambah Ahli Baru' : 'Kemaskini Ahli',
                     style: Theme.of(context).textTheme.headlineSmall,
                   ),
                   const SizedBox(height: 24),
                   
                   // Name
                   TextFormField(
                     controller: _nameController,
                     decoration: const InputDecoration(
                       labelText: 'Nama Penuh *',
                       prefixIcon: Icon(Icons.person),
                       hintText: 'Seperti dalam kad pengenalan',
                     ),
                     textCapitalization: TextCapitalization.words,
                     validator: (value) {
                       if (value == null || value.trim().isEmpty) {
                         return 'Sila masukkan nama penuh';
                       }
                       return null;
                     },
                   ),
                   const SizedBox(height: 16),
                   
                   // IC Number
                   TextFormField(
                     controller: _icController,
                     decoration: const InputDecoration(
                       labelText: 'No. Kad Pengenalan',
                       prefixIcon: Icon(Icons.badge),
                       hintText: '123456-01-1234',
                     ),
                     keyboardType: TextInputType.number,
                     inputFormatters: [
                       FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
                       _MalaysianICFormatter(),
                     ],
                     validator: (value) {
                       if (value != null && value.isNotEmpty) {
                         if (!_qariahService.isValidMalaysianIC(value)) {
                           return 'No. kad pengenalan tidak sah';
                         }
                       }
                       return null;
                     },
                     onChanged: (value) {
                       // Auto-detect state from IC
                       if (_qariahService.isValidMalaysianIC(value)) {
                         setState(() {
                           _selectedState = _qariahService.getStateFromIC(value);
                         });
                       }
                     },
                   ),
                   const SizedBox(height: 8),
                   
                   // Auto-detected info
                   if (_icController.text.isNotEmpty && 
                       _qariahService.isValidMalaysianIC(_icController.text))
                     Container(
                       padding: const EdgeInsets.all(12),
                       decoration: BoxDecoration(
                         color: Colors.blue[50],
                         borderRadius: BorderRadius.circular(8),
                       ),
                       child: Row(
                         children: [
                           const Icon(Icons.info, color: Colors.blue, size: 16),
                           const SizedBox(width: 8),
                           Expanded(
                             child: Text(
                               'Jantina: ${_qariahService.getGenderFromIC(_icController.text) ?? "-"} | '
                               'Negeri: ${_qariahService.getStateFromIC(_icController.text) ?? "-"}',
                               style: TextStyle(
                                 fontSize: 12,
                                 color: Colors.blue[700],
                               ),
                             ),
                           ),
                         ],
                       ),
                     ),
                   const SizedBox(height: 16),
                   
                   // Phone
                   TextFormField(
                     controller: _phoneController,
                     decoration: const InputDecoration(
                       labelText: 'No. Telefon *',
                       prefixIcon: Icon(Icons.phone),
                       hintText: '012-345 6789',
                     ),
                     keyboardType: TextInputType.phone,
                     inputFormatters: [
                       FilteringTextInputFormatter.allow(RegExp(r'[\d-\s]')),
                       _MalaysianPhoneFormatter(),
                     ],
                     validator: (value) {
                       if (value == null || value.trim().isEmpty) {
                         return 'Sila masukkan nombor telefon';
                       }
                       if (!_qariahService.isValidMalaysianPhone(value)) {
                         return 'Nombor telefon tidak sah';
                       }
                       return null;
                     },
                   ),
                   const SizedBox(height: 16),
                   
                   // Address
                   TextFormField(
                     controller: _addressController,
                     decoration: const InputDecoration(
                       labelText: 'Alamat Rumah',
                       prefixIcon: Icon(Icons.home),
                       alignLabelWithHint: true,
                     ),
                     maxLines: 2,
                     textCapitalization: TextCapitalization.sentences,
                   ),
                   const SizedBox(height: 16),
                   
                   // State and Postcode
                   Row(
                     children: [
                       Expanded(
                         child: DropdownButtonFormField<String>(
                           value: _selectedState,
                           decoration: const InputDecoration(
                             labelText: 'Negeri',
                             prefixIcon: Icon(Icons.location_city),
                           ),
                           items: QariahService.malaysianStates
                               .map((state) => DropdownMenuItem(
                                     value: state,
                                     child: Text(
                                       state.length > 20 
                                           ? '${state.substring(0, 17)}...' 
                                           : state,
                                     ),
                                   ))
                               .toList(),
                           onChanged: (value) {
                             setState(() => _selectedState = value);
                           },
                         ),
                       ),
                       const SizedBox(width: 16),
                       Expanded(
                         child: TextFormField(
                           controller: _postcodeController,
                           decoration: const InputDecoration(
                             labelText: 'Poskod',
                             prefixIcon: Icon(Icons.markunread_mailbox),
                           ),
                           keyboardType: TextInputType.number,
                           inputFormatters: [
                             FilteringTextInputFormatter.digitsOnly,
                             LengthLimitingTextInputFormatter(5),
                           ],
                         ),
                       ),
                     ],
                   ),
                   const SizedBox(height: 24),
                   
                   // Actions
                   Row(
                     mainAxisAlignment: MainAxisAlignment.end,
                     children: [
                       TextButton(
                         onPressed: () => Navigator.pop(context, false),
                         child: const Text('Batal'),
                       ),
                       const SizedBox(width: 8),
                       ElevatedButton(
                         onPressed: () => _saveQariah(existing?.id),
                         child: Text(existing == null ? 'Tambah' : 'Kemaskini'),
                       ),
                     ],
                   ),
                 ],
               ),
             ),
           ),
         ),
       ),
     ),
   );
   
   if (result == true) {
     _updateStatistics();
   }
 }

 /// Save qariah with real-time update
 Future<void> _saveQariah(String? existingId) async {
   if (_formKey.currentState!.validate()) {
     final qariah = Qariah(
       id: existingId,
       name: _nameController.text.trim(),
       phoneNumber: _phoneController.text.trim(),
       icNumber: _icController.text.trim().isEmpty 
           ? null 
           : _icController.text.trim(),
       address: _addressController.text.trim().isEmpty 
           ? null 
           : _addressController.text.trim(),
       state: _selectedState,
       postcode: _postcodeController.text.trim().isEmpty 
           ? null 
           : _postcodeController.text.trim(),
     );
     
     bool success;
     if (existingId == null) {
       success = await _qariahService.addQariah(qariah);
     } else {
       success = await _qariahService.updateQariah(existingId, qariah);
     }
     
     if (mounted) {
       Navigator.pop(context, success);
       
       if (!success) {
         _showSnackBar(
           'Gagal menyimpan. No. K/P atau telefon mungkin sudah wujud.',
           isError: true,
         );
       }
     }
   }
 }

 /// Show real-time change notification
 void _showChangeNotification(QariahChangeEvent event) {
   final message = switch (event.type) {
     ChangeType.added => 'Ahli baru ditambah: ${event.qariah.name}',
     ChangeType.updated => 'Maklumat dikemaskini: ${event.qariah.name}',
     ChangeType.deleted => 'Ahli dipadam: ${event.qariah.name}',
   };
   
   _showSnackBar(message);
 }

 /// Multi-dimensional action handler
 Future<void> _handleMenuAction(String action) async {
   switch (action) {
     case 'export':
       await _exportData();
       break;
     case 'backup':
       await _backupData();
       break;
     case 'help':
       await _showImportHelp();
       break;
   }
 }

 /// Export orchestration
 Future<void> _exportData() async {
   try {
     // Generate CSV content
     final csvContent = await _generateCsvContent();
     
     await Share.share(
       csvContent,
       subject: 'data_qariah_malaysia.csv',
     );
     
     _showSnackBar('Data telah dikongsi');
   } catch (e) {
     _showSnackBar('Gagal mengeksport data', isError: true);
   }
 }

 /// Generate CSV content
 Future<String> _generateCsvContent() async {
   final buffer = StringBuffer();
   buffer.writeln(Qariah.getCsvHeader());
   
   for (final qariah in _qariahService.qariahList) {
     buffer.writeln(qariah.toCsvRow());
   }
   
   return buffer.toString();
 }

 /// Backup orchestration
 Future<void> _backupData() async {
   final backupPath = await _qariahService.backupQariahData();
   
   if (backupPath != null) {
     _showSnackBar('Backup berjaya disimpan');
   } else {
     _showSnackBar('Gagal membuat backup', isError: true);
   }
 }

 /// Show import help
 Future<void> _showImportHelp() async {
   await showDialog(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Cara Import Data CSV'),
       content: const SingleChildScrollView(
         child: Text(
           '1. Format CSV Malaysia:\n'
           '   - No. Kad Pengenalan (format: 123456-01-1234)\n'
           '   - No. Telefon Malaysia\n'
           '   - Negeri yang sah\n\n'
           '2. Validasi Automatik:\n'
           '   - Semak kesahihan No. K/P\n'
           '   - Semak format telefon Malaysia\n'
           '   - Elak data berganda\n'
           '   - Extract maklumat dari K/P\n\n'
           '3. Simpan fail CSV ke folder MasjidKu dalam storan telefon.\n\n'
           '4. Import akan dijalankan secara automatik apabila aplikasi dimulakan semula.',
         ),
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

 /// Individual member action handler
 Future<void> _handleQariahAction(String action, Qariah qariah) async {
   switch (action) {
     case 'edit':
       await _showAddQariahDialog(qariah);
       break;
     case 'delete':
       await _confirmDelete(qariah);
       break;
   }
 }

 /// Member details visualization
 Future<void> _showQariahDetails(Qariah qariah) async {
   await showDialog(
     context: context,
     builder: (context) => Dialog(
       child: Container(
         constraints: const BoxConstraints(maxWidth: 400),
         padding: const EdgeInsets.all(24),
         child: Column(
           mainAxisSize: MainAxisSize.min,
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             // Header
             Row(
               children: [
                 CircleAvatar(
                   radius: 32,
                   backgroundColor: _getAvatarColor(qariah),
                   child: Text(
                     qariah.name[0].toUpperCase(),
                     style: const TextStyle(
                       fontSize: 28,
                       fontWeight: FontWeight.bold,
                       color: Colors.white,
                     ),
                   ),
                 ),
                 const SizedBox(width: 16),
                 Expanded(
                   child: Column(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       Text(
                         qariah.name,
                         style: Theme.of(context).textTheme.headlineSmall,
                       ),
                       if (qariah.isWargaEmas)
                         Text(
                           'Warga Emas',
                           style: TextStyle(
                             color: Colors.amber[700],
                             fontWeight: FontWeight.bold,
                           ),
                         ),
                     ],
                   ),
                 ),
               ],
             ),
             const Divider(height: 32),
             
             // Details
             if (qariah.icNumber != null)
               _buildDetailRow('No. K/P', _qariahService.formatMalaysianIC(qariah.icNumber!)),
             if (qariah.gender != null)
               _buildDetailRow('Jantina', qariah.gender!),
             if (qariah.age != null)
               _buildDetailRow('Umur', '${qariah.age} tahun'),
             _buildDetailRow('No. Telefon', _qariahService.formatMalaysianPhone(qariah.phoneNumber)),
             if (qariah.address != null)
               _buildDetailRow('Alamat', qariah.address!),
             if (qariah.state != null)
               _buildDetailRow('Negeri', qariah.state!),
             if (qariah.postcode != null)
               _buildDetailRow('Poskod', qariah.postcode!),
             _buildDetailRow(
               'Tarikh Daftar',
               '${qariah.registrationDate.day}/${qariah.registrationDate.month}/${qariah.registrationDate.year}',
             ),
             
             const SizedBox(height: 24),
             
             // Actions
             Row(
               mainAxisAlignment: MainAxisAlignment.end,
               children: [
                 TextButton(
                   onPressed: () => Navigator.pop(context),
                   child: const Text('Tutup'),
                 ),
                 const SizedBox(width: 8),
                 ElevatedButton.icon(
                   onPressed: () {
                     Navigator.pop(context);
                     _sendWhatsApp(qariah);
                   },
                   icon: const Icon(Icons.message),
                   label: const Text('WhatsApp'),
                 ),
               ],
             ),
           ],
         ),
       ),
     ),
   );
 }

 Widget _buildDetailRow(String label, String value) {
   return Padding(
     padding: const EdgeInsets.symmetric(vertical: 8),
     child: Row(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         SizedBox(
           width: 120,
           child: Text(
             label,
             style: TextStyle(
               color: Colors.grey[600],
               fontWeight: FontWeight.w500,
             ),
           ),
         ),
         Expanded(
           child: Text(
             value,
             style: const TextStyle(fontWeight: FontWeight.w600),
           ),
         ),
       ],
     ),
   );
 }

 /// Delete confirmation dialog
 Future<void> _confirmDelete(Qariah qariah) async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Padam Anak Qariah?'),
       content: Text(
         'Adakah anda pasti untuk memadam ${qariah.name}?\n'
         '${qariah.icNumber != null ? "No. K/P: ${_qariahService.formatMalaysianIC(qariah.icNumber!)}" : ""}',
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () => Navigator.pop(context, true),
           style: ElevatedButton.styleFrom(
             backgroundColor: Colors.red,
           ),
           child: const Text('Padam'),
         ),
       ],
     ),
   );
   
   if (confirm == true) {
     await _qariahService.deleteQariah(qariah.id);
   }
 }

 /// Send WhatsApp
 Future<void> _sendWhatsApp(Qariah qariah) async {
   final message = '''
Assalamualaikum ${qariah.name},

Semoga saudara/i dalam keadaan sihat walafiat.

Masjid Al-Taqwa Malaysia

_Dihantar melalui aplikasi MasjidKu_
''';
   
   final success = await _whatsappService.sendMessage(
     phoneNumber: _qariahService.getWhatsAppNumber(qariah.phoneNumber),
     message: message,
   );
   
   if (!success) {
     _showSnackBar('Gagal membuka WhatsApp', isError: true);
   }
 }

 void _clearControllers() {
   _nameController.clear();
   _phoneController.clear();
   _icController.clear();
   _addressController.clear();
   _postcodeController.clear();
   _selectedState = null;
 }

 void _showSnackBar(String message, {bool isError = false}) {
   if (!mounted) return;
   
   ScaffoldMessenger.of(context).showSnackBar(
     SnackBar(
       content: Text(message),
       backgroundColor: isError ? Colors.red : Colors.green,
       behavior: SnackBarBehavior.floating,
     ),
   );
 }

 @override
 void dispose() {
   _qariahStreamSubscription?.cancel();
   _changeStreamSubscription?.cancel();
   _tabController.dispose();
   _nameController.dispose();
   _phoneController.dispose();
   _icController.dispose();
   _addressController.dispose();
   _postcodeController.dispose();
   super.dispose();
 }
}

/// Malaysian IC formatter
class _MalaysianICFormatter extends TextInputFormatter {
 @override
 TextEditingValue formatEditUpdate(
   TextEditingValue oldValue,
   TextEditingValue newValue,
 ) {
   final text = newValue.text.replaceAll('-', '');
   final buffer = StringBuffer();
   
   for (int i = 0; i < text.length && i < 12; i++) {
     if (i == 6 || i == 8) {
       buffer.write('-');
     }
     buffer.write(text[i]);
   }
   
   final string = buffer.toString();
   return newValue.copyWith(
     text: string,
     selection: TextSelection.collapsed(offset: string.length),
   );
 }
}

/// Malaysian phone formatter
class _MalaysianPhoneFormatter extends TextInputFormatter {
 @override
 TextEditingValue formatEditUpdate(
   TextEditingValue oldValue,
   TextEditingValue newValue,
 ) {
   final text = newValue.text.replaceAll(RegExp(r'[\s-]'), '');
   final buffer = StringBuffer();
   
   // Mobile number formatting
   if (text.startsWith('01')) {
     for (int i = 0; i < text.length && i < 11; i++) {
       if (i == 3 || i == 6) {
         buffer.write(i == 3 ? '-' : ' ');
       }
       buffer.write(text[i]);
     }
   } else {
     // Return as is for other formats
     return newValue;
   }
   
   final string = buffer.toString();
   return newValue.copyWith(
     text: string,
     selection: TextSelection.collapsed(offset: string.length),
   );
 }
}