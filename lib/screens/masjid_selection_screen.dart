import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models.dart';
import '../services/masjid_service.dart';
import '../services/location_service.dart';
import '../services/qariah_service.dart';
import '../services/storage_service.dart';
import '../services/google_drive_service.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class MasjidSelectionScreen extends StatefulWidget {
  const MasjidSelectionScreen({Key? key}) : super(key: key);

  @override
  State<MasjidSelectionScreen> createState() => _MasjidSelectionScreenState();
}

class _MasjidSelectionScreenState extends State<MasjidSelectionScreen> 
    with TickerProviderStateMixin {
  final MasjidService _masjidService = MasjidService.instance;
  final LocationService _locationService = LocationService.instance;
  final StorageService _storageService = StorageService.instance;
  final GoogleDriveService _driveService = GoogleDriveService.instance;
  
  // Enhanced data structures
  List<Masjid> _allMasjids = [];
  List<Masjid> _nearbyMasjids = [];
  List<Masjid> _searchResults = [];
  List<Masjid> _displayMasjids = [];
  
  // State management
  bool _isLoading = true;
  bool _isSearchingByLocation = false;
  bool _hasActiveSearch = false;
  bool _isLoadingMore = false;
  bool _isDeveloperMode = false;
  bool _isFirstTimeSetup = false;
  bool _isCheckingCode = false;
  bool _hasCheckedOnboarding = false;
  bool _showRoleSelection = false;
  String? _userRole;
  
  // Onboarding code controller
  final _codeController = TextEditingController();
  final _codeFocusNode = FocusNode();
  
  // Developer access tracking
  int _developerTapCount = 0;
  DateTime? _lastDeveloperTap;
  
  // Enhanced search
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _debounceTimer;
  String _lastSearchQuery = '';
  
  // Form controllers for new masjid
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _postcodeController = TextEditingController();
  final _adminPasswordController = TextEditingController();
  final _qariahCodeController = TextEditingController();
  final _driveUrlController = TextEditingController();
  
  // User registration controllers
  final _emailController = TextEditingController();
  final _userNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  
  String? _selectedState;
  
  // Location management
  Position? _currentPosition;
  double? _masjidLatitude;
  double? _masjidLongitude;
  bool _isGettingLocation = false;
  StreamSubscription<Position>? _positionStream;
  
  // Pagination
  static const int _pageSize = 10;
  int _currentPage = 0;
  final ScrollController _scrollController = ScrollController();
  
  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _checkOnboardingCode();
    _setupScrollListener();
    _startLocationTracking();
  }
  
  Future<void> _checkOnboardingCode() async {
    setState(() => _isLoading = true);
    
    try {
      final prefs = await _storageService.getSharedPreferences();
      final savedMasjidCode = prefs.getString('saved_masjid_code');
      final savedUserRole = prefs.getString('user_role');
      
      // Check if user already logged in
      final authService = AuthService();
      final currentUser = await authService.getCurrentUserData();
      
      if (currentUser != null && savedMasjidCode != null) {
        debugPrint('MasjidSelection: User already logged in as ${currentUser.role}');
        
        await _masjidService.initialize();
        _allMasjids = _masjidService.masjidList;
        
        final masjid = _masjidService.getMasjidByCode(savedMasjidCode);
        
        if (masjid != null) {
          await _masjidService.setCurrentMasjid(masjid.id);
          
          if (mounted) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const HomeScreen()),
            );
          }
          return;
        }
      }
      
      // Show role selection for new users
      setState(() => _showRoleSelection = true);
      
      await _initializeData();
      
    } catch (e) {
      debugPrint('MasjidSelection: Onboarding check error: $e');
      await _initializeData();
    } finally {
      setState(() {
        _isLoading = false;
        _hasCheckedOnboarding = true;
      });
    }
  }
  
  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeInOut,
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    
    _fadeController.forward();
    _slideController.forward();
  }
  
  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= 
          _scrollController.position.maxScrollExtent - 200) {
        _loadMoreMasjids();
      }
    });
  }
  
  Future<void> _startLocationTracking() async {
    if (await _locationService.getPermissionStatus() == LocationPermission.always ||
        await _locationService.getPermissionStatus() == LocationPermission.whileInUse) {
      _positionStream = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          distanceFilter: 100,
        ),
      ).listen((position) {
        if (mounted && _currentPosition != null) {
          final distance = _locationService.calculateDistance(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            position.latitude,
            position.longitude,
          );
          
          if (distance > 500) {
            _currentPosition = position;
            _loadNearbyMasjids();
          }
        }
      });
    }
  }
  
  Future<void> _initializeData() async {
    if (!_hasCheckedOnboarding) {
      setState(() => _isLoading = true);
    }
    
    try {
      await _masjidService.initialize();
      _allMasjids = _masjidService.masjidList;
      
      _isFirstTimeSetup = _allMasjids.isEmpty;
      _isDeveloperMode = _masjidService.isDeveloperMode;
      
      debugPrint('MasjidSelection: Total masjids loaded: ${_allMasjids.length}');
      debugPrint('MasjidSelection: First time setup: $_isFirstTimeSetup');
      debugPrint('MasjidSelection: Developer mode: $_isDeveloperMode');
      
      await _loadNearbyMasjids();
      
    } catch (e) {
      debugPrint('MasjidSelection: Initialization error: $e');
      _showErrorSnackBar('Gagal memuatkan data masjid');
    } finally {
      if (!_hasCheckedOnboarding) {
        setState(() => _isLoading = false);
      }
    }
  }
  
  Future<void> _loadNearbyMasjids() async {
    if (_isSearchingByLocation) return;
    
    setState(() => _isSearchingByLocation = true);
    
    try {
      final position = await _locationService.getCurrentLocation();
      if (position != null) {
        _currentPosition = position;
        debugPrint('MasjidSelection: Current location - '
                  'Lat:${position.latitude} Lng:${position.longitude}');
        
        final nearbyMasjids = _masjidService.getMasjidsByLocation(
          position.latitude,
          position.longitude,
          radiusKm: 5.0,
        );
        
        debugPrint('MasjidSelection: Found ${nearbyMasjids.length} nearby masjids');
        
        setState(() {
          _nearbyMasjids = nearbyMasjids.take(5).toList();
          _updateDisplayList();
        });
      } else {
        debugPrint('MasjidSelection: Could not get current location');
        _showLocationError();
      }
    } catch (e) {
      debugPrint('MasjidSelection: Location search error: $e');
      _showLocationError();
    } finally {
      setState(() => _isSearchingByLocation = false);
    }
  }
  
  void _showLocationError() {
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Lokasi Tidak Tersedia'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_off,
                size: 48,
                color: Colors.orange,
              ),
              const SizedBox(height: 16),
              const Text(
                'Tidak dapat mendapatkan lokasi semasa. '
                'Sila pastikan GPS diaktifkan dan berikan kebenaran lokasi.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _locationService.openLocationSettings();
              },
              child: const Text('Tetapan'),
            ),
          ],
        ),
      );
    }
  }
  
  Future<void> _showRoleSelectionDialog() async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mosque, size: 60, color: Theme.of(context).primaryColor),
              const SizedBox(height: 16),
              Text(
                'Selamat Datang ke MasjidKu',
                style: Theme.of(context).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Sila pilih peranan anda',
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              
              Card(
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    _showAdminRegistrationDialog();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.admin_panel_settings, 
                             size: 40, 
                             color: Theme.of(context).primaryColor),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Admin/IT Masjid',
                                   style: Theme.of(context).textTheme.titleMedium),
                              Text('Daftar masjid baru',
                                   style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: 12),
              
              Card(
                child: InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _userRole = 'qariah');
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.people, 
                             size: 40, 
                             color: Theme.of(context).primaryColor),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Anak Qariah',
                                   style: Theme.of(context).textTheme.titleMedium),
                              Text('Sertai masjid sedia ada',
                                   style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAdminRegistrationDialog() async {
    _clearControllers();
    String? generatedCode;
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                      Row(
                        children: [
                          Icon(Icons.admin_panel_settings, 
                               size: 32, 
                               color: Theme.of(context).primaryColor),
                          const SizedBox(width: 12),
                          Text('Daftar Admin Masjid',
                               style: Theme.of(context).textTheme.headlineSmall),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      Text('Maklumat Admin', 
                           style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _userNameController,
                        decoration: InputDecoration(
                          labelText: 'Nama Penuh *',
                          prefixIcon: const Icon(Icons.person),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _emailController,
                        decoration: InputDecoration(
                          labelText: 'Email *',
                          prefixIcon: const Icon(Icons.email),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) {
                          if (v?.isEmpty ?? true) return 'Required';
                          if (!v!.contains('@')) return 'Invalid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _phoneController,
                        decoration: InputDecoration(
                          labelText: 'No. Telefon *',
                          prefixIcon: const Icon(Icons.phone),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        keyboardType: TextInputType.phone,
                        validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _passwordController,
                        decoration: InputDecoration(
                          labelText: 'Kata Laluan *',
                          prefixIcon: const Icon(Icons.lock),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        obscureText: true,
                        validator: (v) {
                          if (v?.isEmpty ?? true) return 'Required';
                          if (v!.length < 6) return 'Min 6 characters';
                          return null;
                        },
                      ),
                      
                      const SizedBox(height: 24),
                      const Divider(),
                      const SizedBox(height: 16),
                      
                      Text('Maklumat Masjid', 
                           style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Nama Masjid *',
                          prefixIcon: const Icon(Icons.mosque),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _addressController,
                        decoration: InputDecoration(
                          labelText: 'Alamat *',
                          prefixIcon: const Icon(Icons.location_on),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        maxLines: 2,
                        validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _postcodeController,
                              decoration: InputDecoration(
                                labelText: 'Poskod *',
                                prefixIcon: const Icon(Icons.pin),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(5),
                              ],
                              validator: (v) {
                                if (v?.isEmpty ?? true) return 'Required';
                                if (v!.length != 5) return 'Must be 5 digits';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedState,
                              decoration: InputDecoration(
                                labelText: 'Negeri *',
                                prefixIcon: const Icon(Icons.map),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              items: QariahService.malaysianStates
                                  .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(s),
                                  ))
                                  .toList(),
                              onChanged: (v) => setDialogState(() => _selectedState = v),
                              validator: (v) => v == null ? 'Required' : null,
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 24),
                      
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Batal'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                generatedCode = _generateUniqueCode();
                                
                                final masjid = Masjid(
                                  name: _nameController.text.trim(),
                                  address: _addressController.text.trim(),
                                  postcode: _postcodeController.text.trim(),
                                  state: _selectedState!,
                                  adminPassword: _passwordController.text.trim(),
                                  qariahCode: generatedCode,
                                  latitude: _masjidLatitude,
                                  longitude: _masjidLongitude,
                                );
                                
                                await _masjidService.addMasjid(masjid);
                                
                                final authService = AuthService();
                                await authService.registerMasjidAdmin(
                                  email: _emailController.text,
                                  password: _passwordController.text,
                                  name: _userNameController.text,
                                  phoneNumber: _phoneController.text,
                                  masjidId: masjid.id,
                                );
                                
                                final prefs = await _storageService.getSharedPreferences();
                                await prefs.setString('saved_masjid_code', generatedCode!);
                                await prefs.setString('user_role', 'admin');
                                
                                Navigator.pop(context);
                                _showQRCodeDialog(generatedCode!, masjid.name);
                              }
                            },
                            icon: const Icon(Icons.save),
                            label: const Text('Daftar'),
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
      ),
    );
  }

  String _generateUniqueCode() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random();
    String code;
    
    do {
      code = List.generate(6, (_) => chars[random.nextInt(chars.length)]).join();
    } while (_masjidService.getMasjidByCode(code) != null);
    
    return code;
  }

  Future<void> _showQRCodeDialog(String code, String masjidName) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Pendaftaran Berjaya!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Kod Masjid untuk $masjidName:'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    code,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 16),
                  QrImageView(
                    data: code,
                    version: QrVersions.auto,
                    size: 200.0,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Kongsi kod/QR ini kepada anak qariah untuk mendaftar',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const HomeScreen()),
              );
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkMasjidCodeForQariah(String code) async {
    if (code.trim().isEmpty) return;
    
    setState(() => _isCheckingCode = true);
    
    try {
      final masjid = _masjidService.getMasjidByCode(code.trim());
      
      if (masjid != null) {
        await _showQariahRegistrationDialog(masjid);
      } else {
        _showSnackBar('Kod masjid tidak sah', isError: true);
      }
    } finally {
      setState(() => _isCheckingCode = false);
    }
  }

  Future<void> _showQariahRegistrationDialog(Masjid masjid) async {
    _clearControllers();
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.mosque, size: 48, color: Theme.of(context).primaryColor),
                  const SizedBox(height: 16),
                  Text(masjid.name,
                       style: Theme.of(context).textTheme.headlineSmall,
                       textAlign: TextAlign.center),
                  Text(masjid.address,
                       style: Theme.of(context).textTheme.bodySmall,
                       textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  
                  TextFormField(
                    controller: _userNameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Penuh',
                      prefixIcon: Icon(Icons.person),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  
                  TextFormField(
                    controller: _emailController,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) => v?.contains('@') ?? false ? null : 'Invalid email',
                  ),
                  const SizedBox(height: 16),
                  
                  TextFormField(
                    controller: _phoneController,
                    decoration: const InputDecoration(
                      labelText: 'No. Telefon',
                      prefixIcon: Icon(Icons.phone),
                    ),
                    keyboardType: TextInputType.phone,
                    validator: (v) => v?.isEmpty ?? true ? 'Required' : null,
                  ),
                  const SizedBox(height: 16),
                  
                  TextFormField(
                    controller: _passwordController,
                    decoration: const InputDecoration(
                      labelText: 'Kata Laluan',
                      prefixIcon: Icon(Icons.lock),
                      helperText: 'Minimum 6 aksara',
                    ),
                    obscureText: true,
                    validator: (v) {
                      if (v?.isEmpty ?? true) return 'Required';
                      if (v!.length < 6) return 'Min 6 characters';
                      return null;
                    },
                  ),
                  
                  const SizedBox(height: 24),
                  
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () async {
                          if (_formKey.currentState!.validate()) {
                            final authService = AuthService();
                            await authService.registerQariah(
                              email: _emailController.text,
                              password: _passwordController.text,
                              name: _userNameController.text,
                              phoneNumber: _phoneController.text,
                              masjidCode: masjid.qariahCode!,
                            );
                            
                            final prefs = await _storageService.getSharedPreferences();
                            await prefs.setString('saved_masjid_code', masjid.qariahCode!);
                            await prefs.setString('user_role', 'qariah');
                            
                            await _masjidService.setCurrentMasjid(masjid.id);
                            
                            Navigator.pop(context);
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(builder: (_) => const HomeScreen()),
                            );
                          }
                        },
                        child: const Text('Daftar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  Future<void> _checkMasjidCode(String code) async {
    if (code.trim().isEmpty) return;
    
    setState(() => _isCheckingCode = true);
    
    try {
      if (_allMasjids.isEmpty) {
        await _masjidService.initialize();
        _allMasjids = _masjidService.masjidList;
      }
      
      final masjid = _masjidService.getMasjidByCode(code.trim());
      
      if (masjid != null) {
        final prefs = await _storageService.getSharedPreferences();
        await prefs.setString('saved_masjid_code', code.trim());
        
        await _masjidService.setCurrentMasjid(masjid.id);
        
        if (mounted) {
          _showSnackBar('Masjid ${masjid.name} dipilih', isSuccess: true);
          
          Navigator.pushReplacement(
            context,
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) => 
                  const HomeScreen(),
              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.0, 0.1),
                      end: Offset.zero,
                    ).animate(CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutCubic,
                    )),
                    child: child,
                  ),
                );
              },
            ),
          );
        }
      } else {
        _showSnackBar('Kod masjid tidak sah', isError: true);
        _codeController.clear();
      }
    } catch (e) {
      debugPrint('MasjidSelection: Code check error: $e');
      _showSnackBar('Ralat semasa menyemak kod', isError: true);
    } finally {
      setState(() => _isCheckingCode = false);
    }
  }
  
  void _performSearch(String query) {
    _debounceTimer?.cancel();
    
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      final trimmedQuery = query.trim();
      
      if (trimmedQuery == _lastSearchQuery) return;
      _lastSearchQuery = trimmedQuery;
      
      setState(() {
        if (trimmedQuery.isEmpty) {
          _hasActiveSearch = false;
          _searchResults = [];
        } else if (_isPostcode(trimmedQuery)) {
          _hasActiveSearch = true;
          _searchResults = _allMasjids.where((masjid) {
            return masjid.postcode == trimmedQuery;
          }).toList();
        } else {
          _hasActiveSearch = true;
          _searchResults = _performFuzzySearch(trimmedQuery);
        }
        
        _currentPage = 0;
        _updateDisplayList();
      });
    });
  }
  
  List<Masjid> _performFuzzySearch(String query) {
    final searchLower = query.toLowerCase();
    final results = <MapEntry<Masjid, double>>[];
    
    for (final masjid in _allMasjids) {
      double score = 0;
      
      if (masjid.name.toLowerCase() == searchLower) {
        score = 1.0;
      } else if (masjid.name.toLowerCase().contains(searchLower)) {
        score = 0.8;
      } else if (masjid.address.toLowerCase().contains(searchLower)) {
        score = 0.6;
      } else if (masjid.state.toLowerCase().contains(searchLower)) {
        score = 0.4;
      } else {
        final nameSimilarity = _calculateSimilarity(
          masjid.name.toLowerCase(), 
          searchLower
        );
        if (nameSimilarity > 0.5) {
          score = nameSimilarity * 0.7;
        }
      }
      
      if (score > 0) {
        results.add(MapEntry(masjid, score));
      }
    }
    
    results.sort((a, b) => b.value.compareTo(a.value));
    
    return results.map((e) => e.key).toList();
  }
  
  double _calculateSimilarity(String s1, String s2) {
    if (s1.isEmpty || s2.isEmpty) return 0.0;
    
    final maxLength = s1.length > s2.length ? s1.length : s2.length;
    final distance = _levenshteinDistance(s1, s2);
    
    return 1.0 - (distance / maxLength);
  }
  
  int _levenshteinDistance(String s1, String s2) {
    final m = s1.length;
    final n = s2.length;
    final dp = List.generate(m + 1, (_) => List.filled(n + 1, 0));
    
    for (int i = 0; i <= m; i++) dp[i][0] = i;
    for (int j = 0; j <= n; j++) dp[0][j] = j;
    
    for (int i = 1; i <= m; i++) {
      for (int j = 1; j <= n; j++) {
        if (s1[i - 1] == s2[j - 1]) {
          dp[i][j] = dp[i - 1][j - 1];
        } else {
          dp[i][j] = 1 + [
            dp[i - 1][j],
            dp[i][j - 1],
            dp[i - 1][j - 1]
          ].reduce((a, b) => a < b ? a : b);
        }
      }
    }
    
    return dp[m][n];
  }
  
  bool _isPostcode(String value) {
    return RegExp(r'^\d{5}$').hasMatch(value);
  }
  
  void _updateDisplayList() {
    List<Masjid> sourceList;
    
    if (_hasActiveSearch) {
      sourceList = _searchResults;
    } else {
      sourceList = _nearbyMasjids.isEmpty ? _allMasjids : _nearbyMasjids;
    }
    
    final startIndex = 0;
    final endIndex = (_currentPage + 1) * _pageSize;
    
    _displayMasjids = sourceList.take(endIndex).toList();
  }
  
  Future<void> _loadMoreMasjids() async {
    if (_isLoadingMore) return;
    
    setState(() => _isLoadingMore = true);
    
    await Future.delayed(const Duration(milliseconds: 300));
    
    setState(() {
      _currentPage++;
      _updateDisplayList();
      _isLoadingMore = false;
    });
  }
  
  void _handleDeveloperTap() {
    final now = DateTime.now();
    
    if (_lastDeveloperTap != null && 
        now.difference(_lastDeveloperTap!).inSeconds > 3) {
      _developerTapCount = 0;
    }
    
    _lastDeveloperTap = now;
    _developerTapCount++;
    
    if (_developerTapCount >= 7) {
      _developerTapCount = 0;
      _showDeveloperLogin();
    }
  }
  
  Future<void> _showDeveloperLogin() async {
    final passwordController = TextEditingController();
    
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Developer Access'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Masukkan kata laluan developer untuk akses penuh'),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              decoration: const InputDecoration(
                labelText: 'Kata Laluan Developer',
                prefixIcon: Icon(Icons.lock),
              ),
              obscureText: true,
              autofocus: true,
              onSubmitted: (value) {
                if (value == MasjidService.MASTER_PASSWORD) {
                  Navigator.pop(context, true);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kata laluan tidak betul'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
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
              if (passwordController.text == MasjidService.MASTER_PASSWORD) {
                Navigator.pop(context, true);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Kata laluan tidak betul'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            child: const Text('Log Masuk'),
          ),
        ],
      ),
    );
    
    if (result == true) {
      await _masjidService.authenticateAdmin(
        _allMasjids.isNotEmpty ? _allMasjids.first.id : 'developer',
        MasjidService.MASTER_PASSWORD,
      );
      
      setState(() {
        _isDeveloperMode = true;
      });
      
      _showSnackBar('Developer mode diaktifkan', isSuccess: true);
    }
  }
  
  Future<void> _getLocationForNewMasjid() async {
    setState(() => _isGettingLocation = true);
    
    try {
      final permission = await _locationService.getPermissionStatus();
      if (permission == LocationPermission.denied) {
        final result = await Geolocator.requestPermission();
        if (result == LocationPermission.denied ||
            result == LocationPermission.deniedForever) {
          _showSnackBar(
            'Kebenaran lokasi diperlukan untuk mendapatkan koordinat GPS',
            isError: true,
          );
          setState(() => _isGettingLocation = false);
          return;
        }
      }
      
      final position = await _locationService.getCurrentLocation();
      if (position != null) {
        setState(() {
          _masjidLatitude = position.latitude;
          _masjidLongitude = position.longitude;
        });
        
        _showSnackBar('Lokasi berjaya diperolehi', isSuccess: true);
      } else {
        _showSnackBar('Tidak dapat mendapatkan lokasi', isError: true);
      }
    } catch (e) {
      debugPrint('MasjidSelection: Get location error: $e');
      _showSnackBar('Ralat mendapatkan lokasi', isError: true);
    } finally {
      setState(() => _isGettingLocation = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _handleDeveloperTap,
          child: const Text('Pilih Masjid'),
        ),
        elevation: 2,
        actions: [
          if (_isDeveloperMode)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'DEV',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          PopupMenuButton<String>(
            onSelected: _handleMenuAction,
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'refresh',
                child: ListTile(
                  leading: Icon(Icons.refresh),
                  title: Text('Muat Semula'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (_isDeveloperMode) ...[
                const PopupMenuItem(
                  value: 'debug',
                  child: ListTile(
                    leading: Icon(Icons.bug_report),
                    title: Text('Debug Info'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'clear_data',
                  child: ListTile(
                    leading: Icon(Icons.delete_sweep, color: Colors.red),
                    title: Text('Padam Semua Data'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'drive_settings',
                  child: ListTile(
                    leading: Icon(Icons.cloud_sync),
                    title: Text('Google Drive Settings'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: Column(
                  children: [
                    if (!_isFirstTimeSetup && _displayMasjids.isEmpty)
                      _buildCodeInputSection(),
                    
                    if (_displayMasjids.isNotEmpty || _hasActiveSearch)
                      _buildSearchBar(),
                    
                    Expanded(
                      child: _buildResultsSection(),
                    ),
                  ],
                ),
              ),
            ),
      floatingActionButton: _buildFloatingActionButton(),
    );
  }
  
  Widget _buildCodeInputSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_showRoleSelection) ...[
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _showRoleSelectionDialog,
                    icon: const Icon(Icons.person_add),
                    label: const Text('Saya Pengguna Baru'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
          ],
          
          Row(
            children: [
              Icon(Icons.vpn_key, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Kod Masjid',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Masukkan kod masjid untuk anak qariah',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _codeController,
                  focusNode: _codeFocusNode,
                  decoration: InputDecoration(
                    hintText: 'Contoh: ABC123',
                    prefixIcon: const Icon(Icons.mosque),
                    suffixIcon: _isCheckingCode
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            icon: const Icon(Icons.arrow_forward),
                            onPressed: () => _checkMasjidCodeForQariah(_codeController.text),
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Theme.of(context).colorScheme.surface,
                  ),
                  textCapitalization: TextCapitalization.characters,
                  onSubmitted: _checkMasjidCodeForQariah,
                  enabled: !_isCheckingCode,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _codeController.clear();
                  _initializeData();
                });
              },
              child: const Text('Atau cari masjid secara manual'),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Hero(
            tag: 'search_field',
            child: Material(
              color: Colors.transparent,
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                onChanged: _performSearch,
                decoration: InputDecoration(
                  hintText: 'Cari nama masjid atau masukkan poskod (5 digit)',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _buildSearchSuffixIcons(),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(
                      color: Theme.of(context).colorScheme.primary,
                      width: 2,
                    ),
                  ),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceVariant,
                ),
              ),
            ),
          ),
          
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: _hasActiveSearch || _nearbyMasjids.isNotEmpty ? 32 : 0,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _buildSearchStatus(),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildSearchStatus() {
    if (_hasActiveSearch && _searchController.text.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(
              Icons.search,
              size: 16,
              color: Theme.of(context).colorScheme.secondary,
            ),
            const SizedBox(width: 4),
            Text(
              _isPostcode(_searchController.text.trim())
                  ? 'Masjid dalam poskod ${_searchController.text}'
                  : 'Hasil carian untuk "${_searchController.text}"',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
            const Spacer(),
            Text(
              '${_searchResults.length} masjid',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.secondary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    } else if (!_hasActiveSearch && _nearbyMasjids.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(
              Icons.near_me,
              size: 16,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 4),
            Text(
              'Masjid Terdekat (dalam 5km)',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }
    
    return const SizedBox.shrink();
  }
  
  Widget? _buildSearchSuffixIcons() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_searchController.text.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.clear),
            onPressed: () {
              _searchController.clear();
              _performSearch('');
              _searchFocusNode.unfocus();
            },
          ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: _isSearchingByLocation ? 48 : 0,
          child: _isSearchingByLocation
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const SizedBox.shrink(),
        ),
        IconButton(
          icon: Icon(
            Icons.my_location,
            color: _nearbyMasjids.isNotEmpty
                ? Theme.of(context).colorScheme.primary
                : null,
          ),
          onPressed: _isSearchingByLocation ? null : _loadNearbyMasjids,
          tooltip: 'Muat semula masjid berhampiran',
        ),
      ],
    );
  }
  
  Widget _buildResultsSection() {
    if (_isFirstTimeSetup) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.mosque,
              size: 80,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 24),
            Text(
              'Selamat Datang!',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                'Anda adalah pengguna pertama. Sila tambah masjid anda untuk memulakan pengurusan digital.',
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: _showAddMasjidDialog,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Masjid Pertama'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
            ),
          ],
        ),
      );
    }
    
    if (_hasActiveSearch) {
      if (_searchResults.isEmpty) {
        return _buildEmptySearchState();
      }
      return _buildMasjidList(_displayMasjids);
    }
    
    if (_nearbyMasjids.isEmpty && !_isSearchingByLocation && _allMasjids.isNotEmpty) {
      return _buildNoNearbyState();
    }
    
    if (_isSearchingByLocation && _displayMasjids.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Mencari masjid berhampiran...'),
          ],
        ),
      );
    }
    
    return _buildMasjidList(_displayMasjids);
  }
  
  Widget _buildMasjidList(List<Masjid> masjids) {
    return RefreshIndicator(
      onRefresh: () async {
        await _initializeData();
      },
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.only(bottom: 80, top: 8),
        itemCount: masjids.length + (_isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == masjids.length) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            );
          }
          
          final masjid = masjids[index];
          return AnimatedBuilder(
            animation: _fadeController,
            builder: (context, child) {
              return FadeTransition(
                opacity: CurvedAnimation(
                  parent: _fadeController,
                  curve: Interval(
                    index * 0.1,
                    1.0,
                    curve: Curves.easeOut,
                  ),
                ),
                child: child!,
              );
            },
            child: _buildMasjidCard(masjid),
          );
        },
      ),
    );
  }
  
  Widget _buildMasjidCard(Masjid masjid) {
    final distance = _currentPosition != null && 
                    masjid.latitude != null && 
                    masjid.longitude != null
        ? _locationService.calculateDistance(
            _currentPosition!.latitude,
            _currentPosition!.longitude,
            masjid.latitude!,
            masjid.longitude!,
          ) / 1000
        : null;
    
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: () => _selectMasjid(masjid),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Hero(
                tag: 'masjid_image_${masjid.id}',
                child: Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: _buildMasjidImage(masjid),
                ),
              ),
              const SizedBox(width: 16),
              
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            masjid.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (masjid.qariahCode != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              masjid.qariahCode!,
                              style: TextStyle(
                                fontSize: 10,
                                color: Theme.of(context).colorScheme.secondary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      masjid.address,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 14,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${masjid.postcode} ${masjid.state}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.secondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (distance != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${distance.toStringAsFixed(1)} km',
                              style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(context).colorScheme.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                        if (masjid.latitude != null && masjid.longitude != null) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.gps_fixed,
                            size: 14,
                            color: Colors.green,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.arrow_forward_ios,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildMasjidImage(Masjid masjid) {
    if (masjid.imageUrl != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          masjid.imageUrl!,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.mosque,
              size: 30,
              color: Theme.of(context).colorScheme.primary,
            );
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            
            return Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
                strokeWidth: 2,
              ),
            );
          },
        ),
      );
    }
    
    return Icon(
      Icons.mosque,
      size: 30,
      color: Theme.of(context).colorScheme.primary,
    );
  }
  
  Widget _buildEmptySearchState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'Tiada masjid dijumpai',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _isPostcode(_searchController.text.trim())
                ? 'Tiada masjid dalam poskod ${_searchController.text}'
                : 'Cuba cari dengan nama atau poskod lain',
            style: TextStyle(color: Colors.grey[500]),
            textAlign: TextAlign.center,
          ),
          if (_isDeveloperMode) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _showAddMasjidDialog,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Masjid Baru'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  Widget _buildNoNearbyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_off,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'Tiada masjid berhampiran',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Sila cari masjid menggunakan nama atau poskod',
            style: TextStyle(color: Colors.grey[500]),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _loadNearbyMasjids,
                icon: const Icon(Icons.refresh),
                label: const Text('Cuba Lagi'),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () {
                  _searchFocusNode.requestFocus();
                },
                icon: const Icon(Icons.search),
                label: const Text('Cari Masjid'),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  Widget? _buildFloatingActionButton() {
    if (_isDeveloperMode && !_isFirstTimeSetup) {
      return AnimatedScale(
        scale: _isLoading ? 0 : 1,
        duration: const Duration(milliseconds: 200),
        child: FloatingActionButton.extended(
          onPressed: _showAddMasjidDialog,
          icon: const Icon(Icons.add),
          label: const Text('Tambah Masjid'),
          heroTag: 'add_masjid_fab',
          backgroundColor: Colors.orange,
        ),
      );
    }
    
    return null;
  }
  
  Future<void> _selectMasjid(Masjid masjid) async {
    final success = await _masjidService.setCurrentMasjid(masjid.id);
    
    if (success && mounted) {
      if (masjid.qariahCode != null) {
        final prefs = await _storageService.getSharedPreferences();
        await prefs.setString('saved_masjid_code', masjid.qariahCode!);
      }
      
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => 
              const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.0, 0.1),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                )),
                child: child,
              ),
            );
          },
        ),
      );
    }
  }
  
  Future<void> _showAddMasjidDialog() async {
    _clearControllers();
    _masjidLatitude = null;
    _masjidLongitude = null;
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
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
                      Row(
                        children: [
                          Icon(
                            Icons.mosque,
                            size: 32,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Tambah Masjid Baru',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          labelText: 'Nama Masjid *',
                          prefixIcon: const Icon(Icons.mosque),
                          helperText: 'Cth: Masjid Al-Falah',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        textCapitalization: TextCapitalization.words,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Sila masukkan nama masjid';
                          }
                          if (value.trim().length < 3) {
                            return 'Nama masjid terlalu pendek';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _addressController,
                        decoration: InputDecoration(
                          labelText: 'Alamat *',
                          prefixIcon: const Icon(Icons.location_on),
                          alignLabelWithHint: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        maxLines: 2,
                        textCapitalization: TextCapitalization.sentences,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Sila masukkan alamat';
                          }
                          if (value.trim().length < 10) {
                            return 'Alamat terlalu pendek';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _postcodeController,
                              decoration: InputDecoration(
                                labelText: 'Poskod *',
                                prefixIcon: const Icon(Icons.markunread_mailbox),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(5),
                              ],
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Sila masukkan poskod';
                                }
                                if (value.length != 5) {
                                  return 'Poskod mesti 5 digit';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _selectedState,
                              decoration: InputDecoration(
                                labelText: 'Negeri *',
                                prefixIcon: const Icon(Icons.location_city),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              isExpanded: true,
                              items: QariahService.malaysianStates
                                  .map((state) => DropdownMenuItem(
                                        value: state,
                                        child: Text(
                                          state,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ))
                                  .toList(),
                              onChanged: (value) {
                                setDialogState(() => _selectedState = value);
                              },
                              validator: (value) {
                                if (value == null) {
                                  return 'Sila pilih negeri';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceVariant,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _masjidLatitude != null
                                ? Colors.green
                                : Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.gps_fixed,
                                      size: 20,
                                      color: _masjidLatitude != null
                                          ? Colors.green
                                          : null,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Lokasi GPS',
                                      style: Theme.of(context).textTheme.titleSmall,
                                    ),
                                  ],
                                ),
                                if (_masjidLatitude != null && _masjidLongitude != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.green.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Row(
                                      children: const [
                                        Icon(
                                          Icons.check_circle,
                                          color: Colors.green,
                                          size: 16,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Diperolehi',
                                          style: TextStyle(
                                            color: Colors.green,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_masjidLatitude != null && _masjidLongitude != null) ...[
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Lat: ${_masjidLatitude!.toStringAsFixed(6)}',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on, size: 16),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Lng: ${_masjidLongitude!.toStringAsFixed(6)}',
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isGettingLocation
                                    ? null
                                    : () async {
                                        await _getLocationForNewMasjid();
                                        setDialogState(() {});
                                      },
                                icon: _isGettingLocation
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.my_location),
                                label: Text(
                                  _isGettingLocation
                                      ? 'Mendapatkan lokasi...'
                                      : _masjidLatitude != null
                                          ? 'Kemaskini Lokasi'
                                          : 'Dapatkan Lokasi',
                                ),
                                style: ElevatedButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '* Lokasi GPS diperlukan untuk carian masjid berhampiran',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.secondary,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      const Divider(),
                      const SizedBox(height: 16),
                      
                      Text(
                        'Maklumat Admin',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _adminPasswordController,
                        decoration: InputDecoration(
                          labelText: 'Kata Laluan Admin *',
                          prefixIcon: const Icon(Icons.lock),
                          helperText: 'Kata laluan untuk akses admin masjid',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        obscureText: true,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Sila masukkan kata laluan admin';
                          }
                          if (value.length < 6) {
                            return 'Kata laluan mesti sekurang-kurangnya 6 aksara';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _qariahCodeController,
                        decoration: InputDecoration(
                          labelText: 'Kod Qariah *',
                          prefixIcon: const Icon(Icons.vpn_key),
                          helperText: 'Kod unik untuk masjid ini (cth: MARP, MAF2025)',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        textCapitalization: TextCapitalization.characters,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Sila masukkan kod qariah';
                          }
                          if (value.trim().length < 3) {
                            return 'Kod terlalu pendek (min 3 aksara)';
                          }
                          final existingMasjid = _masjidService.getMasjidByCode(value.trim());
                          if (existingMasjid != null) {
                            return 'Kod ini sudah digunakan oleh ${existingMasjid.name}';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      
                      TextFormField(
                        controller: _driveUrlController,
                        decoration: InputDecoration(
                          labelText: 'Google Drive URL (Pilihan)',
                          prefixIcon: const Icon(Icons.cloud),
                          helperText: 'URL folder Google Drive untuk simpan data',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Batal'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: _saveMasjid,
                            icon: const Icon(Icons.save),
                            label: const Text('Simpan'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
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
      ),
    );
  }
  
  Future<void> _saveMasjid() async {
    if (_formKey.currentState!.validate()) {
      if (_masjidLatitude == null || _masjidLongitude == null) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: const [
                Icon(Icons.warning, color: Colors.orange),
                SizedBox(width: 8),
                Text('Tiada Lokasi GPS'),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Text(
                  'Masjid ini tidak akan muncul dalam carian lokasi berhampiran kerana tiada koordinat GPS.',
                ),
                SizedBox(height: 16),
                Text(
                  'Adakah anda mahu teruskan?',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                ),
                child: const Text('Teruskan'),
              ),
            ],
          ),
        );
        
        if (proceed != true) return;
      }
      
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Menyimpan masjid...'),
                ],
              ),
            ),
          ),
        ),
      );
      
      final masjid = Masjid(
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        postcode: _postcodeController.text.trim(),
        state: _selectedState!,
        adminPassword: _adminPasswordController.text.trim(),
        qariahCode: _qariahCodeController.text.trim(),
        latitude: _masjidLatitude,
        longitude: _masjidLongitude,
        metadata: {
          'driveUrl': _driveUrlController.text.trim().isEmpty 
              ? null 
              : _driveUrlController.text.trim(),
        },
      );
      
      debugPrint('MasjidSelection: Saving masjid with coordinates - '
                'Lat:${masjid.latitude} Lng:${masjid.longitude}');
      
      final success = await _masjidService.addMasjid(masjid);
      
      if (mounted) {
        Navigator.pop(context);
        Navigator.pop(context);
        
        if (success) {
          await _initializeData();
          _showSnackBar('Masjid berjaya ditambah', isSuccess: true);
          
          final addedMasjid = _allMasjids.firstWhere(
            (m) => m.name == masjid.name && m.postcode == masjid.postcode,
            orElse: () => masjid,
          );
          
          final prefs = await _storageService.getSharedPreferences();
          await prefs.setString('saved_masjid_code', masjid.qariahCode!);
          
          _selectMasjid(addedMasjid);
        } else {
          _showSnackBar(
            'Masjid dengan nama yang sama sudah wujud',
            isError: true,
          );
        }
      }
    }
  }
  
  void _clearControllers() {
    _nameController.clear();
    _addressController.clear();
    _postcodeController.clear();
    _adminPasswordController.clear();
    _qariahCodeController.clear();
    _driveUrlController.clear();
    _emailController.clear();
    _userNameController.clear();
    _phoneController.clear();
    _passwordController.clear();
    _selectedState = null;
  }
  
  void _showDebugInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Debug Info'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Total Masjids: ${_allMasjids.length}'),
              Text('Nearby Masjids: ${_nearbyMasjids.length}'),
              Text('Search Results: ${_searchResults.length}'),
              Text('Display Masjids: ${_displayMasjids.length}'),
              Text('First Time Setup: $_isFirstTimeSetup'),
              Text('Developer Mode: $_isDeveloperMode'),
              const Divider(),
              Text('Current Position: ${_currentPosition?.latitude}, '
                  '${_currentPosition?.longitude}'),
              Text('Has Active Search: $_hasActiveSearch'),
              Text('Is Loading: $_isLoading'),
              Text('Current Page: $_currentPage'),
              const Divider(),
              const Text('Masjids with GPS:'),
              ..._allMasjids
                  .where((m) => m.latitude != null && m.longitude != null)
                  .map((m) => Text('- ${m.name} (${m.latitude}, ${m.longitude})'))
                  .take(5),
              const Divider(),
              const Text('Masjids with Codes:'),
              ..._allMasjids
                  .where((m) => m.qariahCode != null)
                  .map((m) => Text('- ${m.name}: ${m.qariahCode}'))
                  .take(5),
            ],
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
  
  Future<void> _showDriveSettings() async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Google Drive Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Configure Google Drive integration for cloud storage',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            const Text(
              'This feature enables:\n'
              '• Real-time data sync between devices\n'
              '• Automatic backup of all data\n'
              '• Faster approval process\n'
              '• Centralized data management',
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () async {
                final connected = await _driveService.signIn();
                if (connected) {
                  _showSnackBar('Google Drive connected successfully', isSuccess: true);
                  Navigator.pop(context);
                } else {
                  _showSnackBar('Failed to connect Google Drive', isError: true);
                }
              },
              icon: const Icon(Icons.cloud_sync),
              label: const Text('Connect Google Drive'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
  
  Future<void> _handleMenuAction(String action) async {
    switch (action) {
      case 'refresh':
        await _initializeData();
        break;
        
      case 'debug':
        _showDebugInfo();
        break;
        
      case 'clear_data':
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Padam Semua Data?'),
            content: const Text(
              'Tindakan ini akan memadam semua data aplikasi. '
              'Adakah anda pasti?'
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
          await _masjidService.clearAllData();
          await _initializeData();
          _showSnackBar('Semua data telah dipadam', isSuccess: true);
        }
        break;
        
      case 'drive_settings':
        await _showDriveSettings();
        break;
    }
  }
  
  void _showSnackBar(String message, {bool isError = false, bool isSuccess = false}) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline
                  : isSuccess
                      ? Icons.check_circle_outline
                      : Icons.info_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: isError
            ? Colors.red
            : isSuccess
                ? Colors.green
                : null,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        margin: const EdgeInsets.all(8),
      ),
    );
  }
  
  void _showErrorSnackBar(String message) {
    _showSnackBar(message, isError: true);
  }
  
  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _codeController.dispose();
    _codeFocusNode.dispose();
    _nameController.dispose();
    _addressController.dispose();
    _postcodeController.dispose();
    _adminPasswordController.dispose();
    _qariahCodeController.dispose();
    _driveUrlController.dispose();
    _emailController.dispose();
    _userNameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _scrollController.dispose();
    _positionStream?.cancel();
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }
}