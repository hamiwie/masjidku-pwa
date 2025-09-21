import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

// Service imports with hierarchical organization
import 'services/storage_service.dart';
import 'services/google_drive_service.dart';
import 'services/qariah_service.dart';
import 'services/masjid_service.dart';
import 'services/kuliah_service.dart';
import 'services/pengumuman_service.dart';
import 'services/admin_service.dart';
import 'services/khairat_service.dart';
import 'services/media_service.dart';
import 'services/location_service.dart';

// Screen imports
import 'screens/home_screen.dart';
import 'screens/masjid_selection_screen.dart';

/// Meta-analytical application entry point implementing sophisticated
/// initialization paradigms with comprehensive error resilience
void main() async {
  // Run entire app within guarded zone to prevent zone mismatch
  runZonedGuarded(() async {
    // Ensure Flutter binding initialization WITHIN the zone
    WidgetsFlutterBinding.ensureInitialized();
    
    // Configure error handling architecture
    _configureErrorHandling();
    
    // Initialize services with temporal constraints
    await _initializeServices();
    
    // Configure platform-specific settings
    await _configurePlatform();
    
    // Launch application
    runApp(const MasjidKuApp());
  }, (error, stack) {
    _handleUncaughtError(error, stack);
  });
}

/// Configure comprehensive error handling
void _configureErrorHandling() {
  // Flutter framework errors
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    
    // Log to crash reporting service
    _logError(
      'Flutter Error',
      details.exception,
      details.stack,
      details.context?.toDescription(),
    );
  };
  
  // Platform dispatcher errors (Flutter 3.3+)
  PlatformDispatcher.instance.onError = (error, stack) {
    _logError('Platform Error', error, stack);
    return true; // Prevent app crash
  };
}

/// Handle uncaught errors in async code
void _handleUncaughtError(Object error, StackTrace stack) {
  _logError('Uncaught Error', error, stack);
}

/// Centralized error logging
void _logError(String type, Object error, StackTrace? stack, [String? context]) {
  final timestamp = DateTime.now().toIso8601String();
  
  debugPrint('''
================================================================================
[$timestamp] $type
Error: $error
${context != null ? 'Context: $context' : ''}
Stack trace:
$stack
================================================================================
  ''');
  
  // TODO: Send to crash reporting service (Firebase Crashlytics, Sentry, etc.)
}

/// Initialize all services with dependency injection
Future<void> _initializeServices() async {
  final stopwatch = Stopwatch()..start();
  
  try {
    debugPrint('🚀 Initializing MasjidKu services...');
    
    // Phase 1: Core infrastructure - Sequential initialization to prevent circular deps
    debugPrint('📦 Phase 1: Core infrastructure');
    
    // Initialize Google Drive service first (no dependencies)
    await _initializeWithTimeout(
      'Google Drive Service',
      () => GoogleDriveService.instance.initialize(),
      const Duration(seconds: 3),
    );
    
    // Then Storage service (depends on Google Drive)
    await _initializeWithTimeout(
      'Storage Service',
      () => StorageService.instance.initialize(),
      const Duration(seconds: 5),
    );
    
    // Phase 2: Data services (depend on Storage) - can be parallel
    debugPrint('📊 Phase 2: Data services');
    
    final dataServices = <String, Future<void> Function()>{
      'Masjid Service': () => MasjidService.instance.initialize(),
      'Qariah Service': () => QariahService.instance.initialize(),
      'Kuliah Service': () => KuliahService.instance.initialize(),
      'Pengumuman Service': () => PengumumanService.instance.initialize(),
      'Admin Service': () => AdminService.instance.initialize(),
      'Khairat Service': () => KhairatService.instance.initialize(),
    };
    
    // Initialize in parallel with individual timeout handling
    await Future.wait(
      dataServices.entries.map((entry) => 
        _initializeWithTimeout(entry.key, entry.value, const Duration(seconds: 3))
      ),
    );
    
    // Phase 3: Optional services (non-critical)
    debugPrint('🔧 Phase 3: Optional services');

     // Media service initialization
    await _initializeWithTimeout(
      'Media Service',
      () => MediaService.instance.initialize(),
      const Duration(seconds: 2),
    );
    
    // Location service (may fail on web or without permissions)
    await _initializeWithTimeout(
      'Location Service',
      () async {
        if (!kIsWeb) {
          await LocationService.instance.initialize();
        }
      },
      const Duration(seconds: 2),
    );
    
    stopwatch.stop();
    debugPrint('✅ All services initialized in ${stopwatch.elapsedMilliseconds}ms');
    
    // Post-initialization tasks
    _performPostInitializationTasks();
    
  } catch (e) {
    debugPrint('❌ Service initialization failed: $e');
    // App will continue with degraded functionality
  }
}

/// Initialize service with timeout and error handling
Future<void> _initializeWithTimeout(
  String serviceName,
  Future<void> Function() initializer,
  Duration timeout,
) async {
  try {
    await initializer().timeout(
      timeout,
      onTimeout: () {
        debugPrint('⚠️  $serviceName initialization timeout');
        // Return normally to continue initialization
      },
    );
    debugPrint('✓  $serviceName initialized');
  } catch (e) {
    debugPrint('✗  $serviceName initialization error: $e');
    // Continue with other services
  }
}

/// Perform post-initialization tasks
void _performPostInitializationTasks() {
  // Check for app updates
  _checkForUpdates();
  
  // Preload critical assets
  _preloadAssets();
  
  // Start background sync if enabled
  _startBackgroundSync();
}

/// Check for application updates
void _checkForUpdates() {
  // TODO: Implement update check logic
  debugPrint('📱 Checking for updates...');
}

/// Preload critical assets
void _preloadAssets() {
  // TODO: Preload images, fonts, etc.
  debugPrint('🎨 Preloading assets...');
}

/// Start background synchronization
void _startBackgroundSync() {
  try {
    final storage = StorageService.instance;
    if (storage.isGoogleDriveEnabled) {
      debugPrint('☁️  Background sync enabled');
      // Sync is handled internally by GoogleDriveService
    }
  } catch (e) {
    debugPrint('Background sync check error: $e');
  }
}

/// Configure platform-specific settings
Future<void> _configurePlatform() async {
  // Set preferred orientations
  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }
  
  // Configure system UI
  _configureSystemUI();
}

/// Configure system UI overlay
void _configureSystemUI() {
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.grey[300],
    ),
  );
  
  // Enable edge-to-edge on Android
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.top],
    );
  }
}

/// Root application widget implementing Material Design 3
class MasjidKuApp extends StatefulWidget {
  const MasjidKuApp({Key? key}) : super(key: key);

  @override
  State<MasjidKuApp> createState() => _MasjidKuAppState();
}

class _MasjidKuAppState extends State<MasjidKuApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        debugPrint('📱 App resumed');
        _onAppResumed();
        break;
      case AppLifecycleState.paused:
        debugPrint('📱 App paused');
        _onAppPaused();
        break;
      case AppLifecycleState.detached:
        debugPrint('📱 App detached');
        _onAppDetached();
        break;
      default:
        break;
    }
  }

  void _onAppResumed() {
    // Refresh data if needed
    try {
      if (StorageService.instance.isGoogleDriveEnabled) {
        StorageService.instance.syncWithGoogleDrive();
      }
    } catch (e) {
      debugPrint('App resume error: $e');
    }
  }

  void _onAppPaused() {
    // Save any pending changes
  }

  void _onAppDetached() {
    // Cleanup resources
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MasjidKu Malaysia',
      debugShowCheckedModeBanner: false,
      
      // Theme configuration
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: ThemeMode.system,
      
      // Localization configuration
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      
      supportedLocales: const [
        Locale('ms', 'MY'), // Malay - Malaysia
        Locale('en', 'US'), // English - US
        Locale('ar', 'SA'), // Arabic - Saudi Arabia
      ],
      
      localeResolutionCallback: (locale, supportedLocales) {
        // Intelligent locale resolution
        if (locale == null) return supportedLocales.first;
        
        // Exact match
        for (final supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale.languageCode &&
              supportedLocale.countryCode == locale.countryCode) {
            return supportedLocale;
          }
        }
        
        // Language match
        for (final supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale.languageCode) {
            return supportedLocale;
          }
        }
        
        // Fallback
        return supportedLocales.first;
      },
      
      // Initial locale
      locale: const Locale('ms', 'MY'),
      
      // Routing
      home: const AppInitializer(),
      onGenerateRoute: _onGenerateRoute,
      
      // Navigation observers
      navigatorObservers: [
        _AppNavigatorObserver(),
      ],
      
      // Builder for global configurations
      builder: (context, child) {
        // Ensure child is not null
        if (child == null) return const SizedBox.shrink();
        
        return GestureDetector(
          onTap: () {
            // Dismiss keyboard on tap outside
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: ScrollConfiguration(
            behavior: _CustomScrollBehavior(),
            child: child,
          ),
        );
      },
    );
  }
  
  /// Build light theme with Material Design 3
  ThemeData _buildLightTheme() {
    const primaryColor = Color(0xFF1976D2);
    const secondaryColor = Color(0xFF42A5F5);
    const errorColor = Color(0xFFD32F2F);
    const successColor = Color(0xFF388E3C);
    
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      
      // Color scheme
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.light,
        error: errorColor,
      ).copyWith(
        secondary: secondaryColor,
      ),
      
      // Typography
      fontFamily: 'Roboto',
      textTheme: _buildTextTheme(Brightness.light),
      
      // Component themes
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 3,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          side: BorderSide(color: primaryColor.withOpacity(0.5)),
        ),
      ),
      
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: errorColor),
        ),
        filled: true,
        fillColor: Colors.grey.shade50,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        backgroundColor: Colors.grey.shade200,
        selectedColor: primaryColor.withOpacity(0.2),
      ),
      
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        type: BottomNavigationBarType.fixed,
        selectedItemColor: primaryColor,
        unselectedItemColor: Colors.grey.shade600,
        showSelectedLabels: true,
        showUnselectedLabels: true,
      ),
      
      dividerTheme: const DividerThemeData(
        space: 1,
        thickness: 1,
      ),
      
      // Extensions
      extensions: <ThemeExtension<dynamic>>[
        _CustomColors(
          success: successColor,
          warning: Colors.orange.shade700,
          info: Colors.blue.shade700,
        ),
      ],
      
      // Platform adaptations
      platform: defaultTargetPlatform,
      
      // Page transitions
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
  
  /// Build dark theme
  ThemeData _buildDarkTheme() {
    const primaryColor = Color(0xFF1976D2);
    const secondaryColor = Color(0xFF42A5F5);
    const errorColor = Color(0xFFEF5350);
    const successColor = Color(0xFF66BB6A);
    
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        brightness: Brightness.dark,
        error: errorColor,
      ).copyWith(
        secondary: secondaryColor,
      ),
      
      fontFamily: 'Roboto',
      textTheme: _buildTextTheme(Brightness.dark),
      
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 3,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        filled: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      
      extensions: <ThemeExtension<dynamic>>[
        _CustomColors(
          success: successColor,
          warning: Colors.orange.shade400,
          info: Colors.blue.shade400,
        ),
      ],
    );
  }
  
  /// Build text theme
  TextTheme _buildTextTheme(Brightness brightness) {
    return const TextTheme(
      // Display styles
      displayLarge: TextStyle(
        fontSize: 57,
        fontWeight: FontWeight.w400,
        letterSpacing: -0.25,
        height: 1.12,
      ),
      displayMedium: TextStyle(
        fontSize: 45,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        height: 1.16,
      ),
      displaySmall: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w400,
        letterSpacing: 0,
        height: 1.22,
      ),
      
      // Headline styles
      headlineLarge: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.25,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.29,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        height: 1.33,
      ),
      
      // Title styles
      titleLarge: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        height: 1.27,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.15,
        height: 1.5,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        height: 1.43,
      ),
      
      // Body styles
      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.5,
        height: 1.5,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.25,
        height: 1.43,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.4,
        height: 1.33,
      ),
      
      // Label styles
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        height: 1.43,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        height: 1.33,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.5,
        height: 1.45,
      ),
    );
  }
  
  /// Route generation
  Route<dynamic>? _onGenerateRoute(RouteSettings settings) {
    debugPrint('🧭 Navigating to: ${settings.name}');
    
    switch (settings.name) {
      case '/':
        return _createRoute(const AppInitializer());
        
      case '/masjid-selection':
        return _createRoute(const MasjidSelectionScreen());
        
      case '/home':
        return _createRoute(const HomeScreen());
        
      default:
        return _createRoute(
          _NotFoundScreen(routeName: settings.name ?? 'Unknown'),
        );
    }
  }
  
  /// Create route with custom transitions
  Route<T> _createRoute<T>(Widget page) {
    return PageRouteBuilder<T>(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const begin = Offset(0.0, 0.02);
        const end = Offset.zero;
        const curve = Curves.easeOutCubic;
        
        final tween = Tween(begin: begin, end: end).chain(
          CurveTween(curve: curve),
        );
        
        final offsetAnimation = animation.drive(tween);
        final fadeAnimation = animation.drive(
          Tween(begin: 0.0, end: 1.0).chain(
            CurveTween(curve: curve),
          ),
        );
        
        return SlideTransition(
          position: offsetAnimation,
          child: FadeTransition(
            opacity: fadeAnimation,
            child: child,
          ),
        );
      },
    );
  }
}

/// Custom theme extensions
class _CustomColors extends ThemeExtension<_CustomColors> {
  final Color? success;
  final Color? warning;
  final Color? info;
  
  const _CustomColors({
    this.success,
    this.warning,
    this.info,
  });
  
  @override
  _CustomColors copyWith({
    Color? success,
    Color? warning,
    Color? info,
  }) {
    return _CustomColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      info: info ?? this.info,
    );
  }
  
  @override
  _CustomColors lerp(ThemeExtension<_CustomColors>? other, double t) {
    if (other is! _CustomColors) return this;
    
    return _CustomColors(
      success: Color.lerp(success, other.success, t),
      warning: Color.lerp(warning, other.warning, t),
      info: Color.lerp(info, other.info, t),
    );
  }
}

/// Custom scroll behavior
class _CustomScrollBehavior extends MaterialScrollBehavior {
  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    switch (defaultTargetPlatform) {
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return Scrollbar(
          controller: details.controller,
          child: child,
        );
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
      case TargetPlatform.iOS:
        return child;
    }
  }
  
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      parent: AlwaysScrollableScrollPhysics(),
    );
  }
}

/// Navigation observer for analytics
class _AppNavigatorObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _logNavigation('push', route, previousRoute);
  }
  
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _logNavigation('pop', route, previousRoute);
  }
  
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _logNavigation('remove', route, previousRoute);
  }
  
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _logNavigation('replace', newRoute, oldRoute);
  }
  
  void _logNavigation(
    String action,
    Route<dynamic>? route,
    Route<dynamic>? previousRoute,
  ) {
    final routeName = route?.settings.name ?? 'Unknown';
    final previousRouteName = previousRoute?.settings.name ?? 'None';
    
    debugPrint('🧭 Navigation: $action $routeName (from: $previousRouteName)');
    
    // TODO: Send to analytics service
  }
}

/// App initializer with sophisticated animation orchestration
class AppInitializer extends StatefulWidget {
  const AppInitializer({Key? key}) : super(key: key);

  @override
  State<AppInitializer> createState() => _AppInitializerState();
}

class _AppInitializerState extends State<AppInitializer> 
    with TickerProviderStateMixin {
  // Animation controllers
  late AnimationController _logoController;
  late AnimationController _textController;
  late AnimationController _progressController;
  
  // Animations
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoRotationAnimation;
  late Animation<double> _textFadeAnimation;
  late Animation<Offset> _textSlideAnimation;
  late Animation<double> _progressAnimation;
  
  // State
  String _statusMessage = 'Memulakan aplikasi...';
  double _progress = 0.0;
  
  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _startInitialization();
  }
  
  void _initializeAnimations() {
    // Logo animation
    _logoController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    
    _logoScaleAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: Curves.elasticOut,
    ));
    
    _logoRotationAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: Curves.easeInOut,
    ));
    
    // Text animation
    _textController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _textFadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.easeIn,
    ));
    
    _textSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.5),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _textController,
      curve: Curves.easeOutCubic,
    ));
    
    // Progress animation
    _progressController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    
    _progressAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _progressController,
      curve: Curves.easeInOut,
    ));
    
    // Start animations
    _logoController.forward();
    Future.delayed(const Duration(milliseconds: 600), () {
      _textController.forward();
    });
    Future.delayed(const Duration(milliseconds: 1000), () {
      _progressController.forward();
    });
  }
  
  Future<void> _startInitialization() async {
    // Simulate initialization steps
    final steps = [
      ('Memeriksa konfigurasi...', 0.2),
      ('Menyediakan pangkalan data...', 0.4),
      ('Memuat data masjid...', 0.6),
      ('Menyegerakkan data...', 0.8),
      ('Sedia!', 1.0),
    ];
    
    for (final step in steps) {
      await Future.delayed(const Duration(milliseconds: 400));
      if (mounted) {
        setState(() {
          _statusMessage = step.$1;
          _progress = step.$2;
        });
      }
    }
    
    // Navigate after initialization
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      _navigateToNextScreen();
    }
  }
  
  Future<void> _navigateToNextScreen() async {
    try {
      // Check if masjid is selected
      final masjidService = MasjidService.instance;
      final currentMasjid = await masjidService.getCurrentMasjid();
      
      if (!mounted) return;
      
      if (currentMasjid != null) {
        Navigator.of(context).pushReplacement(
          _createRoute(const HomeScreen()),
        );
      } else {
        Navigator.of(context).pushReplacement(
          _createRoute(const MasjidSelectionScreen()),
        );
      }
    } catch (e) {
      debugPrint('Navigation error: $e');
      // Navigate to selection screen as fallback
      if (mounted) {
        Navigator.of(context).pushReplacement(
          _createRoute(const MasjidSelectionScreen()),
        );
      }
    }
  }
  
  Route _createRoute(Widget page) {
    return PageRouteBuilder(
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionDuration: const Duration(milliseconds: 800),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(
          opacity: animation,
          child: child,
        );
      },
    );
  }
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    
    return Scaffold(
      backgroundColor: theme.colorScheme.primary,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              theme.colorScheme.primary,
              theme.colorScheme.primary.withOpacity(0.8),
              theme.colorScheme.secondary.withOpacity(0.6),
            ],
            stops: const [0.0, 0.6, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Logo
                AnimatedBuilder(
                  animation: _logoController,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _logoScaleAnimation.value,
                      child: Transform.rotate(
                        angle: _logoRotationAnimation.value * 0.5,
                        child: Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 30,
                                offset: const Offset(0, 15),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.mosque_rounded,
                            size: 80,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                
                const SizedBox(height: 48),
                
                // Title and subtitle
                FadeTransition(
                  opacity: _textFadeAnimation,
                  child: SlideTransition(
                    position: _textSlideAnimation,
                    child: Column(
                      children: [
                        Text(
                          'MasjidKu',
                          style: theme.textTheme.displaySmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            shadows: [
                              Shadow(
                                color: Colors.black.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sistem Pengurusan Masjid Digital',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white.withOpacity(0.9),
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                const SizedBox(height: 80),
                
                // Progress indicator
                AnimatedBuilder(
                  animation: _progressAnimation,
                  builder: (context, child) {
                    return Opacity(
                      opacity: _progressAnimation.value,
                      child: Column(
                        children: [
                          SizedBox(
                            width: 200,
                            child: LinearProgressIndicator(
                              value: _progress,
                              backgroundColor: Colors.white.withOpacity(0.3),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                              minHeight: 3,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _statusMessage,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  @override
  void dispose() {
    _logoController.dispose();
    _textController.dispose();
    _progressController.dispose();
    super.dispose();
  }
}

/// Not found screen
class _NotFoundScreen extends StatelessWidget {
  final String routeName;
  
  const _NotFoundScreen({
    Key? key,
    required this.routeName,
  }) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Halaman Tidak Dijumpai',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Route: $routeName',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 32),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pushReplacementNamed('/'),
              icon: const Icon(Icons.home),
              label: const Text('Kembali ke Utama'),
            ),
          ],
        ),
      ),
    );
  }
}