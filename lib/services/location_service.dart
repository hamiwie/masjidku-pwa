import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

/// Service to handle location operations
class LocationService {
  static final LocationService _instance = LocationService._internal();
  static LocationService get instance => _instance;

  LocationService._internal();

  // Cache keys
  static const String _cacheKeyPosition = 'cached_position';
  static const String _cacheKeyAddress = 'cached_address';
  static const String _cacheKeyTimestamp = 'cached_timestamp';
  static const String _cacheKeyPermission = 'cached_permission';

  // Cache duration (24 hours)
  static const Duration _cacheDuration = Duration(hours: 24);

  // Current location data
  Position? _currentPosition;
  String? _currentAddress;
  LocationPermission? _lastPermission;

  /// Initialize location service with comprehensive setup
  Future<void> initialize() async {
    try {
      debugPrint('LocationService: Starting initialization...');
      
      // Clear any existing cache on initialization
      clearCache();
      
      // Check platform capabilities
      if (kIsWeb) {
        debugPrint('LocationService: Web platform detected - limited functionality');
        return;
      }
      
      // Verify location services status
      final serviceEnabled = await isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('LocationService: Location services disabled - will use cached data when available');
      }
      
      // Check and cache permission status
      final permission = await getPermissionStatus();
      debugPrint('LocationService: Current permission status: $permission');
      
      if (permission == LocationPermission.always || 
          permission == LocationPermission.whileInUse) {
        // Pre-load location for better UX
        await getCurrentLocation();
        debugPrint('LocationService: Initial location loaded');
      }
      
      debugPrint('LocationService: Initialization complete');
    } catch (e) {
      debugPrint('LocationService: Initialization error: $e');
      // Continue without throwing - service should be fault-tolerant
    }
  }

  /// Get current position
  Position? get currentPosition => _currentPosition;

  /// Get current address
  String? get currentAddress => _currentAddress;

  /// Check if location services are enabled
  Future<bool> isLocationServiceEnabled() async {
    try {
      if (kIsWeb) {
        // Web platform has limited location support
        return true;
      }
      return await Geolocator.isLocationServiceEnabled();
    } catch (e) {
      debugPrint('Error checking location service: $e');
      return false;
    }
  }

  /// Get current permission status
  Future<LocationPermission> getPermissionStatus() async {
    try {
      if (kIsWeb) {
        // Web platform handles permissions differently
        return LocationPermission.whileInUse;
      }
      
      final permission = await Geolocator.checkPermission();
      _lastPermission = permission;
      
      // Cache permission status
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKeyPermission, permission.toString());
      
      return permission;
    } catch (e) {
      debugPrint('Error checking permission: $e');
      return LocationPermission.denied;
    }
  }

  /// Request location permission
  Future<LocationPermission> requestPermission() async {
    try {
      if (kIsWeb) {
        // Web will prompt automatically when getting location
        return LocationPermission.whileInUse;
      }
      
      LocationPermission permission = await Geolocator.checkPermission();
      
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        _lastPermission = permission;
        
        // Cache new permission status
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_cacheKeyPermission, permission.toString());
      }
      
      return permission;
    } catch (e) {
      debugPrint('Error requesting permission: $e');
      return LocationPermission.denied;
    }
  }

  /// Get current location
  Future<Position?> getCurrentLocation({bool forceRefresh = false}) async {
    try {
      // Check cache first if not forcing refresh
      if (!forceRefresh) {
        final cachedData = await _loadCachedLocation();
        if (cachedData != null) {
          _currentPosition = cachedData['position'];
          _currentAddress = cachedData['address'];
          debugPrint('Using cached location data');
          return _currentPosition;
        }
      }

      // Check if service is enabled
      final serviceEnabled = await isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled');
        return _currentPosition; // Return cached position if available
      }

      // Check permission
      LocationPermission permission = await getPermissionStatus();
      
      if (permission == LocationPermission.denied) {
        permission = await requestPermission();
      }
      
      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permissions are permanently denied');
        return _currentPosition; // Return cached position if available
      }

      // Get fresh location
      debugPrint('Getting fresh location...');
      _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );

      // Get address for the position
      if (_currentPosition != null) {
        _currentAddress = await _getAddressFromPosition(_currentPosition!);
        
        // Cache the new location data
        await _cacheLocationData();
      }

      return _currentPosition;
    } catch (e) {
      debugPrint('Error getting location: $e');
      
      // Try to return cached position on error
      final cachedData = await _loadCachedLocation();
      if (cachedData != null) {
        _currentPosition = cachedData['position'];
        _currentAddress = cachedData['address'];
        return _currentPosition;
      }
      
      return null;
    }
  }

  /// Get address from coordinates
  Future<String?> getAddressFromCoordinates(double latitude, double longitude) async {
    try {
      if (kIsWeb) {
        // Geocoding may not work on web
        return 'Lat: ${latitude.toStringAsFixed(4)}, Lng: ${longitude.toStringAsFixed(4)}';
      }

      final placemarks = await placemarkFromCoordinates(latitude, longitude);
      
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final addressParts = <String>[];
        
        if (place.street != null && place.street!.isNotEmpty) {
          addressParts.add(place.street!);
        }
        if (place.subLocality != null && place.subLocality!.isNotEmpty) {
          addressParts.add(place.subLocality!);
        }
        if (place.locality != null && place.locality!.isNotEmpty) {
          addressParts.add(place.locality!);
        }
        if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
          addressParts.add(place.administrativeArea!);
        }
        if (place.country != null && place.country!.isNotEmpty) {
          addressParts.add(place.country!);
        }
        
        return addressParts.join(', ');
      }
      
      return 'Lat: ${latitude.toStringAsFixed(4)}, Lng: ${longitude.toStringAsFixed(4)}';
    } catch (e) {
      debugPrint('Error getting address: $e');
      return 'Lat: ${latitude.toStringAsFixed(4)}, Lng: ${longitude.toStringAsFixed(4)}';
    }
  }

  /// Calculate distance between two points (in kilometers)
  double calculateDistance(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) {
    return Geolocator.distanceBetween(
      startLatitude,
      startLongitude,
      endLatitude,
      endLongitude,
    ) / 1000; // Convert to kilometers
  }

  /// Check if a location is within range (in kilometers)
  bool isWithinRange(
    double targetLatitude,
    double targetLongitude,
    double rangeInKm,
  ) {
    if (_currentPosition == null) return false;
    
    final distance = calculateDistance(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      targetLatitude,
      targetLongitude,
    );
    
    return distance <= rangeInKm;
  }

  /// Open location settings
  Future<bool> openLocationSettings() async {
    try {
      if (kIsWeb) {
        debugPrint('Cannot open settings on web platform');
        return false;
      }
      return await Geolocator.openLocationSettings();
    } catch (e) {
      debugPrint('Error opening location settings: $e');
      return false;
    }
  }

  /// Clear location cache
  Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKeyPosition);
      await prefs.remove(_cacheKeyAddress);
      await prefs.remove(_cacheKeyTimestamp);
      await prefs.remove(_cacheKeyPermission);
      
      _currentPosition = null;
      _currentAddress = null;
      _lastPermission = null;
      
      debugPrint('Location cache cleared');
    } catch (e) {
      debugPrint('Error clearing cache: $e');
    }
  }

  /// Get address from position
  Future<String?> _getAddressFromPosition(Position position) async {
    return await getAddressFromCoordinates(
      position.latitude,
      position.longitude,
    );
  }

  /// Cache location data
  Future<void> _cacheLocationData() async {
    try {
      if (_currentPosition == null) return;
      
      final prefs = await SharedPreferences.getInstance();
      
      // Store position
      final positionData = {
        'latitude': _currentPosition!.latitude,
        'longitude': _currentPosition!.longitude,
        'accuracy': _currentPosition!.accuracy,
        'altitude': _currentPosition!.altitude,
        'heading': _currentPosition!.heading,
        'speed': _currentPosition!.speed,
        'speedAccuracy': _currentPosition!.speedAccuracy,
        'timestamp': _currentPosition!.timestamp.toIso8601String(),
      };
      
      await prefs.setString(_cacheKeyPosition, json.encode(positionData));
      
      // Store address
      if (_currentAddress != null) {
        await prefs.setString(_cacheKeyAddress, _currentAddress!);
      }
      
      // Store cache timestamp
      await prefs.setInt(
        _cacheKeyTimestamp,
        DateTime.now().millisecondsSinceEpoch,
      );
      
      debugPrint('Location data cached');
    } catch (e) {
      debugPrint('Error caching location: $e');
    }
  }

  /// Load cached location data
  Future<Map<String, dynamic>?> _loadCachedLocation() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Check cache timestamp
      final cacheTimestamp = prefs.getInt(_cacheKeyTimestamp);
      if (cacheTimestamp == null) return null;
      
      final cacheAge = DateTime.now().millisecondsSinceEpoch - cacheTimestamp;
      if (cacheAge > _cacheDuration.inMilliseconds) {
        debugPrint('Cache expired');
        return null;
      }
      
      // Load position
      final positionJson = prefs.getString(_cacheKeyPosition);
      if (positionJson == null) return null;
      
      final positionData = json.decode(positionJson) as Map<String, dynamic>;
      
      // Reconstruct Position object
      final position = Position(
        latitude: positionData['latitude'],
        longitude: positionData['longitude'],
        timestamp: DateTime.parse(positionData['timestamp']),
        accuracy: positionData['accuracy'],
        altitude: positionData['altitude'],
        heading: positionData['heading'],
        speed: positionData['speed'],
        speedAccuracy: positionData['speedAccuracy'],
        altitudeAccuracy: 0.0,
        headingAccuracy: 0.0,
      );
      
      // Load address
      final address = prefs.getString(_cacheKeyAddress);
      
      return {
        'position': position,
        'address': address,
      };
    } catch (e) {
      debugPrint('Error loading cached location: $e');
      return null;
    }
  }

  /// Stream position updates
  Stream<Position> getPositionStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int distanceFilter = 10,
  }) {
    if (kIsWeb) {
      // Web has limited streaming support
      return Stream.empty();
    }
    
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      ),
    );
  }
}