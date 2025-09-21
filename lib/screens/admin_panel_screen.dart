import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart' as image_picker;
import '../models.dart';
import '../services/qariah_service.dart';
import '../services/storage_service.dart';
import '../services/masjid_service.dart';
import '../services/admin_service.dart';
import '../services/khairat_service.dart';
import '../services/media_service.dart';
import '../services/excel_service.dart';
import '../services/google_drive_service.dart';
import 'package:intl/intl.dart';
import 'masjid_selection_screen.dart';
import 'developer_panel_tabs.dart';
import 'audit_qariah_tab.dart';

// Platform-specific imports
import 'dart:io' show File;

class AdminPanelScreen extends StatefulWidget {
 final bool isDeveloperMode;
 
 const AdminPanelScreen({
   Key? key, 
   this.isDeveloperMode = false,
 }) : super(key: key);

 @override
 State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> 
   with SingleTickerProviderStateMixin {
 final QariahService _qariahService = QariahService.instance;
 final StorageService _storageService = StorageService.instance;
 final MasjidService _masjidService = MasjidService.instance;
 final AdminService _adminService = AdminService.instance;
 final KhairatService _khairatService = KhairatService.instance;
 final MediaService _mediaService = MediaService.instance;
 final ExcelService _excelService = ExcelService.instance;
 final image_picker.ImagePicker _imagePicker = image_picker.ImagePicker();
 
 late TabController _tabController;
 Masjid? _currentMasjid;
 List<AJKMember> _ajkMembers = [];
 bool _isLoading = true;
 
 // Form controllers
 final _masjidNameController = TextEditingController();
 final _masjidImageController = TextEditingController();
 final _khairatAmountController = TextEditingController();
 
 // Tab configuration based on mode
 List<Tab> get _tabs {
   final baseTabs = [
     const Tab(text: 'Masjid', icon: Icon(Icons.mosque)),
     const Tab(text: 'Pegawai/AJK', icon: Icon(Icons.people)),
     const Tab(text: 'Pengesahan', icon: Icon(Icons.verified_user)),
     const Tab(text: 'Khairat', icon: Icon(Icons.volunteer_activism)),
     const Tab(text: 'Statistik', icon: Icon(Icons.analytics)),
   ];
   
   if (widget.isDeveloperMode) {
     baseTabs.addAll([
       const Tab(text: 'Sistem', icon: Icon(Icons.settings)),
       const Tab(text: 'Developer', icon: Icon(Icons.code)),
     ]);
   }
   
   return baseTabs;
 }
 
 @override
 void initState() {
   super.initState();
   _tabController = TabController(
     length: _tabs.length,
     vsync: this,
   );
   _loadData();
 }
 
 Future<void> _loadData() async {
  setState(() => _isLoading = true);
  
  try {
    // Sync from Drive first if enabled for real-time updates
    if (_storageService.isGoogleDriveEnabled) {
      debugPrint('Admin panel: Syncing with Google Drive...');
      await _storageService.syncWithGoogleDrive(
        onStatus: (status) => debugPrint('Admin sync: $status'),
      );
      
      // Reload qariah data after sync
      await _qariahService.refreshData();
    }
    
    _currentMasjid = await _masjidService.getCurrentMasjid();
    if (_currentMasjid != null) {
      _masjidNameController.text = _currentMasjid!.name;
      _masjidImageController.text = _currentMasjid!.imageUrl ?? '';
      
      _ajkMembers = await _masjidService.getAJKMembers(_currentMasjid!.id);
      
      final khairatSettings = await _khairatService.getKhairatSettings(_currentMasjid!.id);
      _khairatAmountController.text = khairatSettings['amount']?.toString() ?? '50';
    }
    
    setState(() => _isLoading = false);
  } catch (e) {
    debugPrint('Admin panel load error: $e');
    setState(() => _isLoading = false);
  }
}

 @override
 Widget build(BuildContext context) {
   return Scaffold(
     appBar: AppBar(
       title: Text(widget.isDeveloperMode ? 'Developer Panel' : 'Panel Admin'),
       elevation: 2,
       bottom: TabBar(
         controller: _tabController,
         isScrollable: true,
         tabs: _tabs,
       ),
       actions: [
         IconButton(
           icon: const Icon(Icons.refresh),
           onPressed: _loadData,
           tooltip: 'Muat Semula',
         ),
         IconButton(
           icon: const Icon(Icons.logout),
           onPressed: () async {
             await _masjidService.clearAdminSession();
             if (mounted) {
               Navigator.of(context).pushReplacementNamed('/');
             }
           },
           tooltip: 'Log Keluar',
         ),
       ],
     ),
     body: _isLoading
         ? const Center(child: CircularProgressIndicator())
         : TabBarView(
             controller: _tabController,
             children: _buildTabViews(),
           ),
   );
 }
 
 List<Widget> _buildTabViews() {
   final baseViews = [
     _buildMasjidTab(),
     _buildAJKTab(),
     _buildVerificationTab(),
     _buildKhairatTab(),
     _buildStatisticsTab(),
   ];
   
   if (widget.isDeveloperMode) {
     baseViews.addAll([
       _buildSystemTab(),
       _buildDeveloperTab(),
     ]);
   }
   
   return baseViews;
 }
 
 Widget _buildMasjidTab() {
   if (_currentMasjid == null) {
     return const Center(child: Text('Tiada masjid dipilih'));
   }
   
   return SingleChildScrollView(
     padding: const EdgeInsets.all(16),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         Card(
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Text(
                   'Maklumat Masjid',
                   style: Theme.of(context).textTheme.titleLarge,
                 ),
                 const SizedBox(height: 16),
                 
                 // Masjid image - Web compatible
                 Center(
                   child: Stack(
                     children: [
                       Container(
                         width: 200,
                         height: 200,
                         decoration: BoxDecoration(
                           borderRadius: BorderRadius.circular(12),
                           color: Colors.grey[200],
                         ),
                         child: _buildMasjidImage(),
                       ),
                       Positioned(
                         bottom: 8,
                         right: 8,
                         child: CircleAvatar(
                           backgroundColor: Theme.of(context).primaryColor,
                           child: IconButton(
                             icon: const Icon(Icons.camera_alt, color: Colors.white),
                             onPressed: _pickMasjidImage,
                           ),
                         ),
                       ),
                     ],
                   ),
                 ),
                 const SizedBox(height: 24),
                 
                 TextField(
                   controller: _masjidNameController,
                   decoration: const InputDecoration(
                     labelText: 'Nama Masjid',
                     prefixIcon: Icon(Icons.mosque),
                   ),
                 ),
                 const SizedBox(height: 16),
                 
                 ListTile(
                   leading: const Icon(Icons.location_on),
                   title: Text(_currentMasjid!.address),
                   subtitle: Text('${_currentMasjid!.postcode} ${_currentMasjid!.state}'),
                 ),
                 
                 ListTile(
                   leading: const Icon(Icons.vpn_key),
                   title: const Text('Kod Qariah'),
                   subtitle: Text(_currentMasjid!.qariahCode ?? 'Tidak ditetapkan'),
                   trailing: IconButton(
                     icon: const Icon(Icons.edit),
                     onPressed: _editQariahCode,
                   ),
                 ),
                 
                 const SizedBox(height: 16),
                 
                 SizedBox(
                   width: double.infinity,
                   child: ElevatedButton.icon(
                     onPressed: _saveMasjidInfo,
                     icon: const Icon(Icons.save),
                     label: const Text('Simpan Maklumat'),
                   ),
                 ),
               ],
             ),
           ),
         ),
         
         const SizedBox(height: 16),
         
         Card(
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Text(
                   'Kata Laluan Admin',
                   style: Theme.of(context).textTheme.titleLarge,
                 ),
                 const SizedBox(height: 16),
                 
                 ElevatedButton.icon(
                   onPressed: _changeAdminPassword,
                   icon: const Icon(Icons.lock),
                   label: const Text('Tukar Kata Laluan'),
                 ),
               ],
             ),
           ),
         ),
       ],
     ),
   );
 }
 
 // Web-compatible image builder
 Widget _buildMasjidImage() {
   if (kIsWeb) {
     // Web platform - use network image only
     if (_currentMasjid!.imageUrl != null) {
       return ClipRRect(
         borderRadius: BorderRadius.circular(12),
         child: Image.network(
           _currentMasjid!.imageUrl!,
           fit: BoxFit.cover,
           errorBuilder: (context, error, stackTrace) {
             return const Icon(
               Icons.mosque,
               size: 80,
               color: Colors.grey,
             );
           },
         ),
       );
     }
   } else {
     // Mobile platform - check local path first
     if (_currentMasjid!.imagePath != null) {
       return ClipRRect(
         borderRadius: BorderRadius.circular(12),
         child: Image.file(
           File(_currentMasjid!.imagePath!),
           fit: BoxFit.cover,
           errorBuilder: (context, error, stackTrace) {
             if (_currentMasjid!.imageUrl != null) {
               return Image.network(
                 _currentMasjid!.imageUrl!,
                 fit: BoxFit.cover,
                 errorBuilder: (context, error, stackTrace) {
                   return const Icon(
                     Icons.mosque,
                     size: 80,
                     color: Colors.grey,
                   );
                 },
               );
             }
             return const Icon(
               Icons.mosque,
               size: 80,
               color: Colors.grey,
             );
           },
         ),
       );
     } else if (_currentMasjid!.imageUrl != null) {
       return ClipRRect(
         borderRadius: BorderRadius.circular(12),
         child: Image.network(
           _currentMasjid!.imageUrl!,
           fit: BoxFit.cover,
           errorBuilder: (context, error, stackTrace) {
             return const Icon(
               Icons.mosque,
               size: 80,
               color: Colors.grey,
             );
           },
         ),
       );
     }
   }
   
   return const Icon(
     Icons.mosque,
     size: 80,
     color: Colors.grey,
   );
 }
 
 // Web-compatible AJK image builder - Returns ImageProvider
 ImageProvider<Object>? _buildAJKImage(AJKMember member) {
   if (kIsWeb) {
     // Web platform - use network image only
     if (member.imageUrl != null) {
       return NetworkImage(member.imageUrl!);
     }
   } else {
     // Mobile platform - check local path first
     if (member.imagePath != null) {
       return FileImage(File(member.imagePath!));
     } else if (member.imageUrl != null) {
       return NetworkImage(member.imageUrl!);
     }
   }
   
   return null;
 }
 
 Widget _buildAJKTab() {
   return Column(
     children: [
       Padding(
         padding: const EdgeInsets.all(16),
         child: Row(
           mainAxisAlignment: MainAxisAlignment.spaceBetween,
           children: [
             Text(
               'Pegawai / AJK Masjid',
               style: Theme.of(context).textTheme.titleLarge,
             ),
             ElevatedButton.icon(
               onPressed: _addAJKMember,
               icon: const Icon(Icons.add),
               label: const Text('Tambah'),
             ),
           ],
         ),
       ),
       
       Expanded(
         child: _ajkMembers.isEmpty
             ? const Center(
                 child: Text('Tiada Pegawai/AJK didaftarkan'),
               )
             : ReorderableListView.builder(
                 padding: const EdgeInsets.symmetric(horizontal: 16),
                 itemCount: _ajkMembers.length,
                 onReorder: _reorderAJK,
                 itemBuilder: (context, index) {
                   final member = _ajkMembers[index];
                   return Card(
                     key: ValueKey(member.id),
                     margin: const EdgeInsets.only(bottom: 8),
                     child: ListTile(
                       leading: CircleAvatar(
                         radius: 30,
                         backgroundImage: _buildAJKImage(member),
                         child: _buildAJKImage(member) == null
                             ? Text(member.name[0])
                             : null,
                       ),
                       title: Text(member.name),
                       subtitle: Text('${member.position} • ${member.phoneNumber}'),
                       trailing: Row(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           IconButton(
                             icon: const Icon(Icons.edit),
                             onPressed: () => _editAJKMember(member),
                           ),
                           IconButton(
                             icon: const Icon(Icons.delete),
                             onPressed: () => _deleteAJKMember(member),
                           ),
                           const Icon(Icons.drag_handle),
                         ],
                       ),
                     ),
                   );
                 },
               ),
       ),
     ],
   );
 }
 
 Widget _buildVerificationTab() {
   return StreamBuilder<List<Qariah>>(
     stream: _qariahService.qariahStream,
     builder: (context, snapshot) {
       if (!snapshot.hasData) {
         return const Center(child: CircularProgressIndicator());
       }
       
       final pendingQariah = snapshot.data!
           .where((q) => 
               q.masjidId == _currentMasjid?.id &&
               q.verificationStatus == VerificationStatus.pending)
           .toList();
       
       if (pendingQariah.isEmpty) {
         return const Center(
           child: Text('Tiada pendaftaran menunggu pengesahan'),
         );
       }
       
       return Column(
         children: [
           Container(
             padding: const EdgeInsets.all(16),
             color: Colors.orange.shade50,
             child: Row(
               children: [
                 Icon(Icons.pending_actions, color: Colors.orange.shade700),
                 const SizedBox(width: 8),
                 Text(
                   '${pendingQariah.length} pendaftaran menunggu pengesahan',
                   style: TextStyle(
                     fontWeight: FontWeight.bold,
                     color: Colors.orange.shade700,
                   ),
                 ),
               ],
             ),
           ),
           
           Expanded(
             child: ListView.builder(
               padding: const EdgeInsets.all(16),
               itemCount: pendingQariah.length,
               itemBuilder: (context, index) {
                 final qariah = pendingQariah[index];
                 return Card(
                   margin: const EdgeInsets.only(bottom: 8),
                   child: ExpansionTile(
                     leading: CircleAvatar(
                       child: Text(qariah.name[0].toUpperCase()),
                     ),
                     title: Text(qariah.name),
                     subtitle: Text(
                       'IC: ${_qariahService.formatMalaysianIC(qariah.icNumber ?? '')} • ${qariah.phoneNumber}',
                     ),
                     children: [
                       Padding(
                         padding: const EdgeInsets.all(16),
                         child: Column(
                           crossAxisAlignment: CrossAxisAlignment.start,
                           children: [
                             _buildInfoRow('Tarikh Daftar', 
                                 DateFormat('dd/MM/yyyy HH:mm').format(qariah.registrationDate)),
                             _buildInfoRow('Alamat', qariah.address ?? '-'),
                             _buildInfoRow('Umur', '${qariah.age ?? '-'} tahun'),
                             _buildInfoRow('Jantina', qariah.gender ?? '-'),
                             
                             if (qariah.qariahCode != null)
                               _buildInfoRow('Kod Qariah', qariah.qariahCode!),
                             
                             if (qariah.metadata['emergencyContact'] != null) ...[
                               const SizedBox(height: 8),
                               const Divider(),
                               _buildInfoRow('Waris', qariah.metadata['emergencyContact']),
                               _buildInfoRow('Tel Waris', qariah.metadata['emergencyPhone'] ?? '-'),
                             ],
                             
                             if (qariah.familyMemberIds.isNotEmpty) ...[
                               const SizedBox(height: 8),
                               const Divider(),
                               Text(
                                 'Ahli Keluarga:',
                                 style: Theme.of(context).textTheme.titleSmall,
                               ),
                               ...qariah.familyMemberIds.map((id) {
                                 final member = _qariahService.getQariahById(id);
                                 if (member != null) {
                                   return Padding(
                                     padding: const EdgeInsets.only(left: 16, top: 4),
                                     child: Text(
                                       '• ${member.name} (${member.metadata['relationship'] ?? 'Ahli keluarga'})',
                                     ),
                                   );
                                 }
                                 return const SizedBox.shrink();
                               }),
                             ],
                             
                             const SizedBox(height: 16),
                             
                             Row(
                               mainAxisAlignment: MainAxisAlignment.end,
                               children: [
                                 TextButton.icon(
                                   onPressed: () => _rejectQariah(qariah),
                                   icon: const Icon(Icons.close, color: Colors.red),
                                   label: const Text('Tolak'),
                                   style: TextButton.styleFrom(foregroundColor: Colors.red),
                                 ),
                                 const SizedBox(width: 8),
                                 ElevatedButton.icon(
                                   onPressed: () => _verifyQariah(qariah),
                                   icon: const Icon(Icons.check),
                                   label: const Text('Sahkan'),
                                 ),
                               ],
                             ),
                           ],
                         ),
                       ),
                     ],
                   ),
                 );
               },
             ),
           ),
         ],
       );
     },
   );
 }
 
 Widget _buildKhairatTab() {
   return StreamBuilder<List<Qariah>>(
     stream: _qariahService.qariahStream,
     builder: (context, snapshot) {
       if (!snapshot.hasData) {
         return const Center(child: CircularProgressIndicator());
       }
       
       final khairatMembers = snapshot.data!
           .where((q) => 
               q.masjidId == _currentMasjid?.id &&
               q.isKhairatMember &&
               q.verificationStatus == VerificationStatus.verified)
           .toList();
       
       return SingleChildScrollView(
         padding: const EdgeInsets.all(16),
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             Card(
               color: Colors.green.shade50,
               child: Padding(
                 padding: const EdgeInsets.all(16),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Row(
                       children: [
                         Icon(Icons.volunteer_activism, color: Colors.green.shade700),
                         const SizedBox(width: 8),
                         Text(
                           'Pengurusan Khairat',
                           style: TextStyle(
                             fontSize: 18,
                             fontWeight: FontWeight.bold,
                             color: Colors.green.shade700,
                           ),
                         ),
                       ],
                     ),
                     const SizedBox(height: 16),
                     
                     TextField(
                       controller: _khairatAmountController,
                       decoration: const InputDecoration(
                         labelText: 'Yuran Tahunan (RM)',
                         prefixIcon: Icon(Icons.payments),
                       ),
                       keyboardType: TextInputType.number,
                     ),
                     const SizedBox(height: 16),
                     
                     SizedBox(
                       width: double.infinity,
                       child: ElevatedButton.icon(
                         onPressed: _saveKhairatSettings,
                         icon: const Icon(Icons.save),
                         label: const Text('Simpan Tetapan'),
                       ),
                     ),
                   ],
                 ),
               ),
             ),
             
             const SizedBox(height: 24),
             
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceBetween,
               children: [
                 Text(
                   'Ahli Khairat (${khairatMembers.length})',
                   style: Theme.of(context).textTheme.titleLarge,
                 ),
                 ElevatedButton.icon(
                   onPressed: _exportKhairatList,
                   icon: const Icon(Icons.download),
                   label: const Text('Eksport CSV'),
                 ),
               ],
             ),
             
             const SizedBox(height: 16),
             
             if (khairatMembers.isEmpty)
               const Center(
                 child: Padding(
                   padding: EdgeInsets.all(32),
                   child: Text('Tiada ahli khairat berdaftar'),
                 ),
               )
             else
               ListView.builder(
                 shrinkWrap: true,
                 physics: const NeverScrollableScrollPhysics(),
                 itemCount: khairatMembers.length,
                 itemBuilder: (context, index) {
                   final member = khairatMembers[index];
                   return Card(
                     margin: const EdgeInsets.only(bottom: 8),
                     child: ListTile(
                       leading: CircleAvatar(
                         child: Text(member.name[0].toUpperCase()),
                       ),
                       title: Text(member.name),
                       subtitle: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Text('IC: ${_qariahService.formatMalaysianIC(member.icNumber ?? '')}'),
                           Text('Sertai: ${DateFormat('dd/MM/yyyy').format(member.khairatJoinDate ?? member.registrationDate)}'),
                           Text('Yuran: RM${member.khairatAmount?.toStringAsFixed(2) ?? '0.00'}'),
                         ],
                       ),
                       trailing: PopupMenuButton<String>(
                         onSelected: (value) {
                           switch (value) {
                             case 'payment':
                               _recordKhairatPayment(member);
                               break;
                             case 'remove':
                               _removeFromKhairat(member);
                               break;
                           }
                         },
                         itemBuilder: (context) => [
                           const PopupMenuItem(
                             value: 'payment',
                             child: ListTile(
                               leading: Icon(Icons.payment),
                               title: Text('Rekod Bayaran'),
                               contentPadding: EdgeInsets.zero,
                             ),
                           ),
                           const PopupMenuItem(
                             value: 'remove',
                             child: ListTile(
                               leading: Icon(Icons.remove_circle, color: Colors.red),
                               title: Text('Keluarkan', style: TextStyle(color: Colors.red)),
                               contentPadding: EdgeInsets.zero,
                             ),
                           ),
                         ],
                       ),
                     ),
                   );
                 },
               ),
           ],
         ),
       );
     },
   );
 }
 
 Widget _buildStatisticsTab() {
   return StreamBuilder<List<Qariah>>(
     stream: _qariahService.qariahStream,
     builder: (context, snapshot) {
       if (!snapshot.hasData) {
         return const Center(child: CircularProgressIndicator());
       }
       
       final qariahList = snapshot.data!
           .where((q) => q.masjidId == _currentMasjid?.id)
           .toList();
       
       final verifiedCount = qariahList
           .where((q) => q.verificationStatus == VerificationStatus.verified)
           .length;
       final pendingCount = qariahList
           .where((q) => q.verificationStatus == VerificationStatus.pending)
           .length;
       final khairatCount = qariahList
           .where((q) => q.isKhairatMember)
           .length;
       final wargaEmasCount = qariahList
           .where((q) => q.isWargaEmas)
           .length;
       
       final maleCount = qariahList
           .where((q) => q.gender == 'Lelaki')
           .length;
       final femaleCount = qariahList
           .where((q) => q.gender == 'Perempuan')
           .length;
       
       return SingleChildScrollView(
         padding: const EdgeInsets.all(16),
         child: Column(
           crossAxisAlignment: CrossAxisAlignment.start,
           children: [
             Text(
               'Statistik Masjid',
               style: Theme.of(context).textTheme.headlineSmall,
             ),
             const SizedBox(height: 16),
             
             // Summary cards
             GridView.count(
               shrinkWrap: true,
               physics: const NeverScrollableScrollPhysics(),
               crossAxisCount: 2,
               childAspectRatio: 1.5,
               crossAxisSpacing: 12,
               mainAxisSpacing: 12,
               children: [
                 _buildStatCard(
                   'Jumlah Qariah',
                   qariahList.length.toString(),
                   Icons.people,
                   Colors.blue,
                 ),
                 _buildStatCard(
                   'Disahkan',
                   verifiedCount.toString(),
                   Icons.verified_user,
                   Colors.green,
                 ),
                 _buildStatCard(
                   'Menunggu',
                   pendingCount.toString(),
                   Icons.pending_actions,
                   Colors.orange,
                 ),
                 _buildStatCard(
                   'Ahli Khairat',
                   khairatCount.toString(),
                   Icons.volunteer_activism,
                   Colors.purple,
                 ),
                 _buildStatCard(
                   'Warga Emas',
                   wargaEmasCount.toString(),
                   Icons.elderly,
                   Colors.amber,
                 ),
                 _buildStatCard(
                   'Pegawai/AJK',
                   _ajkMembers.length.toString(),
                   Icons.badge,
                   Colors.teal,
                 ),
               ],
             ),
             
             const SizedBox(height: 24),
             
             // Gender distribution
             Card(
               child: Padding(
                 padding: const EdgeInsets.all(16),
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       'Taburan Jantina',
                       style: Theme.of(context).textTheme.titleMedium,
                     ),
                     const SizedBox(height: 16),
                     
                     Row(
                       children: [
                         Expanded(
                           child: _buildGenderStat('Lelaki', maleCount, Colors.blue),
                         ),
                         const SizedBox(width: 16),
                         Expanded(
                           child: _buildGenderStat('Perempuan', femaleCount, Colors.pink),
                         ),
                       ],
                     ),
                   ],
                 ),
               ),
             ),
             
             const SizedBox(height: 16),
             
             // Export button
             SizedBox(
               width: double.infinity,
               child: ElevatedButton.icon(
                 onPressed: _exportStatistics,
                 icon: const Icon(Icons.file_download),
                 label: const Text('Eksport Laporan Lengkap'),
               ),
             ),
           ],
         ),
       );
     },
   );
 }
 
 Widget _buildSystemTab() {
   return SingleChildScrollView(
     padding: const EdgeInsets.all(16),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         // Excel sync section
         _buildExcelSyncSection(),
         
         const SizedBox(height: 16),

         // Google Drive sync section
         _buildGoogleDriveSyncSection(),

         const SizedBox(height: 16),
         
         Card(
           child: ListTile(
             leading: const Icon(Icons.backup),
             title: const Text('Backup Data'),
             subtitle: const Text('Simpan salinan data ke peranti'),
             trailing: const Icon(Icons.chevron_right),
             onTap: _backupData,
           ),
         ),
         
         const SizedBox(height: 8),
         
         Card(
           child: ListTile(
             leading: const Icon(Icons.restore),
             title: const Text('Restore Data'),
             subtitle: const Text('Pulihkan data dari fail backup'),
             trailing: const Icon(Icons.chevron_right),
             onTap: _restoreData,
           ),
         ),
         
         const SizedBox(height: 8),
         
         Card(
           child: ListTile(
             leading: const Icon(Icons.cleaning_services),
             title: const Text('Bersihkan Data'),
             subtitle: const Text('Padam semua data qariah'),
             trailing: const Icon(Icons.chevron_right),
             onTap: _clearData,
           ),
         ),
         
         const SizedBox(height: 8),
         
         Card(
           child: ListTile(
             leading: const Icon(Icons.swap_horiz),
             title: const Text('Tukar Masjid'),
             subtitle: Text(_currentMasjid?.name ?? 'Tiada masjid dipilih'),
             trailing: const Icon(Icons.chevron_right),
             onTap: () async {
               await Navigator.of(context).push(
                 MaterialPageRoute(
                   builder: (context) => const MasjidSelectionScreen(),
                 ),
               );
               _loadData();
             },
           ),
         ),
         
         const SizedBox(height: 24),
         
         Card(
           color: Colors.red.shade50,
           child: ListTile(
             leading: Icon(Icons.delete_forever, color: Colors.red.shade700),
             title: Text(
               'Padam Masjid',
               style: TextStyle(color: Colors.red.shade700),
             ),
             subtitle: const Text('Tindakan ini tidak boleh dibatalkan'),
             onTap: _deleteMasjid,
           ),
         ),
         
         const SizedBox(height: 24),
         
         // App info
         Card(
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Text(
                   'Maklumat Aplikasi',
                   style: Theme.of(context).textTheme.titleMedium,
                 ),
                 const SizedBox(height: 8),
                 const Text('Versi: 1.0.0'),
                 const Text('Pembangunan: Masjidku Team'),
                 const SizedBox(height: 8),
                 Text(
                   'Untuk bantuan, hubungi sokongan@masjidku.my',
                   style: TextStyle(color: Colors.grey[600]),
                 ),
               ],
             ),
           ),
         ),
       ],
     ),
   );
 }
 
 Widget _buildExcelSyncSection() {
   return Card(
     child: Padding(
       padding: const EdgeInsets.all(16),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           Row(
             children: [
               Icon(
                 Icons.table_chart,
                 color: Theme.of(context).colorScheme.primary,
               ),
               const SizedBox(width: 8),
               Text(
                 'Excel Database Sync',
                 style: Theme.of(context).textTheme.titleLarge?.copyWith(
                   fontWeight: FontWeight.bold,
                 ),
               ),
             ],
           ),
           const SizedBox(height: 16),
           
           const Text(
             'Kongsi data masjid menggunakan Excel. Mudah untuk backup, '
             'audit dan kongsi dengan masjid lain tanpa perlu internet.',
             style: TextStyle(fontSize: 14),
           ),
           
           const SizedBox(height: 16),
           
           Row(
             mainAxisAlignment: MainAxisAlignment.spaceEvenly,
             children: [
               ElevatedButton.icon(
                 onPressed: () async {
                   String status = '';
                   
                   final dialogContext = context;
                   showDialog(
                     context: dialogContext,
                     barrierDismissible: false,
                     builder: (BuildContext context) => AlertDialog(
                       title: const Text('Export ke Excel'),
                       content: StatefulBuilder(
                         builder: (BuildContext context, StateSetter setDialogState) => Column(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             Text(status),
                             const SizedBox(height: 16),
                             if (status.isNotEmpty)
                               const CircularProgressIndicator(),
                           ],
                         ),
                       ),
                     ),
                   );
                   
                   final success = await _excelService.exportToExcel(
                     onStatus: (msg) {
                       if (mounted) {
                         setState(() => status = msg);
                       }
                     },
                     masjidId: _currentMasjid?.id,
                   );
                   
                   if (mounted) {
                     Navigator.pop(dialogContext);
                     
                     _showSnackBar(
                       success ? 'Excel berjaya dieksport' : 'Gagal eksport Excel',
                       isError: !success,
                     );
                   }
                 },
                 icon: const Icon(Icons.upload_file),
                 label: const Text('Export Excel'),
               ),
               
               ElevatedButton.icon(
                 onPressed: () async {
                   String status = '';
                   double progress = 0;
                   
                   final dialogContext = context;
                   showDialog(
                     context: dialogContext,
                     barrierDismissible: false,
                     builder: (BuildContext context) => AlertDialog(
                       title: const Text('Import dari Excel'),
                       content: StatefulBuilder(
                         builder: (BuildContext context, StateSetter setDialogState) => Column(
                           mainAxisSize: MainAxisSize.min,
                           children: [
                             Text(status),
                             const SizedBox(height: 16),
                             LinearProgressIndicator(value: progress),
                           ],
                         ),
                       ),
                     ),
                   );
                   
                   final success = await _excelService.importFromExcel(
                     onStatus: (msg) {
                       if (mounted) {
                         setState(() => status = msg);
                       }
                     },
                     onProgress: (p) {
                       if (mounted) {
                         setState(() => progress = p);
                       }
                     },
                   );
                   
                   if (mounted) {
                     Navigator.pop(dialogContext);
                     
                     if (success) {
                       _loadData(); // Refresh data
                     }
                     
                     _showSnackBar(
                       success ? 'Excel berjaya diimport' : 'Gagal import Excel',
                       isError: !success,
                     );
                   }
                 },
                 icon: const Icon(Icons.download),
                 label: const Text('Import Excel'),
               ),
             ],
           ),
           
           const SizedBox(height: 16),
           
           Container(
             padding: const EdgeInsets.all(12),
             decoration: BoxDecoration(
               color: Colors.green.withOpacity(0.1),
               borderRadius: BorderRadius.circular(8),
             ),
             child: const Row(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 Icon(Icons.info_outline, color: Colors.green),
                 SizedBox(width: 8),
                 Expanded(
                   child: Text(
                     'Excel boleh dikongsi melalui WhatsApp, email atau '
                     'simpan di Google Drive untuk backup automatik.',
                     style: TextStyle(fontSize: 12),
                   ),
                 ),
               ],
             ),
           ),
         ],
       ),
     ),
   );
 }

 Widget _buildGoogleDriveSyncSection() {
   return Card(
     child: Padding(
       padding: const EdgeInsets.all(16),
       child: Column(
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           Row(
             children: [
               Icon(
                 Icons.cloud_sync,
                 color: Theme.of(context).colorScheme.primary,
               ),
               const SizedBox(width: 8),
               Text(
                 'Google Drive Sync',
                 style: Theme.of(context).textTheme.titleLarge?.copyWith(
                   fontWeight: FontWeight.bold,
                 ),
               ),
             ],
           ),
           const SizedBox(height: 16),
           
           StreamBuilder<SyncState>(
             stream: _storageService.driveService.syncStateStream,
             builder: (context, snapshot) {
               final isConnected = _storageService.driveService.isSignedIn;
               final syncState = snapshot.data ?? SyncState.idle;
               
               return Column(
                 crossAxisAlignment: CrossAxisAlignment.start,
                 children: [
                   ListTile(
                     leading: Icon(
                       isConnected ? Icons.cloud_done : Icons.cloud_off,
                       color: isConnected ? Colors.green : Colors.grey,
                     ),
                     title: Text(
                       isConnected 
                           ? 'Connected to ${_storageService.driveService.userEmail}' 
                           : 'Not connected to Google Drive',
                     ),
                     subtitle: Text(
                       isConnected 
                           ? 'Auto-sync enabled' 
                           : 'Connect to enable cloud backup',
                     ),
                     trailing: isConnected
                         ? TextButton(
                             onPressed: () async {
                               await _storageService.disableGoogleDrive();
                               setState(() {});
                             },
                             child: const Text('Disconnect'),
                           )
                         : ElevatedButton(
                             onPressed: () async {
                               final success = await _storageService.enableGoogleDrive();
                               if (success) {
                                 _showSnackBar('Google Drive connected successfully');
                               } else {
                                 _showSnackBar('Failed to connect Google Drive', isError: true);
                               }
                               setState(() {});
                             },
                             child: const Text('Connect'),
                           ),
                   ),
                   
                   if (isConnected) ...[
                     const Divider(),
                     
                     // Sync status
                     Padding(
                       padding: const EdgeInsets.symmetric(horizontal: 16),
                       child: Row(
                         mainAxisAlignment: MainAxisAlignment.spaceBetween,
                         children: [
                           Text(
                             'Sync Status:',
                             style: Theme.of(context).textTheme.bodyMedium,
                           ),
                           Chip(
                             label: Text(_getSyncStateText(syncState)),
                             backgroundColor: _getSyncStateColor(syncState),
                           ),
                         ],
                       ),
                     ),
                     
                     const SizedBox(height: 16),
                     
                     // Manual sync button
                     Padding(
                       padding: const EdgeInsets.symmetric(horizontal: 16),
                       child: SizedBox(
                         width: double.infinity,
                         child: ElevatedButton.icon(
                           onPressed: syncState == SyncState.syncing
                               ? null
                               : () async {
                                   await _storageService.syncWithGoogleDrive(
                                     onStatus: (status) {
                                       _showSnackBar(status);
                                     },
                                   );
                                 },
                           icon: syncState == SyncState.syncing
                               ? const SizedBox(
                                   width: 16,
                                   height: 16,
                                   child: CircularProgressIndicator(
                                     strokeWidth: 2,
                                   ),
                                 )
                               : const Icon(Icons.sync),
                           label: Text(
                             syncState == SyncState.syncing
                                 ? 'Syncing...'
                                 : 'Sync Now',
                           ),
                         ),
                       ),
                     ),
                   ],
                   
                   const SizedBox(height: 16),
                   
                   Container(
                     padding: const EdgeInsets.all(12),
                     decoration: BoxDecoration(
                       color: Colors.blue.withOpacity(0.1),
                       borderRadius: BorderRadius.circular(8),
                     ),
                     child: const Row(
                       crossAxisAlignment: CrossAxisAlignment.start,
                       children: [
                         Icon(Icons.info_outline, color: Colors.blue),
                         SizedBox(width: 8),
                         Expanded(
                           child: Text(
                             'Google Drive sync ensures your data is backed up '
                             'and synchronized across all devices in real-time.',
                             style: TextStyle(fontSize: 12),
                           ),
                         ),
                       ],
                     ),
                   ),
                 ],
               );
             },
           ),
         ],
       ),
     ),
   );
 }

 String _getSyncStateText(SyncState state) {
   switch (state) {
     case SyncState.idle:
       return 'Ready';
     case SyncState.authenticating:
       return 'Authenticating';
     case SyncState.syncing:
       return 'Syncing';
     case SyncState.uploading:
       return 'Uploading';
     case SyncState.downloading:
       return 'Downloading';
     case SyncState.error:
       return 'Error';
   }
 }

 Color _getSyncStateColor(SyncState state) {
   switch (state) {
     case SyncState.idle:
       return Colors.green.shade100;
     case SyncState.authenticating:
     case SyncState.syncing:
     case SyncState.uploading:
     case SyncState.downloading:
       return Colors.blue.shade100;
     case SyncState.error:
       return Colors.red.shade100;
   }
 }
 
 Widget _buildDeveloperTab() {
   return DefaultTabController(
     length: 3,
     child: Column(
       children: [
         const TabBar(
           tabs: [
             Tab(text: 'Audit Qariah'),
             Tab(text: 'Pendaftaran Mencurigakan'),
             Tab(text: 'Statistik Global'),
           ],
         ),
         Expanded(
           child: TabBarView(
             children: [
               AuditQariahTab(masjidId: _currentMasjid?.id),
               PendaftaranMencurigakanTab(masjidId: _currentMasjid?.id),
               StatistikGlobalTab(masjidId: _currentMasjid?.id),
             ],
           ),
         ),
       ],
     ),
   );
 }
 
 // Helper widgets
 Widget _buildInfoRow(String label, String value) {
   return Padding(
     padding: const EdgeInsets.symmetric(vertical: 4),
     child: Row(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         SizedBox(
           width: 100,
           child: Text(
             '$label:',
             style: const TextStyle(fontWeight: FontWeight.bold),
           ),
         ),
         Expanded(child: Text(value)),
       ],
     ),
   );
 }
 
 Widget _buildStatCard(String title, String value, IconData icon, Color color) {
   return Card(
     child: Padding(
       padding: const EdgeInsets.all(16),
       child: Column(
         mainAxisAlignment: MainAxisAlignment.center,
         children: [
           Icon(icon, size: 32, color: color),
           const SizedBox(height: 8),
           Text(
             value,
             style: Theme.of(context).textTheme.headlineMedium?.copyWith(
               fontWeight: FontWeight.bold,
               color: color,
             ),
           ),
           Text(
             title,
             style: Theme.of(context).textTheme.bodySmall,
             textAlign: TextAlign.center,
           ),
         ],
       ),
     ),
   );
 }
 
 Widget _buildGenderStat(String gender, int count, Color color) {
   return Column(
     children: [
       Icon(
         gender == 'Lelaki' ? Icons.male : Icons.female,
         size: 48,
         color: color,
       ),
       const SizedBox(height: 8),
       Text(
         count.toString(),
         style: Theme.of(context).textTheme.headlineMedium?.copyWith(
           fontWeight: FontWeight.bold,
           color: color,
         ),
       ),
       Text(gender),
     ],
   );
 }

 // Actions
 Future<void> _pickMasjidImage() async {
   final image_picker.ImageSource? source = await showDialog<image_picker.ImageSource>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Pilih Sumber Gambar'),
       content: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           ListTile(
             leading: const Icon(Icons.camera_alt),
             title: const Text('Kamera'),
             onTap: () => Navigator.pop(context, image_picker.ImageSource.camera),
           ),
           ListTile(
             leading: const Icon(Icons.photo_library),
             title: const Text('Galeri'),
             onTap: () => Navigator.pop(context, image_picker.ImageSource.gallery),
           ),
         ],
       ),
     ),
   );

   if (source == null) return;

   try {
     final image_picker.XFile? image = await _imagePicker.pickImage(
       source: source,
       maxWidth: 1024,
       maxHeight: 1024,
       imageQuality: 85,
     );

     if (image != null) {
       MediaMetadata? savedPath;
       
       // Save image based on platform
       if (kIsWeb) {
         // For web, we need to handle differently
         _showSnackBar('Upload gambar pada platform web dalam pembangunan');
         return;
       } else {
         // Mobile platform
         savedPath = await _mediaService.saveImage(
           image,
           masjidId: _currentMasjid!.id,
         );
       }

       if (savedPath != null) {
         // Update masjid with local image path
         final updatedMasjid = Masjid(
           id: _currentMasjid!.id,
           name: _currentMasjid!.name,
           imagePath: kIsWeb ? null : savedPath.path,
           imageUrl: _currentMasjid!.imageUrl,
           address: _currentMasjid!.address,
           postcode: _currentMasjid!.postcode,
           state: _currentMasjid!.state,
           latitude: _currentMasjid!.latitude,
           longitude: _currentMasjid!.longitude,
           adminPassword: _currentMasjid!.adminPassword,
           qariahCode: _currentMasjid!.qariahCode,
           metadata: _currentMasjid!.metadata,
         );

         await _masjidService.updateMasjid(_currentMasjid!.id, updatedMasjid);
         _currentMasjid = updatedMasjid;
         
         setState(() {});
         _showSnackBar('Gambar masjid telah dikemaskini');
       }
     }
   } catch (e) {
     _showSnackBar('Gagal memuat naik gambar: $e', isError: true);
   }
 }
 
 Future<void> _saveMasjidInfo() async {
   if (_masjidNameController.text.trim().isEmpty) {
     _showSnackBar('Nama masjid tidak boleh kosong', isError: true);
     return;
   }
   
   final updatedMasjid = Masjid(
     id: _currentMasjid!.id,
     name: _masjidNameController.text.trim(),
     imageUrl: _masjidImageController.text.trim().isEmpty ? null : _masjidImageController.text.trim(),
     imagePath: _currentMasjid!.imagePath,
     address: _currentMasjid!.address,
     postcode: _currentMasjid!.postcode,
     state: _currentMasjid!.state,
     latitude: _currentMasjid!.latitude,
     longitude: _currentMasjid!.longitude,
     adminPassword: _currentMasjid!.adminPassword,
     qariahCode: _currentMasjid!.qariahCode,
     metadata: _currentMasjid!.metadata,
   );
   
   await _masjidService.updateMasjid(_currentMasjid!.id, updatedMasjid);
   
   await _adminService.logActivity(
     action: 'UPDATE_MASJID',
     details: 'Kemaskini maklumat masjid',
     masjidId: _currentMasjid!.id,
   );
   
   _showSnackBar('Maklumat masjid telah dikemaskini');
 }
 
 Future<void> _editQariahCode() async {
   final controller = TextEditingController(text: _currentMasjid!.qariahCode);
   
   final result = await showDialog<String>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Tetapkan Kod Qariah'),
       content: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           const Text(
             'Kod qariah diperlukan untuk pendaftaran ahli qariah baru',
             style: TextStyle(fontSize: 14),
           ),
           const SizedBox(height: 16),
           TextField(
             controller: controller,
             decoration: const InputDecoration(
               labelText: 'Kod Qariah',
               hintText: 'Cth: MAS2025',
             ),
             textCapitalization: TextCapitalization.characters,
           ),
         ],
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () => Navigator.pop(context, controller.text.trim()),
           child: const Text('Simpan'),
         ),
       ],
     ),
   );
   
   if (result != null) {
     final updatedMasjid = Masjid(
       id: _currentMasjid!.id,
       name: _currentMasjid!.name,
       imageUrl: _currentMasjid!.imageUrl,
       imagePath: _currentMasjid!.imagePath,
       address: _currentMasjid!.address,
       postcode: _currentMasjid!.postcode,
       state: _currentMasjid!.state,
       latitude: _currentMasjid!.latitude,
       longitude: _currentMasjid!.longitude,
       adminPassword: _currentMasjid!.adminPassword,
       qariahCode: result.isEmpty ? null : result,
       metadata: _currentMasjid!.metadata,
     );
     
     await _masjidService.updateMasjid(_currentMasjid!.id, updatedMasjid);
     _currentMasjid = updatedMasjid;
     
     setState(() {});
     _showSnackBar('Kod qariah telah dikemaskini');
   }
 }
 
 Future<void> _changeAdminPassword() async {
   final currentPasswordController = TextEditingController();
   final newPasswordController = TextEditingController();
   final confirmPasswordController = TextEditingController();
   
   final result = await showDialog<bool>(
     context: context,
     barrierDismissible: false,
     builder: (context) => AlertDialog(
       title: const Text('Tukar Kata Laluan Admin'),
       content: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           TextField(
             controller: currentPasswordController,
             decoration: const InputDecoration(
               labelText: 'Kata Laluan Semasa',
               prefixIcon: Icon(Icons.lock_outline),
             ),
             obscureText: true,
           ),
           const SizedBox(height: 16),
           TextField(
             controller: newPasswordController,
             decoration: const InputDecoration(
               labelText: 'Kata Laluan Baru',
               prefixIcon: Icon(Icons.lock),
             ),
             obscureText: true,
           ),
           const SizedBox(height: 16),
           TextField(
             controller: confirmPasswordController,
             decoration: const InputDecoration(
               labelText: 'Sahkan Kata Laluan Baru',
               prefixIcon: Icon(Icons.lock),
             ),
             obscureText: true,
           ),
         ],
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () {
             if (currentPasswordController.text != _currentMasjid!.adminPassword &&
                 currentPasswordController.text != MasjidService.MASTER_PASSWORD) {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(
                   content: Text('Kata laluan semasa tidak betul'),
                   backgroundColor: Colors.red,
                 ),
               );
               return;
             }
             
             if (newPasswordController.text.length < 6) {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(
                   content: Text('Kata laluan baru terlalu pendek'),
                   backgroundColor: Colors.red,
                 ),
               );
               return;
             }
             
             if (newPasswordController.text != confirmPasswordController.text) {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(
                   content: Text('Kata laluan tidak sepadan'),
                   backgroundColor: Colors.red,
                 ),
               );
               return;
             }
             
             Navigator.pop(context, true);
           },
           child: const Text('Tukar'),
         ),
       ],
     ),
   );
   
   if (result == true) {
     final updatedMasjid = Masjid(
       id: _currentMasjid!.id,
       name: _currentMasjid!.name,
       imageUrl: _currentMasjid!.imageUrl,
       imagePath: _currentMasjid!.imagePath,
       address: _currentMasjid!.address,
       postcode: _currentMasjid!.postcode,
       state: _currentMasjid!.state,
       latitude: _currentMasjid!.latitude,
       longitude: _currentMasjid!.longitude,
       adminPassword: newPasswordController.text,
       qariahCode: _currentMasjid!.qariahCode,
       metadata: _currentMasjid!.metadata,
     );
     
     await _masjidService.updateMasjid(_currentMasjid!.id, updatedMasjid);
     
     await _adminService.logActivity(
       action: 'CHANGE_PASSWORD',
       details: 'Tukar kata laluan admin',
       masjidId: _currentMasjid!.id,
     );
     
     _showSnackBar('Kata laluan telah dikemaskini');
   }
 }
 
 Future<void> _addAJKMember() async {
   final nameController = TextEditingController();
   final positionController = TextEditingController();
   final phoneController = TextEditingController();
   File? selectedImage;
   
   final result = await showDialog<AJKMember>(
     context: context,
     barrierDismissible: false,
     builder: (context) => StatefulBuilder(
       builder: (context, setDialogState) => AlertDialog(
         title: const Text('Tambah Pegawai/AJK'),
         content: SingleChildScrollView(
           child: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               // Photo selector
               GestureDetector(
                 onTap: () async {
                   if (kIsWeb) {
                     ScaffoldMessenger.of(context).showSnackBar(
                       const SnackBar(
                         content: Text('Upload gambar pada platform web dalam pembangunan'),
                       ),
                     );
                     return;
                   }
                   
                   final image_picker.ImageSource? source = await showDialog<image_picker.ImageSource>(
                     context: context,
                     builder: (ctx) => AlertDialog(
                       title: const Text('Pilih Sumber Gambar'),
                       content: Column(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           ListTile(
                             leading: const Icon(Icons.camera_alt),
                             title: const Text('Kamera'),
                             onTap: () => Navigator.pop(ctx, image_picker.ImageSource.camera),
                           ),
                           ListTile(
                             leading: const Icon(Icons.photo_library),
                             title: const Text('Galeri'),
                             onTap: () => Navigator.pop(ctx, image_picker.ImageSource.gallery),
                           ),
                         ],
                       ),
                     ),
                   );

                   if (source != null) {
                     final image_picker.XFile? image = await _imagePicker.pickImage(
                       source: source,
                       maxWidth: 512,
                       maxHeight: 512,
                       imageQuality: 80,
                     );

                     if (image != null) {
                       setDialogState(() {
                         selectedImage = File(image.path);
                       });
                     }
                   }
                 },
                 child: Container(
                   width: 100,
                   height: 100,
                   decoration: BoxDecoration(
                     shape: BoxShape.circle,
                     color: Colors.grey[200],
                     border: Border.all(color: Colors.grey),
                   ),
                   child: selectedImage != null && !kIsWeb
                       ? ClipOval(
                           child: Image.file(
                             selectedImage!,
                             fit: BoxFit.cover,
                           ),
                         )
                       : const Icon(Icons.add_a_photo, size: 40, color: Colors.grey),
                 ),
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: nameController,
                 decoration: const InputDecoration(
                   labelText: 'Nama *',
                   prefixIcon: Icon(Icons.person),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: positionController,
                 decoration: const InputDecoration(
                   labelText: 'Jawatan *',
                   prefixIcon: Icon(Icons.badge),
                   hintText: 'Cth: Pengerusi, Bendahari',
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: phoneController,
                 decoration: const InputDecoration(
                   labelText: 'No. Telefon *',
                   prefixIcon: Icon(Icons.phone),
                 ),
                 keyboardType: TextInputType.phone,
               ),
             ],
           ),
         ),
         actions: [
           TextButton(
             onPressed: () => Navigator.pop(context),
             child: const Text('Batal'),
           ),
           ElevatedButton(
             onPressed: () async {
               if (nameController.text.isEmpty ||
                   positionController.text.isEmpty ||
                   phoneController.text.isEmpty) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(
                     content: Text('Sila isi semua maklumat'),
                     backgroundColor: Colors.red,
                   ),
                 );
                 return;
               }
               
               String? imagePath;
               if (selectedImage != null && !kIsWeb) {
                 final metadata = await _mediaService.saveImage(
                   image_picker.XFile(selectedImage!.path),
                   masjidId: _currentMasjid!.id,
                 );
                 imagePath = metadata?.path;
               }
               
               Navigator.pop(
                 context,
                 AJKMember(
                   name: nameController.text.trim(),
                   position: positionController.text.trim(),
                   phoneNumber: phoneController.text.trim(),
                   imagePath: imagePath,
                   displayOrder: _ajkMembers.length,
                 ),
               );
             },
             child: const Text('Tambah'),
           ),
         ],
       ),
     ),
   );
   
   if (result != null) {
     await _masjidService.addAJKMember(_currentMasjid!.id, result);
     _ajkMembers = await _masjidService.getAJKMembers(_currentMasjid!.id);
     setState(() {});
     _showSnackBar('Pegawai/AJK telah ditambah');
   }
 }
 
 Future<void> _editAJKMember(AJKMember member) async {
   final nameController = TextEditingController(text: member.name);
   final positionController = TextEditingController(text: member.position);
   final phoneController = TextEditingController(text: member.phoneNumber);
   File? selectedImage;
   String? currentImagePath = member.imagePath;
   
   final result = await showDialog<AJKMember>(
     context: context,
     barrierDismissible: false,
     builder: (context) => StatefulBuilder(
       builder: (context, setDialogState) => AlertDialog(
         title: const Text('Edit Pegawai/AJK'),
         content: SingleChildScrollView(
           child: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               // Photo selector
               GestureDetector(
                 onTap: () async {
                   if (kIsWeb) {
                     ScaffoldMessenger.of(context).showSnackBar(
                       const SnackBar(
                         content: Text('Upload gambar pada platform web dalam pembangunan'),
                       ),
                     );
                     return;
                   }
                   
                   final image_picker.ImageSource? source = await showDialog<image_picker.ImageSource>(
                     context: context,
                     builder: (ctx) => AlertDialog(
                       title: const Text('Pilih Sumber Gambar'),
                       content: Column(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           ListTile(
                             leading: const Icon(Icons.camera_alt),
                             title: const Text('Kamera'),
                             onTap: () => Navigator.pop(ctx, image_picker.ImageSource.camera),
                           ),
                           ListTile(
                             leading: const Icon(Icons.photo_library),
                             title: const Text('Galeri'),
                             onTap: () => Navigator.pop(ctx, image_picker.ImageSource.gallery),
                           ),
                         ],
                       ),
                     ),
                   );

                   if (source != null) {
                     final image_picker.XFile? image = await _imagePicker.pickImage(
                       source: source,
                       maxWidth: 512,
                       maxHeight: 512,
                       imageQuality: 80,
                     );

                     if (image != null) {
                       setDialogState(() {
                         selectedImage = File(image.path);
                       });
                     }
                   }
                 },
                 child: Container(
                   width: 100,
                   height: 100,
                   decoration: BoxDecoration(
                     shape: BoxShape.circle,
                     color: Colors.grey[200],
                     border: Border.all(color: Colors.grey),
                   ),
                   child: _buildAJKEditImage(selectedImage, currentImagePath, member),
                 ),
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: nameController,
                 decoration: const InputDecoration(
                   labelText: 'Nama *',
                   prefixIcon: Icon(Icons.person),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: positionController,
                 decoration: const InputDecoration(
                   labelText: 'Jawatan *',
                   prefixIcon: Icon(Icons.badge),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               TextField(
                 controller: phoneController,
                 decoration: const InputDecoration(
                   labelText: 'No. Telefon *',
                   prefixIcon: Icon(Icons.phone),
                 ),
                 keyboardType: TextInputType.phone,
               ),
             ],
           ),
         ),
         actions: [
           TextButton(
             onPressed: () => Navigator.pop(context),
             child: const Text('Batal'),
           ),
           ElevatedButton(
             onPressed: () async {
               if (nameController.text.isEmpty ||
                   positionController.text.isEmpty ||
                   phoneController.text.isEmpty) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(
                     content: Text('Sila isi semua maklumat'),
                     backgroundColor: Colors.red,
                   ),
                 );
                 return;
               }
               
               String? imagePath = currentImagePath;
               if (selectedImage != null && !kIsWeb) {
                 final metadata = await _mediaService.saveImage(
                   image_picker.XFile(selectedImage!.path),
                   masjidId: _currentMasjid!.id,
                 );
                 imagePath = metadata?.path;
               }
               
               Navigator.pop(
                 context,
                 AJKMember(
                   id: member.id,
                   name: nameController.text.trim(),
                   position: positionController.text.trim(),
                   phoneNumber: phoneController.text.trim(),
                   imageUrl: member.imageUrl,
                   imagePath: imagePath,
                   displayOrder: member.displayOrder,
                 ),
               );
             },
             child: const Text('Simpan'),
           ),
         ],
       ),
     ),
   );
   
   if (result != null) {
     await _masjidService.updateAJKMember(_currentMasjid!.id, result.id, result);
     _ajkMembers = await _masjidService.getAJKMembers(_currentMasjid!.id);
     setState(() {});
     _showSnackBar('Maklumat Pegawai/AJK telah dikemaskini');
   }
 }
 
 // Web-compatible AJK edit image builder
 Widget _buildAJKEditImage(File? selectedImage, String? currentImagePath, AJKMember member) {
   if (selectedImage != null && !kIsWeb) {
     return ClipOval(
       child: Image.file(
         selectedImage,
         fit: BoxFit.cover,
       ),
     );
   } else if (currentImagePath != null && !kIsWeb) {
     return ClipOval(
       child: Image.file(
         File(currentImagePath),
         fit: BoxFit.cover,
         errorBuilder: (context, error, stackTrace) {
           return _buildAJKNetworkImage(member);
         },
       ),
     );
   } else if (member.imageUrl != null) {
     return _buildAJKNetworkImage(member);
   }
   
   return const Icon(Icons.add_a_photo, size: 40, color: Colors.grey);
 }
 
 Widget _buildAJKNetworkImage(AJKMember member) {
   if (member.imageUrl != null) {
     return ClipOval(
       child: Image.network(
         member.imageUrl!,
         fit: BoxFit.cover,
         errorBuilder: (context, error, stackTrace) {
           return const Icon(Icons.add_a_photo, size: 40, color: Colors.grey);
         },
       ),
     );
   }
   return const Icon(Icons.add_a_photo, size: 40, color: Colors.grey);
 }
 
 Future<void> _deleteAJKMember(AJKMember member) async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Padam Pegawai/AJK?'),
       content: Text('Adakah anda pasti untuk memadam ${member.name}?'),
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
     await _masjidService.deleteAJKMember(_currentMasjid!.id, member.id);
     _ajkMembers = await _masjidService.getAJKMembers(_currentMasjid!.id);
     setState(() {});
     _showSnackBar('Pegawai/AJK telah dipadam');
   }
 }
 
 void _reorderAJK(int oldIndex, int newIndex) async {
   if (oldIndex < newIndex) {
     newIndex -= 1;
   }
   
   final item = _ajkMembers.removeAt(oldIndex);
   _ajkMembers.insert(newIndex, item);
   
   // Update display order
   for (int i = 0; i < _ajkMembers.length; i++) {
     final updated = AJKMember(
       id: _ajkMembers[i].id,
       name: _ajkMembers[i].name,
       position: _ajkMembers[i].position,
       phoneNumber: _ajkMembers[i].phoneNumber,
       imageUrl: _ajkMembers[i].imageUrl,
       imagePath: _ajkMembers[i].imagePath,
       displayOrder: i,
     );
     
     await _masjidService.updateAJKMember(_currentMasjid!.id, updated.id, updated);
   }
   
   setState(() {});
 }
 
 Future<void> _verifyQariah(Qariah qariah) async {
   final verified = Qariah(
     id: qariah.id,
     name: qariah.name,
     phoneNumber: qariah.phoneNumber,
     icNumber: qariah.icNumber,
     address: qariah.address,
     gender: qariah.gender,
     birthDate: qariah.birthDate,
     postcode: qariah.postcode,
     state: qariah.state,
     masjidId: qariah.masjidId,
     familyHeadId: qariah.familyHeadId,
     familyMemberIds: qariah.familyMemberIds,
     verificationStatus: VerificationStatus.verified,
     verifiedAt: DateTime.now(),
     verifiedBy: 'admin',
     isKhairatMember: qariah.isKhairatMember,
     khairatJoinDate: qariah.khairatJoinDate,
     khairatAmount: qariah.khairatAmount,
     qariahCode: qariah.qariahCode,
     metadata: qariah.metadata,
   );
   
   await _qariahService.updateQariah(qariah.id, verified);
   
   // Also verify family members
   for (final memberId in qariah.familyMemberIds) {
     final member = _qariahService.getQariahById(memberId);
     if (member != null && member.verificationStatus == VerificationStatus.pending) {
       final verifiedMember = Qariah(
         id: member.id,
         name: member.name,
         phoneNumber: member.phoneNumber,
         icNumber: member.icNumber,
         address: member.address,
         gender: member.gender,
         birthDate: member.birthDate,
         postcode: member.postcode,
         state: member.state,
         masjidId: member.masjidId,
         familyHeadId: member.familyHeadId,
         familyMemberIds: member.familyMemberIds,
         verificationStatus: VerificationStatus.verified,
         verifiedAt: DateTime.now(),
         verifiedBy: 'admin',
         isKhairatMember: member.isKhairatMember,
         khairatJoinDate: member.khairatJoinDate,
         khairatAmount: member.khairatAmount,
         qariahCode: member.qariahCode,
         metadata: member.metadata,
       );
       
       await _qariahService.updateQariah(member.id, verifiedMember);
     }
   }
   
   await _adminService.logActivity(
     action: 'VERIFY_QARIAH',
     details: 'Sahkan pendaftaran: ${qariah.name}',
     masjidId: _currentMasjid?.id,
   );
   
   _showSnackBar('Pendaftaran telah disahkan');
 }
 
 Future<void> _rejectQariah(Qariah qariah) async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Tolak Pendaftaran?'),
       content: Text('Adakah anda pasti untuk menolak pendaftaran ${qariah.name}?'),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () => Navigator.pop(context, true),
           style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
           child: const Text('Tolak'),
         ),
       ],
     ),
   );
   
   if (confirm == true) {
     final rejected = Qariah(
       id: qariah.id,
       name: qariah.name,
       phoneNumber: qariah.phoneNumber,
       icNumber: qariah.icNumber,
       address: qariah.address,
       gender: qariah.gender,
       birthDate: qariah.birthDate,
       postcode: qariah.postcode,
       state: qariah.state,
       masjidId: qariah.masjidId,
       familyHeadId: qariah.familyHeadId,
       familyMemberIds: qariah.familyMemberIds,
       verificationStatus: VerificationStatus.rejected,
       verifiedAt: DateTime.now(),
       verifiedBy: 'admin',
       isKhairatMember: qariah.isKhairatMember,
       khairatJoinDate: qariah.khairatJoinDate,
       khairatAmount: qariah.khairatAmount,
       qariahCode: qariah.qariahCode,
       metadata: qariah.metadata,
     );
     
     await _qariahService.updateQariah(qariah.id, rejected);
     
     await _adminService.logActivity(
       action: 'REJECT_QARIAH',
       details: 'Tolak pendaftaran: ${qariah.name}',
       masjidId: _currentMasjid?.id,
     );
     
     _showSnackBar('Pendaftaran telah ditolak');
   }
 }
 
 Future<void> _saveKhairatSettings() async {
   final amount = double.tryParse(_khairatAmountController.text);
   if (amount == null || amount <= 0) {
     _showSnackBar('Sila masukkan jumlah yang sah', isError: true);
     return;
   }
   
   await _khairatService.updateKhairatSettings(
     _currentMasjid!.id,
     {'amount': amount},
   );
   
   _showSnackBar('Tetapan khairat telah dikemaskini');
 }
 
 Future<void> _exportKhairatList() async {
   final qariahList = _qariahService.qariahList
       .where((q) => 
           q.masjidId == _currentMasjid?.id &&
           q.isKhairatMember &&
           q.verificationStatus == VerificationStatus.verified)
       .toList();
   
   if (qariahList.isEmpty) {
     _showSnackBar('Tiada data untuk dieksport', isError: true);
     return;
   }
   
   final success = await _storageService.exportQariahToCSV(qariahList);
   
   if (success) {
     _showSnackBar('Senarai khairat telah dieksport');
   } else {
     _showSnackBar('Gagal mengeksport senarai', isError: true);
   }
 }
 
 Future<void> _recordKhairatPayment(Qariah member) async {
   // TODO: Implement payment recording
   _showSnackBar('Fungsi dalam pembangunan');
 }
 
 Future<void> _removeFromKhairat(Qariah member) async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Keluarkan dari Khairat?'),
       content: Text('Adakah anda pasti untuk mengeluarkan ${member.name} dari khairat?'),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () => Navigator.pop(context, true),
           style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
           child: const Text('Keluarkan'),
         ),
       ],
     ),
   );
   
   if (confirm == true) {
     final updated = Qariah(
       id: member.id,
       name: member.name,
       phoneNumber: member.phoneNumber,
       icNumber: member.icNumber,
       address: member.address,
       gender: member.gender,
       birthDate: member.birthDate,
       postcode: member.postcode,
       state: member.state,
       masjidId: member.masjidId,
       familyHeadId: member.familyHeadId,
       familyMemberIds: member.familyMemberIds,
       verificationStatus: member.verificationStatus,
       verifiedAt: member.verifiedAt,
       verifiedBy: member.verifiedBy,
       isKhairatMember: false,
       khairatJoinDate: null,
       khairatAmount: null,
       qariahCode: member.qariahCode,
       metadata: member.metadata,
     );
     
     await _qariahService.updateQariah(member.id, updated);
     
     _showSnackBar('Ahli telah dikeluarkan dari khairat');
   }
 }
 
 Future<void> _exportStatistics() async {
   // TODO: Implement comprehensive statistics export
   _showSnackBar('Fungsi dalam pembangunan');
 }
 
 Future<void> _backupData() async {
   final success = await _storageService.backupData();
   
   if (success) {
     _showSnackBar('Data telah dibuat sandaran');
   } else {
     _showSnackBar('Gagal membuat sandaran', isError: true);
   }
 }
 
 Future<void> _restoreData() async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Pulihkan Data?'),
       content: const Text('Data semasa akan digantikan dengan data sandaran. Tindakan ini tidak boleh dibatalkan.'),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () => Navigator.pop(context, true),
           style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
           child: const Text('Pulihkan'),
         ),
       ],
     ),
   );
   
   if (confirm == true) {
     final success = await _storageService.restoreData();
     
     if (success) {
       _showSnackBar('Data telah dipulihkan');
       _loadData();
     } else {
       _showSnackBar('Gagal memulihkan data', isError: true);
     }
   }
 }
 
 Future<void> _clearData() async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Padam Semua Data?'),
       content: const Text('Semua data qariah akan dipadam. Tindakan ini tidak boleh dibatalkan.'),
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
     await _qariahService.clearAllQariah();
     
     await _adminService.logActivity(
       action: 'CLEAR_DATA',
       details: 'Padam semua data qariah',
       masjidId: _currentMasjid?.id,
     );
     
     _showSnackBar('Semua data telah dipadam');
   }
 }
 
 Future<void> _deleteMasjid() async {
   final confirmController = TextEditingController();
   
   final confirm = await showDialog<bool>(
     context: context,
     barrierDismissible: false,
     builder: (context) => AlertDialog(
       title: const Text('Padam Masjid?'),
       content: Column(
         mainAxisSize: MainAxisSize.min,
         children: [
           const Text(
             'Semua data masjid termasuk qariah akan dipadam. Tindakan ini tidak boleh dibatalkan.',
             style: TextStyle(color: Colors.red),
           ),
           const SizedBox(height: 16),
           Text('Taip "${_currentMasjid!.name}" untuk mengesahkan:'),
           const SizedBox(height: 8),
           TextField(
             controller: confirmController,
             decoration: const InputDecoration(
               hintText: 'Nama masjid',
             ),
           ),
         ],
       ),
       actions: [
         TextButton(
           onPressed: () => Navigator.pop(context, false),
           child: const Text('Batal'),
         ),
         ElevatedButton(
           onPressed: () {
             if (confirmController.text == _currentMasjid!.name) {
               Navigator.pop(context, true);
             } else {
               ScaffoldMessenger.of(context).showSnackBar(
                 const SnackBar(
                   content: Text('Nama masjid tidak sepadan'),
                   backgroundColor: Colors.red,
                 ),
               );
             }
           },
           style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
           child: const Text('Padam'),
         ),
       ],
     ),
   );
   
   if (confirm == true) {
     await _masjidService.deleteMasjid(_currentMasjid!.id);
     await _masjidService.clearAdminSession();
     
     if (mounted) {
       Navigator.of(context).pushReplacementNamed('/');
     }
   }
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
   _masjidNameController.dispose();
   _masjidImageController.dispose();
   _khairatAmountController.dispose();
   super.dispose();
 }
}

// StatistikGlobalTab class integrated into this file
class StatistikGlobalTab extends StatefulWidget {
 final String? masjidId;
 
 const StatistikGlobalTab({
   Key? key,
   this.masjidId,
 }) : super(key: key);

 @override
 State<StatistikGlobalTab> createState() => _StatistikGlobalTabState();
}

class _StatistikGlobalTabState extends State<StatistikGlobalTab> {
 final QariahService _qariahService = QariahService.instance;
 final MasjidService _masjidService = MasjidService.instance;
 
 Map<String, dynamic> _statistics = {};
 bool _isLoading = true;
 String _selectedPeriod = 'all';
 
 @override
 void initState() {
   super.initState();
   _calculateStatistics();
 }

 Future<void> _calculateStatistics() async {
   setState(() => _isLoading = true);
   
   final allQariah = _qariahService.qariahList
       .where((q) => widget.masjidId == null || q.masjidId == widget.masjidId)
       .toList();
   
   final now = DateTime.now();
   List<Qariah> filteredQariah = allQariah;
   
   // Apply time filter
   switch (_selectedPeriod) {
     case 'today':
       filteredQariah = allQariah.where((q) => 
         q.registrationDate.year == now.year &&
         q.registrationDate.month == now.month &&
         q.registrationDate.day == now.day
       ).toList();
       break;
     case 'week':
       final weekAgo = now.subtract(const Duration(days: 7));
       filteredQariah = allQariah.where((q) => 
         q.registrationDate.isAfter(weekAgo)
       ).toList();
       break;
     case 'month':
       final monthAgo = now.subtract(const Duration(days: 30));
       filteredQariah = allQariah.where((q) => 
         q.registrationDate.isAfter(monthAgo)
       ).toList();
       break;
     case 'year':
       filteredQariah = allQariah.where((q) => 
         q.registrationDate.year == now.year
       ).toList();
       break;
   }
   
   // Calculate statistics
   final stats = <String, dynamic>{};
   
   // Basic counts
   stats['totalQariah'] = filteredQariah.length;
   stats['verified'] = filteredQariah.where((q) => q.verificationStatus == VerificationStatus.verified).length;
   stats['pending'] = filteredQariah.where((q) => q.verificationStatus == VerificationStatus.pending).length;
   stats['rejected'] = filteredQariah.where((q) => q.verificationStatus == VerificationStatus.rejected).length;
   
   // Demographics
   stats['male'] = filteredQariah.where((q) => q.gender == 'Lelaki').length;
   stats['female'] = filteredQariah.where((q) => q.gender == 'Perempuan').length;
   stats['wargaEmas'] = filteredQariah.where((q) => q.isWargaEmas).length;
   
   // Khairat
   stats['khairatMembers'] = filteredQariah.where((q) => q.isKhairatMember).length;
   stats['totalKhairatAmount'] = filteredQariah
       .where((q) => q.isKhairatMember && q.khairatAmount != null)
       .fold<double>(0, (sum, q) => sum + q.khairatAmount!);
   
   // Age groups
   final ageGroups = <String, int>{
     '0-12': 0,
     '13-17': 0,
     '18-35': 0,
     '36-59': 0,
     '60+': 0,
   };
   
   for (final qariah in filteredQariah) {
     if (qariah.age != null) {
       if (qariah.age! <= 12) {
         ageGroups['0-12'] = ageGroups['0-12']! + 1;
       } else if (qariah.age! <= 17) {
         ageGroups['13-17'] = ageGroups['13-17']! + 1;
       } else if (qariah.age! <= 35) {
         ageGroups['18-35'] = ageGroups['18-35']! + 1;
       } else if (qariah.age! <= 59) {
         ageGroups['36-59'] = ageGroups['36-59']! + 1;
       } else {
         ageGroups['60+'] = ageGroups['60+']! + 1;
       }
     }
   }
   stats['ageGroups'] = ageGroups;
   
   // Registration trends (last 7 days)
   final trends = <String, int>{};
   for (int i = 6; i >= 0; i--) {
     final date = now.subtract(Duration(days: i));
     final dateKey = DateFormat('dd/MM').format(date);
     trends[dateKey] = allQariah.where((q) => 
       q.registrationDate.year == date.year &&
       q.registrationDate.month == date.month &&
       q.registrationDate.day == date.day
     ).length;
   }
   stats['trends'] = trends;
   
   setState(() {
     _statistics = stats;
     _isLoading = false;
   });
 }

 @override
 Widget build(BuildContext context) {
   if (_isLoading) {
     return const Center(child: CircularProgressIndicator());
   }
   
   return SingleChildScrollView(
     padding: const EdgeInsets.all(16),
     child: Column(
       crossAxisAlignment: CrossAxisAlignment.start,
       children: [
         // Period filter
         Card(
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Column(
               crossAxisAlignment: CrossAxisAlignment.start,
               children: [
                 const Text(
                   'Tempoh Masa',
                   style: TextStyle(
                     fontSize: 16,
                     fontWeight: FontWeight.bold,
                   ),
                 ),
                 const SizedBox(height: 8),
                 Wrap(
                   spacing: 8,
                   children: [
                     _buildPeriodChip('Semua', 'all'),
                     _buildPeriodChip('Hari Ini', 'today'),
                     _buildPeriodChip('7 Hari', 'week'),
                     _buildPeriodChip('30 Hari', 'month'),
                     _buildPeriodChip('Tahun Ini', 'year'),
                   ],
                 ),
               ],
             ),
           ),
         ),
         
         const SizedBox(height: 16),
         
         // Summary cards
         GridView.count(
           shrinkWrap: true,
           physics: const NeverScrollableScrollPhysics(),
           crossAxisCount: 2,
           childAspectRatio: 1.5,
           crossAxisSpacing: 12,
           mainAxisSpacing: 12,
           children: [
             _buildStatCard(
               'Jumlah Qariah',
               _statistics['totalQariah'].toString(),
               Icons.people,
               Colors.blue,
             ),
             _buildStatCard(
               'Disahkan',
               _statistics['verified'].toString(),
               Icons.verified_user,
               Colors.green,
             ),
             _buildStatCard(
               'Menunggu',
               _statistics['pending'].toString(),
               Icons.pending_actions,
               Colors.orange,
             ),
             _buildStatCard(
               'Ditolak',
               _statistics['rejected'].toString(),
               Icons.cancel,
               Colors.red,
             ),
             _buildStatCard(
               'Ahli Khairat',
               _statistics['khairatMembers'].toString(),
               Icons.volunteer_activism,
               Colors.purple,
             ),
             _buildStatCard(
               'Warga Emas',
               _statistics['wargaEmas'].toString(),
               Icons.elderly,
               Colors.amber,
             ),
           ],
         ),
       ],
     ),
   );
 }

 Widget _buildPeriodChip(String label, String value) {
   final isSelected = _selectedPeriod == value;
   
   return FilterChip(
     label: Text(label),
     selected: isSelected,
     onSelected: (selected) {
       setState(() {
         _selectedPeriod = value;
       });
       _calculateStatistics();
     },
   );
 }

 Widget _buildStatCard(String title, String value, IconData icon, Color color) {
   return Card(
     child: Padding(
       padding: const EdgeInsets.all(16),
       child: Column(
         mainAxisAlignment: MainAxisAlignment.center,
         children: [
           Icon(icon, size: 32, color: color),
           const SizedBox(height: 8),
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
             style: const TextStyle(fontSize: 12),
             textAlign: TextAlign.center,
           ),
         ],
       ),
     ),
   );
 }
}