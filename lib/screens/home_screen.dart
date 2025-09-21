import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:io' show File;
import 'package:flutter/foundation.dart' show kIsWeb;
import '../models.dart';
import '../services/storage_service.dart';
import '../services/masjid_service.dart';
import '../services/kuliah_service.dart';
import 'qariah_screen.dart';
import 'pengumuman_screen.dart';
import 'kuliah_screen.dart';
import 'galeri_screen.dart';
import 'borang_screen.dart';
import 'admin_login_screen.dart';
import 'masjid_selection_screen.dart';
import 'admin_panel_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> 
    with TickerProviderStateMixin {
  int _selectedIndex = 0;
  int _adminTapCount = 0;
  
  // Services
  final MasjidService _masjidService = MasjidService.instance;
  final KuliahService _kuliahService = KuliahService.instance;
  
  // Current masjid
  Masjid? _currentMasjid;
  List<AJKMember>? _ajkMembers;
  List<Lecture> _upcomingLectures = [];
  
  // Admin status
  bool _isAdmin = false;
  bool _isDeveloper = false;
  
  // Animation controllers
  late AnimationController _slideController;
  late AnimationController _fadeController;
  PageController? _ajkPageController;
  Timer? _ajkTimer;
  int _currentAjkPage = 0;
  
  // Loading state
  bool _isLoading = true;
  
  // Meta-structured navigation items
  final List<NavigationItem> _navigationItems = [
    NavigationItem(
      icon: Icons.home,
      label: 'Utama',
      screen: null, // Will be built dynamically
    ),
    NavigationItem(
      icon: Icons.people,
      label: 'Qariah',
      screen: const QariahScreen(),
    ),
    NavigationItem(
      icon: Icons.campaign,
      label: 'Pengumuman',
      screen: const PengumumanScreen(),
    ),
    NavigationItem(
      icon: Icons.calendar_today,
      label: 'Kuliah',
      screen: const KuliahScreen(),
    ),
    NavigationItem(
      icon: Icons.photo_library,
      label: 'Galeri',
      screen: const GaleriScreen(),
    ),
    NavigationItem(
      icon: Icons.assignment,
      label: 'Borang',
      screen: const BorangScreen(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadMasjidData();
  }
  
  void _initializeAnimations() {
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    _slideController.forward();
    _fadeController.forward();
  }
  
  Future<void> _loadMasjidData() async {
    setState(() => _isLoading = true);
    
    // Check if masjid is selected
    _currentMasjid = await _masjidService.getCurrentMasjid();
    
    if (_currentMasjid == null) {
      // Navigate to masjid selection
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const MasjidSelectionScreen(),
          ),
        );
      }
      return;
    }
    
    // Check admin status
    _isAdmin = await _masjidService.isCurrentUserAdmin();
    _isDeveloper = _masjidService.isDeveloperMode;
    
    // Load AJK members
    _ajkMembers = await _masjidService.getAJKMembers(_currentMasjid!.id);
    
    // Load upcoming lectures
    _upcomingLectures = _kuliahService.upcomingLectures
        .where((l) => l.masjidId == _currentMasjid!.id)
        .take(10)
        .toList();
    
    // Setup AJK slideshow
    if (_ajkMembers != null && _ajkMembers!.isNotEmpty) {
      _ajkPageController = PageController();
      _startAjkSlideshow();
    }
    
    setState(() => _isLoading = false);
  }
  
  void _startAjkSlideshow() {
    _ajkTimer?.cancel();
    _ajkTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_ajkPageController != null && _ajkMembers != null) {
        _currentAjkPage = (_currentAjkPage + 1) % _ajkMembers!.length;
        _ajkPageController!.animateToPage(
          _currentAjkPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  void _handleAdminAccess() {
    _adminTapCount++;
    if (_adminTapCount >= 5) {
      _adminTapCount = 0;
      if (!_isAdmin && !_isDeveloper) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AdminLoginScreen()),
        );
      } else {
        // Already admin/developer, go to panel
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AdminPanelScreen(
              isDeveloperMode: _isDeveloper,
            ),
          ),
        );
      }
    }
    // Reset counter after 2 seconds
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _adminTapCount = 0;
    });
  }

  // Build masjid image widget with platform compatibility
  Widget _buildMasjidImage() {
    if (kIsWeb) {
      // Web platform - use network image only
      if (_currentMasjid!.imageUrl != null) {
        return Image.network(
          _currentMasjid!.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primaryContainer,
                  ],
                ),
              ),
              child: const Icon(
                Icons.mosque,
                size: 100,
                color: Colors.white30,
              ),
            );
          },
        );
      }
    } else {
      // Mobile platform - check local path first
      if (_currentMasjid!.imagePath != null) {
        return Image.file(
          File(_currentMasjid!.imagePath!),
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            if (_currentMasjid!.imageUrl != null) {
              return Image.network(
                _currentMasjid!.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Theme.of(context).colorScheme.primary,
                          Theme.of(context).colorScheme.primaryContainer,
                        ],
                      ),
                    ),
                    child: const Icon(
                      Icons.mosque,
                      size: 100,
                      color: Colors.white30,
                    ),
                  );
                },
              );
            }
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primaryContainer,
                  ],
                ),
              ),
              child: const Icon(
                Icons.mosque,
                size: 100,
                color: Colors.white30,
              ),
            );
          },
        );
      } else if (_currentMasjid!.imageUrl != null) {
        return Image.network(
          _currentMasjid!.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primaryContainer,
                  ],
                ),
              ),
              child: const Icon(
                Icons.mosque,
                size: 100,
                color: Colors.white30,
              ),
            );
          },
        );
      }
    }
    
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Theme.of(context).colorScheme.primary,
            Theme.of(context).colorScheme.primaryContainer,
          ],
        ),
      ),
      child: const Icon(
        Icons.mosque,
        size: 100,
        color: Colors.white30,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_selectedIndex == 0) {
      return Scaffold(
        body: _buildHomeContent(),
        bottomNavigationBar: _buildBottomNavigation(),
      );
    }
    
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex - 1,
        children: _navigationItems
            .skip(1)
            .map((item) => item.screen!)
            .toList(),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }
  
  Widget _buildHomeContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (_currentMasjid == null) {
      return const Center(
        child: Text('Sila pilih masjid'),
      );
    }
    
    return CustomScrollView(
      slivers: [
        // App Bar with Masjid Name
        SliverAppBar(
          expandedHeight: 250,
          pinned: true,
          flexibleSpace: FlexibleSpaceBar(
            title: GestureDetector(
              onTap: _handleAdminAccess,
              child: Text(
                _currentMasjid!.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(
                      blurRadius: 10.0,
                      color: Colors.black54,
                      offset: Offset(2.0, 2.0),
                    ),
                  ],
                ),
              ),
            ),
            background: Stack(
              fit: StackFit.expand,
              children: [
                _buildMasjidImage(),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withOpacity(0.7),
                      ],
                    ),
                  ),
                ),
                // Admin/Developer badge
                if (_isAdmin || _isDeveloper)
                  Positioned(
                    top: MediaQuery.of(context).padding.top + 8,
                    right: 16,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _isDeveloper ? Colors.orange : Colors.green,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isDeveloper ? Icons.code : Icons.admin_panel_settings,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isDeveloper ? 'Developer' : 'Admin',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.swap_horiz),
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const MasjidSelectionScreen(),
                  ),
                );
              },
              tooltip: 'Tukar Masjid',
            ),
          ],
        ),
        
        // Welcome Message
        SliverToBoxAdapter(
          child: FadeTransition(
            opacity: _fadeController,
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    'Selamat Datang ke',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    _currentMasjid!.name,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _currentMasjid!.address,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
        
        // AJK Slideshow
        if (_ajkMembers != null && _ajkMembers!.isNotEmpty)
          SliverToBoxAdapter(
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: _slideController,
                curve: Curves.easeOut,
              )),
              child: Container(
                height: 200,
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  elevation: 4,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Ahli Jawatankuasa Masjid',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _ajkPageController,
                          itemCount: _ajkMembers!.length,
                          itemBuilder: (context, index) {
                            final member = _ajkMembers![index];
                            return _buildAJKCard(member);
                          },
                        ),
                      ),
                      // Page indicators
                      Container(
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            _ajkMembers!.length,
                            (index) => Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _currentAjkPage == index
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade400,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        
        // Monthly Lecture Schedule
        SliverToBoxAdapter(
          child: Container(
            margin: const EdgeInsets.all(16),
            child: Card(
              elevation: 4,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Jadual Kuliah Bulanan',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () {
                            setState(() => _selectedIndex = 3);
                          },
                        ),
                      ],
                    ),
                  ),
                  _buildLectureSchedule(),
                ],
              ),
            ),
          ),
        ),
        
        // Quick Actions
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tindakan Pantas',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  childAspectRatio: 1.0,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  children: [
                    _buildQuickActionCard(
                      icon: Icons.person_add,
                      label: 'Daftar Ahli',
                      color: Colors.blue,
                      onTap: () {
                        setState(() => _selectedIndex = 5);
                      },
                    ),
                    _buildQuickActionCard(
                      icon: Icons.announcement,
                      label: 'Pengumuman',
                      color: Colors.orange,
                      onTap: () {
                        setState(() => _selectedIndex = 2);
                      },
                    ),
                    _buildQuickActionCard(
                      icon: Icons.volunteer_activism,
                      label: 'Khairat',
                      color: Colors.green,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BorangScreen(
                              initialFormType: FormType.khairat,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                
                // Admin Panel button (only show if authenticated)
                if (_isAdmin || _isDeveloper) ...[
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => AdminPanelScreen(
                              isDeveloperMode: _isDeveloper,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.admin_panel_settings),
                      label: Text(_isDeveloper ? 'Developer Panel' : 'Panel Admin'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _isDeveloper ? Colors.orange : null,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
  
  Widget _buildAJKCard(AJKMember member) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundImage: member.imageUrl != null
                ? NetworkImage(member.imageUrl!)
                : null,
            child: member.imageUrl == null
                ? Text(
                    member.name[0].toUpperCase(),
                    style: const TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  member.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  member.position,
                  style: TextStyle(
                    fontSize: 16,
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.phone, size: 16),
                    const SizedBox(width: 4),
                    Text(member.phoneNumber),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildLectureSchedule() {
    if (_upcomingLectures.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Column(
            children: [
              Icon(
                Icons.event_busy,
                size: 48,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 8),
              Text(
                'Tiada kuliah dijadualkan',
                style: TextStyle(
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }
    
    // Group lectures by type
    final subuhLectures = _upcomingLectures
        .where((l) => l.type == LectureType.subuh)
        .take(3)
        .toList();
    final dhuhaLectures = _upcomingLectures
        .where((l) => l.type == LectureType.dhuha)
        .take(3)
        .toList();
    final maghribLectures = _upcomingLectures
        .where((l) => l.type == LectureType.maghrib)
        .take(3)
        .toList();
    
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          if (subuhLectures.isNotEmpty) ...[
            _buildLectureTypeSection('Kuliah Subuh', subuhLectures, Colors.indigo),
            const Divider(),
          ],
          if (dhuhaLectures.isNotEmpty) ...[
            _buildLectureTypeSection('Kuliah Dhuha', dhuhaLectures, Colors.orange),
            const Divider(),
          ],
          if (maghribLectures.isNotEmpty) ...[
            _buildLectureTypeSection('Kuliah Maghrib', maghribLectures, Colors.deepPurple),
          ],
        ],
      ),
    );
  }
  
  Widget _buildLectureTypeSection(String title, List<Lecture> lectures, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 20,
              color: color,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...lectures.map((lecture) => ListTile(
          leading: CircleAvatar(
            backgroundImage: lecture.speakerImageUrl != null
                ? NetworkImage(lecture.speakerImageUrl!)
                : null,
            child: lecture.speakerImageUrl == null
                ? const Icon(Icons.person)
                : null,
          ),
          title: Text(lecture.title),
          subtitle: Text(
            '${lecture.speaker} • ${_formatDate(lecture.dateTime)}',
          ),
          trailing: Text(
            _formatTime(lecture.dateTime),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          onTap: () {
            setState(() => _selectedIndex = 3);
          },
        )).toList(),
      ],
    );
  }
  
  Widget _buildQuickActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: color.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 36,
              color: color,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildBottomNavigation() {
    return NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        setState(() {
          _selectedIndex = index;
        });
      },
      destinations: _navigationItems.map((item) {
        return NavigationDestination(
          icon: Icon(item.icon),
          label: item.label,
        );
      }).toList(),
    );
  }
  
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = date.difference(now);
    
    if (difference.inDays == 0) {
      return 'Hari Ini';
    } else if (difference.inDays == 1) {
      return 'Esok';
    } else if (difference.inDays < 7) {
      final days = ['Isnin', 'Selasa', 'Rabu', 'Khamis', 'Jumaat', 'Sabtu', 'Ahad'];
      return days[date.weekday - 1];
    } else {
      return '${date.day}/${date.month}';
    }
  }
  
  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
  
  @override
  void dispose() {
    _slideController.dispose();
    _fadeController.dispose();
    _ajkPageController?.dispose();
    _ajkTimer?.cancel();
    super.dispose();
  }
}

// Meta-structure for navigation items
class NavigationItem {
  final IconData icon;
  final String label;
  final Widget? screen;

  const NavigationItem({
    required this.icon,
    required this.label,
    this.screen,
  });
}