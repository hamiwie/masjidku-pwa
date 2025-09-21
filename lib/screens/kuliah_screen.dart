import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models.dart';
import '../services/kuliah_service.dart';
import '../services/masjid_service.dart';
import '../services/media_service.dart';
import 'package:intl/intl.dart';

class KuliahScreen extends StatefulWidget {
  const KuliahScreen({Key? key}) : super(key: key);

  @override
  State<KuliahScreen> createState() => _KuliahScreenState();
}

class _KuliahScreenState extends State<KuliahScreen> with SingleTickerProviderStateMixin {
  final KuliahService _kuliahService = KuliahService.instance;
  final MasjidService _masjidService = MasjidService.instance;
  final MediaService _mediaService = MediaService.instance;
  final ImagePicker _imagePicker = ImagePicker();
  
  late TabController _tabController;
  List<Lecture> _todayLectures = [];
  List<Lecture> _upcomingLectures = [];
  List<Lecture> _pastLectures = [];
  Masjid? _currentMasjid;
  bool _isLoading = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _setupListeners();
    _loadData();
  }

  void _setupListeners() {
    _kuliahService.lectureStream.listen((_) {
      if (mounted) {
        _loadData();
      }
    });
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    _currentMasjid = await _masjidService.getCurrentMasjid();
    _isAdmin = await _masjidService.isCurrentUserAdmin();
    
    if (_currentMasjid != null) {
      final lectures = _kuliahService.lectures;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));
      
      _todayLectures = lectures.where((l) => 
        l.masjidId == _currentMasjid!.id &&
        l.dateTime.isAfter(today) &&
        l.dateTime.isBefore(tomorrow)
      ).toList()..sort((a, b) => a.dateTime.compareTo(b.dateTime));
      
      _upcomingLectures = lectures.where((l) => 
        l.masjidId == _currentMasjid!.id &&
        l.dateTime.isAfter(tomorrow)
      ).toList()..sort((a, b) => a.dateTime.compareTo(b.dateTime));
      
      _pastLectures = lectures.where((l) => 
        l.masjidId == _currentMasjid!.id &&
        l.dateTime.isBefore(today)
      ).toList()..sort((a, b) => b.dateTime.compareTo(a.dateTime));
    }
    
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kuliah'),
        elevation: 2,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Hari Ini'),
            Tab(text: 'Akan Datang'),
            Tab(text: 'Telah Selesai'),
          ],
        ),
        actions: [
          if (_isAdmin)
            IconButton(
              icon: const Icon(Icons.add),
              onPressed: _addLecture,
              tooltip: 'Tambah Kuliah',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildLectureList(_todayLectures, isToday: true),
                _buildLectureList(_upcomingLectures),
                _buildLectureList(_pastLectures, isPast: true),
             ],
           ),
   );
 }

 Widget _buildLectureList(List<Lecture> lectures, {bool isToday = false, bool isPast = false}) {
   if (lectures.isEmpty) {
     return Center(
       child: Column(
         mainAxisAlignment: MainAxisAlignment.center,
         children: [
           Icon(
             Icons.event_busy,
             size: 64,
             color: Colors.grey[400],
           ),
           const SizedBox(height: 16),
           Text(
             isToday 
                 ? 'Tiada kuliah hari ini'
                 : isPast
                     ? 'Tiada sejarah kuliah'
                     : 'Tiada kuliah akan datang',
             style: TextStyle(
               fontSize: 16,
               color: Colors.grey[600],
             ),
           ),
         ],
       ),
     );
   }

   return ListView.builder(
     padding: const EdgeInsets.all(16),
     itemCount: lectures.length,
     itemBuilder: (context, index) {
       final lecture = lectures[index];
       return Card(
         margin: const EdgeInsets.only(bottom: 12),
         child: InkWell(
           onTap: () => _showLectureDetails(lecture),
           borderRadius: BorderRadius.circular(12),
           child: Padding(
             padding: const EdgeInsets.all(16),
             child: Row(
               children: [
                 // Speaker photo
                 CircleAvatar(
                   radius: 30,
                   backgroundImage: lecture.speakerImagePath != null
                       ? FileImage(File(lecture.speakerImagePath!))
                       : lecture.speakerImageUrl != null
                           ? NetworkImage(lecture.speakerImageUrl!) as ImageProvider
                           : null,
                   child: (lecture.speakerImagePath == null && lecture.speakerImageUrl == null)
                       ? Text(
                           lecture.speaker.isNotEmpty ? lecture.speaker[0].toUpperCase() : '?',
                           style: const TextStyle(fontSize: 24),
                         )
                       : null,
                 ),
                 const SizedBox(width: 16),
                 
                 // Lecture info
                 Expanded(
                   child: Column(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       Row(
                         children: [
                           Container(
                             padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                             decoration: BoxDecoration(
                               color: _getLectureTypeColor(lecture.type).withOpacity(0.1),
                               borderRadius: BorderRadius.circular(4),
                             ),
                             child: Text(
                               lecture.type.displayName,
                               style: TextStyle(
                                 fontSize: 12,
                                 fontWeight: FontWeight.bold,
                                 color: _getLectureTypeColor(lecture.type),
                               ),
                             ),
                           ),
                           if (lecture.isRecurring) ...[
                             const SizedBox(width: 8),
                             Icon(
                               Icons.repeat,
                               size: 16,
                               color: Colors.blue[700],
                             ),
                           ],
                         ],
                       ),
                       const SizedBox(height: 8),
                       
                       Text(
                         lecture.title,
                         style: const TextStyle(
                           fontSize: 16,
                           fontWeight: FontWeight.bold,
                         ),
                         maxLines: 2,
                         overflow: TextOverflow.ellipsis,
                       ),
                       const SizedBox(height: 4),
                       
                       Text(
                         'Penceramah: ${lecture.speaker}',
                         style: TextStyle(
                           fontSize: 14,
                           color: Colors.grey[700],
                         ),
                       ),
                       const SizedBox(height: 4),
                       
                       Row(
                         children: [
                           Icon(
                             Icons.access_time,
                             size: 16,
                             color: Colors.grey[600],
                           ),
                           const SizedBox(width: 4),
                           Text(
                             _formatLectureTime(lecture.dateTime, isToday: isToday),
                             style: TextStyle(
                               fontSize: 14,
                               color: Colors.grey[600],
                             ),
                           ),
                         ],
                       ),
                     ],
                   ),
                 ),
                 
                 // Admin actions
                 if (_isAdmin) ...[
                   const SizedBox(width: 8),
                   PopupMenuButton<String>(
                     onSelected: (value) {
                       switch (value) {
                         case 'edit':
                           _editLecture(lecture);
                           break;
                         case 'delete':
                           _deleteLecture(lecture);
                           break;
                       }
                     },
                     itemBuilder: (context) => [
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
               ],
             ),
           ),
         ),
       );
     },
   );
 }

 Color _getLectureTypeColor(LectureType type) {
   switch (type) {
     case LectureType.subuh:
       return Colors.orange[700]!;
     case LectureType.dhuha:
       return Colors.amber[700]!;
     case LectureType.maghrib:
       return Colors.deepPurple[700]!;
     case LectureType.other:
       return Colors.blue[700]!;
   }
 }

 String _formatLectureTime(DateTime dateTime, {bool isToday = false}) {
   if (isToday) {
     return DateFormat('h:mm a').format(dateTime);
   }
   
   final now = DateTime.now();
   final difference = dateTime.difference(now);
   
   if (difference.inDays == 0) {
     return 'Hari ini, ${DateFormat('h:mm a').format(dateTime)}';
   } else if (difference.inDays == 1) {
     return 'Esok, ${DateFormat('h:mm a').format(dateTime)}';
   } else if (difference.inDays > 1 && difference.inDays < 7) {
     return '${DateFormat('EEEE', 'ms').format(dateTime)}, ${DateFormat('h:mm a').format(dateTime)}';
   } else {
     return DateFormat('dd/MM/yyyy, h:mm a').format(dateTime);
   }
 }

 Future<void> _showLectureDetails(Lecture lecture) async {
   await showModalBottomSheet(
     context: context,
     isScrollControlled: true,
     backgroundColor: Colors.transparent,
     builder: (context) => Container(
       decoration: const BoxDecoration(
         color: Colors.white,
         borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
       ),
       padding: const EdgeInsets.all(24),
       child: Column(
         mainAxisSize: MainAxisSize.min,
         crossAxisAlignment: CrossAxisAlignment.start,
         children: [
           // Handle bar
           Center(
             child: Container(
               width: 40,
               height: 4,
               decoration: BoxDecoration(
                 color: Colors.grey[300],
                 borderRadius: BorderRadius.circular(2),
               ),
             ),
           ),
           const SizedBox(height: 24),
           
           // Speaker photo and info
           Row(
             children: [
               CircleAvatar(
                 radius: 40,
                 backgroundImage: lecture.speakerImagePath != null
                     ? FileImage(File(lecture.speakerImagePath!))
                     : lecture.speakerImageUrl != null
                         ? NetworkImage(lecture.speakerImageUrl!) as ImageProvider
                         : null,
                 child: (lecture.speakerImagePath == null && lecture.speakerImageUrl == null)
                     ? Text(
                         lecture.speaker.isNotEmpty ? lecture.speaker[0].toUpperCase() : '?',
                         style: const TextStyle(fontSize: 32),
                       )
                     : null,
               ),
               const SizedBox(width: 16),
               Expanded(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   children: [
                     Text(
                       lecture.speaker,
                       style: const TextStyle(
                         fontSize: 18,
                         fontWeight: FontWeight.bold,
                       ),
                     ),
                     const SizedBox(height: 4),
                     Text(
                       'Penceramah',
                       style: TextStyle(
                         fontSize: 14,
                         color: Colors.grey[600],
                       ),
                     ),
                   ],
                 ),
               ),
             ],
           ),
           const SizedBox(height: 24),
           
           // Lecture type
           Container(
             padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
             decoration: BoxDecoration(
               color: _getLectureTypeColor(lecture.type).withOpacity(0.1),
               borderRadius: BorderRadius.circular(6),
             ),
             child: Text(
               lecture.type.displayName,
               style: TextStyle(
                 fontWeight: FontWeight.bold,
                 color: _getLectureTypeColor(lecture.type),
               ),
             ),
           ),
           const SizedBox(height: 16),
           
           // Title
           Text(
             lecture.title,
             style: const TextStyle(
               fontSize: 20,
               fontWeight: FontWeight.bold,
             ),
           ),
           const SizedBox(height: 16),
           
           // Date and time
           ListTile(
             leading: const Icon(Icons.calendar_today),
             title: Text(DateFormat('EEEE, dd MMMM yyyy', 'ms').format(lecture.dateTime)),
             subtitle: Text(DateFormat('h:mm a').format(lecture.dateTime)),
             contentPadding: EdgeInsets.zero,
           ),
           
           // Location
           if (lecture.location != null) ...[
             ListTile(
               leading: const Icon(Icons.location_on),
               title: Text(lecture.location!),
               contentPadding: EdgeInsets.zero,
             ),
           ],
           
           // Recurrence
           if (lecture.isRecurring) ...[
             ListTile(
               leading: const Icon(Icons.repeat),
               title: const Text('Kuliah Berulang'),
               subtitle: Text(_getRecurrenceDescription(lecture.recurrence!)),
               contentPadding: EdgeInsets.zero,
             ),
           ],
           
           // Description
           if (lecture.description != null && lecture.description!.isNotEmpty) ...[
             const SizedBox(height: 16),
             const Text(
               'Keterangan',
               style: TextStyle(
                 fontSize: 16,
                 fontWeight: FontWeight.bold,
               ),
             ),
             const SizedBox(height: 8),
             Text(
               lecture.description!,
               style: TextStyle(
                 fontSize: 14,
                 color: Colors.grey[700],
               ),
             ),
           ],
           
           const SizedBox(height: 24),
         ],
       ),
     ),
   );
 }

 String _getRecurrenceDescription(RecurrencePattern pattern) {
   switch (pattern.type) {
     case RecurrenceType.daily:
       return pattern.interval == 1 
           ? 'Setiap hari' 
           : 'Setiap ${pattern.interval} hari';
     case RecurrenceType.weekly:
       if (pattern.daysOfWeek != null && pattern.daysOfWeek!.isNotEmpty) {
         final days = pattern.daysOfWeek!.map((d) => _getDayName(d)).join(', ');
         return 'Setiap minggu pada hari $days';
       }
       return pattern.interval == 1
           ? 'Setiap minggu'
           : 'Setiap ${pattern.interval} minggu';
     case RecurrenceType.monthly:
       return pattern.interval == 1
           ? 'Setiap bulan'
           : 'Setiap ${pattern.interval} bulan';
   }
 }

 String _getDayName(int day) {
   switch (day) {
     case 1: return 'Isnin';
     case 2: return 'Selasa';
     case 3: return 'Rabu';
     case 4: return 'Khamis';
     case 5: return 'Jumaat';
     case 6: return 'Sabtu';
     case 7: return 'Ahad';
     default: return '';
   }
 }

 Future<void> _addLecture() async {
   final titleController = TextEditingController();
   final speakerController = TextEditingController();
   final locationController = TextEditingController();
   final descriptionController = TextEditingController();
   
   LectureType selectedType = LectureType.other;
   DateTime selectedDateTime = DateTime.now();
   bool isRecurring = false;
   File? speakerImage;
   
   final result = await showDialog<Lecture>(
     context: context,
     barrierDismissible: false,
     builder: (context) => StatefulBuilder(
       builder: (context, setDialogState) => AlertDialog(
         title: const Text('Tambah Kuliah'),
         content: SingleChildScrollView(
           child: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               // Speaker photo
               GestureDetector(
                 onTap: () async {
                   final ImageSource? source = await showDialog<ImageSource>(
                     context: context,
                     builder: (ctx) => AlertDialog(
                       title: const Text('Pilih Sumber Gambar'),
                       content: Column(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           ListTile(
                             leading: const Icon(Icons.camera_alt),
                             title: const Text('Kamera'),
                             onTap: () => Navigator.pop(ctx, ImageSource.camera),
                           ),
                           ListTile(
                             leading: const Icon(Icons.photo_library),
                             title: const Text('Galeri'),
                             onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                           ),
                         ],
                       ),
                     ),
                   );

                   if (source != null) {
                     final XFile? image = await _imagePicker.pickImage(
                       source: source,
                       maxWidth: 512,
                       maxHeight: 512,
                       imageQuality: 80,
                     );

                     if (image != null) {
                       setDialogState(() {
                         speakerImage = File(image.path);
                       });
                     }
                   }
                 },
                 child: Column(
                   children: [
                     CircleAvatar(
                       radius: 50,
                       backgroundImage: speakerImage != null
                           ? FileImage(speakerImage!)
                           : null,
                       child: speakerImage == null
                           ? const Icon(Icons.add_a_photo, size: 40)
                           : null,
                     ),
                     const SizedBox(height: 8),
                     const Text(
                       'Gambar Penceramah',
                       style: TextStyle(fontSize: 12),
                     ),
                   ],
                 ),
               ),
               const SizedBox(height: 16),
               
               // Lecture type
               DropdownButtonFormField<LectureType>(
                 value: selectedType,
                 decoration: const InputDecoration(
                   labelText: 'Jenis Kuliah',
                   prefixIcon: Icon(Icons.category),
                 ),
                 items: LectureType.values.map((type) {
                   return DropdownMenuItem(
                     value: type,
                     child: Text(type.displayName),
                   );
                 }).toList(),
                 onChanged: (value) {
                   setDialogState(() {
                     selectedType = value!;
                   });
                 },
               ),
               const SizedBox(height: 16),
               
               // Title
               TextField(
                 controller: titleController,
                 decoration: const InputDecoration(
                   labelText: 'Tajuk Kuliah *',
                   prefixIcon: Icon(Icons.title),
                 ),
                 textCapitalization: TextCapitalization.sentences,
               ),
               const SizedBox(height: 16),
               
               // Speaker
               TextField(
                 controller: speakerController,
                 decoration: const InputDecoration(
                   labelText: 'Nama Penceramah *',
                   prefixIcon: Icon(Icons.person),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               // Date and time
               ListTile(
                 leading: const Icon(Icons.calendar_today),
                 title: const Text('Tarikh & Masa'),
                 subtitle: Text(
                   DateFormat('dd/MM/yyyy, h:mm a').format(selectedDateTime),
                 ),
                 onTap: () async {
                   final date = await showDatePicker(
                     context: context,
                     initialDate: selectedDateTime,
                     firstDate: DateTime.now(),
                     lastDate: DateTime.now().add(const Duration(days: 365)),
                   );
                   
                   if (date != null) {
                     final time = await showTimePicker(
                       context: context,
                       initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                     );
                     
                     if (time != null) {
                       setDialogState(() {
                         selectedDateTime = DateTime(
                           date.year,
                           date.month,
                           date.day,
                           time.hour,
                           time.minute,
                         );
                       });
                     }
                   }
                 },
               ),
               const SizedBox(height: 16),
               
               // Location
               TextField(
                 controller: locationController,
                 decoration: const InputDecoration(
                   labelText: 'Lokasi',
                   prefixIcon: Icon(Icons.location_on),
                   hintText: 'Cth: Dewan Utama',
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               // Description
               TextField(
                 controller: descriptionController,
                 decoration: const InputDecoration(
                   labelText: 'Keterangan',
                   prefixIcon: Icon(Icons.description),
                   alignLabelWithHint: true,
                 ),
                 maxLines: 3,
                 textCapitalization: TextCapitalization.sentences,
               ),
               const SizedBox(height: 16),
               
               // Recurring
               SwitchListTile(
                 title: const Text('Kuliah Berulang'),
                 value: isRecurring,
                 onChanged: (value) {
                   setDialogState(() {
                     isRecurring = value;
                   });
                 },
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
               if (titleController.text.isEmpty || speakerController.text.isEmpty) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(
                     content: Text('Sila isi maklumat wajib'),
                     backgroundColor: Colors.red,
                   ),
                 );
                 return;
               }
               
               String? imagePath;
               if (speakerImage != null) {
                 final metadata = await _mediaService.saveImage(
                   XFile(speakerImage!.path),
                   masjidId: _currentMasjid!.id,
                 );
                 imagePath = metadata?.path;
               }
               
               Navigator.pop(
                 context,
                 Lecture(
                   type: selectedType,
                   title: titleController.text.trim(),
                   speaker: speakerController.text.trim(),
                   dateTime: selectedDateTime,
                   location: locationController.text.trim().isEmpty 
                       ? null 
                       : locationController.text.trim(),
                   description: descriptionController.text.trim().isEmpty
                       ? null
                       : descriptionController.text.trim(),
                   isRecurring: isRecurring,
                   speakerImagePath: imagePath,
                   masjidId: _currentMasjid!.id,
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
     await _kuliahService.addLecture(result);
     _loadData();
     _showSnackBar('Kuliah telah ditambah');
   }
 }

 Future<void> _editLecture(Lecture lecture) async {
   final titleController = TextEditingController(text: lecture.title);
   final speakerController = TextEditingController(text: lecture.speaker);
   final locationController = TextEditingController(text: lecture.location);
   final descriptionController = TextEditingController(text: lecture.description);
   
   LectureType selectedType = lecture.type;
   DateTime selectedDateTime = lecture.dateTime;
   bool isRecurring = lecture.isRecurring;
   File? speakerImage;
   String? currentImagePath = lecture.speakerImagePath;
   
   final result = await showDialog<Lecture>(
     context: context,
     barrierDismissible: false,
     builder: (context) => StatefulBuilder(
       builder: (context, setDialogState) => AlertDialog(
         title: const Text('Edit Kuliah'),
         content: SingleChildScrollView(
           child: Column(
             mainAxisSize: MainAxisSize.min,
             children: [
               // Speaker photo
               GestureDetector(
                 onTap: () async {
                   final ImageSource? source = await showDialog<ImageSource>(
                     context: context,
                     builder: (ctx) => AlertDialog(
                       title: const Text('Pilih Sumber Gambar'),
                       content: Column(
                         mainAxisSize: MainAxisSize.min,
                         children: [
                           ListTile(
                             leading: const Icon(Icons.camera_alt),
                             title: const Text('Kamera'),
                             onTap: () => Navigator.pop(ctx, ImageSource.camera),
                           ),
                           ListTile(
                             leading: const Icon(Icons.photo_library),
                             title: const Text('Galeri'),
                             onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                           ),
                         ],
                       ),
                     ),
                   );

                   if (source != null) {
                     final XFile? image = await _imagePicker.pickImage(
                       source: source,
                       maxWidth: 512,
                       maxHeight: 512,
                       imageQuality: 80,
                     );

                     if (image != null) {
                       setDialogState(() {
                         speakerImage = File(image.path);
                       });
                     }
                   }
                 },
                 child: Column(
                   children: [
                     CircleAvatar(
                       radius: 50,
                       backgroundImage: speakerImage != null
                           ? FileImage(speakerImage!)
                           : currentImagePath != null
                               ? FileImage(File(currentImagePath))
                               : lecture.speakerImageUrl != null
                                   ? NetworkImage(lecture.speakerImageUrl!) as ImageProvider
                                   : null,
                       child: (speakerImage == null && currentImagePath == null && lecture.speakerImageUrl == null)
                           ? const Icon(Icons.add_a_photo, size: 40)
                           : null,
                     ),
                     const SizedBox(height: 8),
                     const Text(
                       'Gambar Penceramah',
                       style: TextStyle(fontSize: 12),
                     ),
                   ],
                 ),
               ),
               const SizedBox(height: 16),
               
               // Lecture type
               DropdownButtonFormField<LectureType>(
                 value: selectedType,
                 decoration: const InputDecoration(
                   labelText: 'Jenis Kuliah',
                   prefixIcon: Icon(Icons.category),
                 ),
                 items: LectureType.values.map((type) {
                   return DropdownMenuItem(
                     value: type,
                     child: Text(type.displayName),
                   );
                 }).toList(),
                 onChanged: (value) {
                   setDialogState(() {
                     selectedType = value!;
                   });
                 },
               ),
               const SizedBox(height: 16),
               
               // Title
               TextField(
                 controller: titleController,
                 decoration: const InputDecoration(
                   labelText: 'Tajuk Kuliah *',
                   prefixIcon: Icon(Icons.title),
                 ),
                 textCapitalization: TextCapitalization.sentences,
               ),
               const SizedBox(height: 16),
               
               // Speaker
               TextField(
                 controller: speakerController,
                 decoration: const InputDecoration(
                   labelText: 'Nama Penceramah *',
                   prefixIcon: Icon(Icons.person),
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               // Date and time
               ListTile(
                 leading: const Icon(Icons.calendar_today),
                 title: const Text('Tarikh & Masa'),
                 subtitle: Text(
                   DateFormat('dd/MM/yyyy, h:mm a').format(selectedDateTime),
                 ),
                 onTap: () async {
                   final date = await showDatePicker(
                     context: context,
                     initialDate: selectedDateTime,
                     firstDate: DateTime.now().subtract(const Duration(days: 365)),
                     lastDate: DateTime.now().add(const Duration(days: 365)),
                   );
                   
                   if (date != null) {
                     final time = await showTimePicker(
                       context: context,
                       initialTime: TimeOfDay.fromDateTime(selectedDateTime),
                     );
                     
                     if (time != null) {
                       setDialogState(() {
                         selectedDateTime = DateTime(
                           date.year,
                           date.month,
                           date.day,
                           time.hour,
                           time.minute,
                         );
                       });
                     }
                   }
                 },
               ),
               const SizedBox(height: 16),
               
               // Location
               TextField(
                 controller: locationController,
                 decoration: const InputDecoration(
                   labelText: 'Lokasi',
                   prefixIcon: Icon(Icons.location_on),
                   hintText: 'Cth: Dewan Utama',
                 ),
                 textCapitalization: TextCapitalization.words,
               ),
               const SizedBox(height: 16),
               
               // Description
               TextField(
                 controller: descriptionController,
                 decoration: const InputDecoration(
                   labelText: 'Keterangan',
                   prefixIcon: Icon(Icons.description),
                   alignLabelWithHint: true,
                 ),
                 maxLines: 3,
                 textCapitalization: TextCapitalization.sentences,
               ),
               const SizedBox(height: 16),
               
               // Recurring
               SwitchListTile(
                 title: const Text('Kuliah Berulang'),
                 value: isRecurring,
                 onChanged: (value) {
                   setDialogState(() {
                     isRecurring = value;
                   });
                 },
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
               if (titleController.text.isEmpty || speakerController.text.isEmpty) {
                 ScaffoldMessenger.of(context).showSnackBar(
                   const SnackBar(
                     content: Text('Sila isi maklumat wajib'),
                     backgroundColor: Colors.red,
                   ),
                 );
                 return;
               }
               
               String? imagePath = currentImagePath;
               if (speakerImage != null) {
                 final metadata = await _mediaService.saveImage(
                   XFile(speakerImage!.path),
                   masjidId: _currentMasjid!.id,
                 );
                 imagePath = metadata?.path;
               }
               
               Navigator.pop(
                 context,
                 Lecture(
                   id: lecture.id,
                   type: selectedType,
                   title: titleController.text.trim(),
                   speaker: speakerController.text.trim(),
                   dateTime: selectedDateTime,
                   location: locationController.text.trim().isEmpty 
                       ? null 
                       : locationController.text.trim(),
                   description: descriptionController.text.trim().isEmpty
                       ? null
                       : descriptionController.text.trim(),
                   isRecurring: isRecurring,
                   recurrence: lecture.recurrence,
                   speakerImageUrl: lecture.speakerImageUrl,
                   speakerImagePath: imagePath,
                   masjidId: _currentMasjid!.id,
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
     await _kuliahService.updateLecture(result.id, result);
     _loadData();
     _showSnackBar('Kuliah telah dikemaskini');
   }
 }

 Future<void> _deleteLecture(Lecture lecture) async {
   final confirm = await showDialog<bool>(
     context: context,
     builder: (context) => AlertDialog(
       title: const Text('Padam Kuliah?'),
       content: Text('Adakah anda pasti untuk memadam kuliah "${lecture.title}"?'),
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
     await _kuliahService.deleteLecture(lecture.id);
     _loadData();
     _showSnackBar('Kuliah telah dipadam');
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
   super.dispose();
 }
}