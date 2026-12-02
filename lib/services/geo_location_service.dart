import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/missing_person.dart';

class GeoLocationService {
  static final GeoLocationService _instance = GeoLocationService._internal();
  factory GeoLocationService() => _instance;
  GeoLocationService._internal();

  /// Default center of India (New Delhi / Central Hub)
  static const LatLng defaultCenter = LatLng(28.6139, 77.2090);

  /// Cache of resolved location queries to LatLng
  final Map<String, LatLng> _coordCache = {};

  /// Comprehensive city coordinates database for zero-latency, offline-capable mapping
  static const Map<String, LatLng> knownCities = {
    'delhi': LatLng(28.6139, 77.2090),
    'new delhi': LatLng(28.6139, 77.2090),
    'noida': LatLng(28.5355, 77.3910),
    'greater noida': LatLng(28.4744, 77.5040),
    'gurgaon': LatLng(28.4595, 77.0266),
    'gurugram': LatLng(28.4595, 77.0266),
    'ghaziabad': LatLng(28.6692, 77.4538),
    'faridabad': LatLng(28.4089, 77.3178),
    'mumbai': LatLng(19.0760, 72.8777),
    'thane': LatLng(19.2183, 72.9781),
    'navi mumbai': LatLng(19.0330, 73.0297),
    'pune': LatLng(18.5204, 73.8567),
    'nagpur': LatLng(21.1458, 79.0882),
    'nashik': LatLng(19.9975, 73.7898),
    'aurangabad': LatLng(19.8762, 75.3433),
    'bengaluru': LatLng(12.9716, 77.5946),
    'bangalore': LatLng(12.9716, 77.5946),
    'mysuru': LatLng(12.2958, 76.6394),
    'mysore': LatLng(12.2958, 76.6394),
    'kolkata': LatLng(22.5726, 88.3639),
    'howrah': LatLng(22.5958, 88.2636),
    'chennai': LatLng(13.0827, 80.2707),
    'coimbatore': LatLng(11.0168, 76.9558),
    'madurai': LatLng(9.9252, 78.1198),
    'hyderabad': LatLng(17.3850, 78.4867),
    'secunderabad': LatLng(17.4399, 78.4983),
    'warangal': LatLng(17.9689, 79.5941),
    'ahmedabad': LatLng(23.0225, 72.5714),
    'surat': LatLng(21.1702, 72.8311),
    'vadodara': LatLng(22.3072, 73.1812),
    'rajkot': LatLng(22.3039, 70.8022),
    'jaipur': LatLng(26.9124, 75.7873),
    'jodhpur': LatLng(26.2389, 73.0243),
    'udaipur': LatLng(24.5854, 73.7125),
    'kota': LatLng(25.2138, 75.8648),
    'lucknow': LatLng(26.8467, 80.9462),
    'kanpur': LatLng(26.4499, 80.3319),
    'varanasi': LatLng(25.3176, 82.9739),
    'agra': LatLng(27.1767, 78.0081),
    'prayagraj': LatLng(25.4358, 81.8463),
    'allahabad': LatLng(25.4358, 81.8463),
    'meerut': LatLng(28.9845, 77.7064),
    'bareilly': LatLng(28.3670, 79.4304),
    'aligarh': LatLng(27.8974, 78.0880),
    'moradabad': LatLng(28.8353, 78.7747),
    'patna': LatLng(25.5941, 85.1376),
    'gaya': LatLng(24.7955, 85.0002),
    'muzaffarpur': LatLng(26.1209, 85.3647),
    'bhagalpur': LatLng(25.2425, 86.9842),
    'bhopal': LatLng(23.2599, 77.4126),
    'indore': LatLng(22.7196, 75.8577),
    'gwalior': LatLng(26.2183, 78.1828),
    'jabalpur': LatLng(23.1815, 79.9864),
    'chandigarh': LatLng(30.7333, 76.7794),
    'ludhiana': LatLng(30.9010, 75.8573),
    'amritsar': LatLng(31.6340, 74.8723),
    'jalandhar': LatLng(31.3260, 75.5762),
    'dehradun': LatLng(30.3165, 78.0322),
    'haridwar': LatLng(29.9457, 78.1642),
    'ranchi': LatLng(23.3441, 85.3096),
    'jamshedpur': LatLng(22.8046, 86.2029),
    'raipur': LatLng(21.2514, 81.6296),
    'bhubaneswar': LatLng(20.2961, 85.8245),
    'cuttack': LatLng(20.4625, 85.8828),
    'guwahati': LatLng(26.1445, 91.7362),
    'shillong': LatLng(25.5788, 91.8933),
    'shimla': LatLng(31.1048, 77.1734),
    'srinagar': LatLng(34.0837, 74.7973),
    'jammu': LatLng(32.7266, 74.8570),
    'goa': LatLng(15.2993, 74.1240),
    'panaji': LatLng(15.4909, 73.8278),
    'kochi': LatLng(9.9312, 76.2673),
    'thiruvananthapuram': LatLng(8.5241, 76.9366),
    'visakhapatnam': LatLng(17.6868, 83.2185),
    'vijayawada': LatLng(16.5062, 80.6480),
  };

  /// Resolve coordinates for any location string.
  /// 1. Checks memory cache
  /// 2. Matches with known Indian cities
  /// 3. Falls back to OpenStreetMap Nominatim for free live geocoding
  Future<LatLng> resolveLocation(String locationString, {String? saltSeed}) async {
    final clean = locationString.trim().toLowerCase();
    if (clean.isEmpty) return defaultCenter;

    if (_coordCache.containsKey(clean)) {
      return _coordCache[clean]!;
    }

    // Check direct or substring match with known cities
    for (final entry in knownCities.entries) {
      if (clean == entry.key ||
          clean.contains(entry.key) ||
          entry.key.contains(clean)) {
        // Apply slight deterministically pseudo-random jitter if saltSeed is provided
        // so multiple cases in Delhi do not overlap on the exact same pixel!
        final latLng = _applyMicroJitter(entry.value, saltSeed ?? clean);
        _coordCache[clean] = latLng;
        return latLng;
      }
    }

    // Fallback: Free OpenStreetMap Nominatim Geocoding API
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?q=${Uri.encodeComponent(locationString)}&format=json&limit=1',
      );
      final response = await http
          .get(uri, headers: {'User-Agent': 'FindMissingPersonApp/1.0'})
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);
        if (data.isNotEmpty) {
          final lat = double.tryParse(data[0]['lat'].toString());
          final lon = double.tryParse(data[0]['lon'].toString());
          if (lat != null && lon != null) {
            final latLng = _applyMicroJitter(LatLng(lat, lon), saltSeed ?? clean);
            _coordCache[clean] = latLng;
            return latLng;
          }
        }
      }
    } catch (_) {}

    // Fallback to default center with deterministic dispersion
    final fallback = _applyMicroJitter(defaultCenter, saltSeed ?? clean);
    _coordCache[clean] = fallback;
    return fallback;
  }

  /// Adds a 0-2 km deterministic dispersion so markers in the same city cluster naturally
  LatLng _applyMicroJitter(LatLng base, String seed) {
    int hash = 0;
    for (int i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.codeUnitAt(i)) & 0xFFFFFFF;
    }
    final r1 = ((hash % 1000) / 1000.0) - 0.5; // -0.5 to 0.5
    final r2 = (((hash ~/ 1000) % 1000) / 1000.0) - 0.5;

    // ~0.015 degrees ~= 1.5 km spread
    return LatLng(
      base.latitude + (r1 * 0.035),
      base.longitude + (r2 * 0.035),
    );
  }

  /// Calculates Haversine distance between two coordinates in kilometers
  double calculateDistanceKm(LatLng pos1, LatLng pos2) {
    const double earthRadiusKm = 6371.0;
    final dLat = _degToRad(pos2.latitude - pos1.latitude);
    final dLon = _degToRad(pos2.longitude - pos1.longitude);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(pos1.latitude)) *
            math.cos(_degToRad(pos2.latitude)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degToRad(double deg) => deg * (math.pi / 180.0);
}

class CaseMapPin {
  final MissingPerson person;
  final LatLng position;
  final double? distanceKm;

  CaseMapPin({
    required this.person,
    required this.position,
    this.distanceKm,
  });
}
