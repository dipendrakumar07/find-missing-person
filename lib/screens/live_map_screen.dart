import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/missing_person.dart';
import '../services/auth_service.dart';
import '../services/geo_location_service.dart';
import '../services/missing_person_repository.dart';
import '../widgets/app_photo_view.dart';
import 'person_detail_screen.dart';
import 'report_sighting_dialog.dart';
import 'chat_inbox_screen.dart';
import 'chat_screen.dart';

class LiveMapScreen extends StatefulWidget {
  final String? initialCity;
  final MissingPerson? focusPerson;

  const LiveMapScreen({
    super.key,
    this.initialCity,
    this.focusPerson,
  });

  @override
  State<LiveMapScreen> createState() => _LiveMapScreenState();
}

class _LiveMapScreenState extends State<LiveMapScreen> {
  final MapController _mapController = MapController();
  final GeoLocationService _geoService = GeoLocationService();

  LatLng _currentCenter = GeoLocationService.defaultCenter;
  double _currentZoom = 5.5;
  List<CaseMapPin> _pins = [];
  bool _isLoading = true;

  String _selectedFilter = 'All'; // 'All', '10 km', '25 km', '50 km', '100 km'
  CaseMapPin? _selectedPin;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final List<String> _quickCities = [
    'Delhi',
    'Mumbai',
    'Bengaluru',
    'Kolkata',
    'Patna',
    'Lucknow',
    'Jaipur',
    'Ahmedabad',
    'Hyderabad',
    'Chandigarh',
  ];

  @override
  void initState() {
    super.initState();
    _initMapLocations();
  }

  Future<void> _initMapLocations() async {
    setState(() => _isLoading = true);

    final repoReports = MissingPersonRepository().reports;
    final List<CaseMapPin> resolvedPins = [];

    for (final person in repoReports) {
      final loc = person.lastSeenLocation.trim().isNotEmpty
          ? person.lastSeenLocation
          : 'Delhi';

      final pos = await _geoService.resolveLocation(
        loc,
        saltSeed: person.id + person.fullName,
      );

      resolvedPins.add(CaseMapPin(
        person: person,
        position: pos,
      ));
    }

    if (!mounted) return;

    setState(() {
      _pins = resolvedPins;
      _isLoading = false;
    });

    // If focus person is provided, jump to their pin
    if (widget.focusPerson != null) {
      final match = _pins.where((p) => p.person.id == widget.focusPerson!.id).firstOrNull;
      if (match != null) {
        _animateTo(match.position, 13.0);
        setState(() => _selectedPin = match);
      }
    } else if (widget.initialCity != null && widget.initialCity!.isNotEmpty) {
      _jumpToCity(widget.initialCity!);
    }
  }

  void _animateTo(LatLng target, double zoom) {
    _mapController.move(target, zoom);
    setState(() {
      _currentCenter = target;
      _currentZoom = zoom;
    });
  }

  void _jumpToCity(String city) async {
    final pos = await _geoService.resolveLocation(city);
    if (!mounted) return;
    _animateTo(pos, 11.5);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Viewing cases around $city'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<CaseMapPin> get _filteredPins {
    var list = _pins;

    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((p) =>
          p.person.fullName.toLowerCase().contains(q) ||
          p.person.lastSeenLocation.toLowerCase().contains(q)).toList();
    }

    if (_selectedFilter != 'All') {
      final radiusKm = double.tryParse(_selectedFilter.split(' ').first) ?? 50.0;
      list = list.where((p) {
        final dist = _geoService.calculateDistanceKm(_currentCenter, p.position);
        return dist <= radiusKm;
      }).toList();
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final filteredPins = _filteredPins;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: Stack(
        children: [
          // 1. Live Flutter Map with OpenStreetMap Base Layer
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentCenter,
              initialZoom: _currentZoom,
              minZoom: 3.0,
              maxZoom: 18.0,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) {
                  _currentCenter = camera.center;
                  _currentZoom = camera.zoom;
                }
              },
              onTap: (_, __) {
                if (_selectedPin != null) {
                  setState(() => _selectedPin = null);
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.findmissingperson.app',
              ),
              // Radius Circle overlay if radius filter is active
              if (_selectedFilter != 'All')
                CircleLayer(
                  circles: [
                    CircleMarker(
                      point: _currentCenter,
                      color: const Color(0xFF2563EB).withOpacity(0.12),
                      borderColor: const Color(0xFF2563EB),
                      borderStrokeWidth: 2,
                      useRadiusInMeter: true,
                      radius: (double.tryParse(_selectedFilter.split(' ').first) ?? 50.0) * 1000,
                    ),
                  ],
                ),
              // Markers Layer
              MarkerLayer(
                markers: filteredPins.map((pin) {
                  final isSel = _selectedPin?.person.id == pin.person.id;
                  final isFound = pin.person.reportStatus.toLowerCase() == 'found';
                  final isUrgent = pin.person.isUrgent;

                  return Marker(
                    point: pin.position,
                    width: isSel ? 62 : 48,
                    height: isSel ? 62 : 48,
                    child: GestureDetector(
                      onTap: () {
                        setState(() => _selectedPin = pin);
                        _animateTo(pin.position, 13.0);
                      },
                      child: _buildMapPinIcon(pin.person, isSelected: isSel, isFound: isFound, isUrgent: isUrgent),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),

          // 2. Top Header Overlay (Back Button, City Search & Live Case Count Badge)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.12),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF0F172A)),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) => setState(() => _searchQuery = val),
                            decoration: const InputDecoration(
                              hintText: 'Search map by name or city...',
                              hintStyle: TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18, color: Color(0xFF64748B)),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.pin_drop_rounded, size: 14, color: Color(0xFF1D4ED8)),
                              const SizedBox(width: 4),
                              Text(
                                '${filteredPins.length} Active',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Radius Filter Pills Bar
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _buildFilterChip('All'),
                        _buildFilterChip('10 km'),
                        _buildFilterChip('25 km'),
                        _buildFilterChip('50 km'),
                        _buildFilterChip('100 km'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // City Quick Jump Bar
                  SizedBox(
                    height: 28,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickCities.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final city = _quickCities[i];
                        return ActionChip(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                          backgroundColor: Colors.white.withOpacity(0.9),
                          label: Text(
                            city,
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF1E293B)),
                          ),
                          onPressed: () => _jumpToCity(city),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Floating Action: Recenter Button
          Positioned(
            right: 16,
            bottom: _selectedPin != null ? 220 : 24,
            child: FloatingActionButton.small(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF1D4ED8),
              elevation: 4,
              onPressed: () => _animateTo(GeoLocationService.defaultCenter, 5.5),
              tooltip: 'Reset Map View',
              child: const Icon(Icons.my_location_rounded),
            ),
          ),

          // 4. Selected Pin Bottom Card
          if (_selectedPin != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 18,
              child: _buildPinDetailCard(_selectedPin!),
            ),

          // 5. Loading Indicator
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.3),
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSel = _selectedFilter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        label: Text(label),
        selected: isSel,
        selectedColor: const Color(0xFF2563EB),
        labelStyle: TextStyle(
          color: isSel ? Colors.white : const Color(0xFF0F172A),
          fontWeight: isSel ? FontWeight.bold : FontWeight.w600,
          fontSize: 11.5,
        ),
        backgroundColor: Colors.white.withOpacity(0.92),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: isSel ? const Color(0xFF2563EB) : const Color(0xFFCBD5E1)),
        ),
        onSelected: (val) {
          if (val) setState(() => _selectedFilter = label);
        },
      ),
    );
  }

  Widget _buildMapPinIcon(MissingPerson person, {required bool isSelected, required bool isFound, required bool isUrgent}) {
    final pinColor = isFound
        ? const Color(0xFF10B981)
        : isUrgent
            ? const Color(0xFFDC2626)
            : const Color(0xFF2563EB);

    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: isSelected ? 56 : 42,
          height: isSelected ? 56 : 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: pinColor, width: isSelected ? 3.5 : 2.5),
            boxShadow: [
              BoxShadow(
                color: pinColor.withOpacity(0.4),
                blurRadius: isSelected ? 12 : 6,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: person.photoUrl != null && person.photoUrl!.isNotEmpty
                ? AppPhotoView(
                    photoUrl: person.photoUrl,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                  )
                : Center(
                    child: Text(
                      person.fullName.isNotEmpty ? person.fullName[0].toUpperCase() : '?',
                      style: TextStyle(
                        fontSize: isSelected ? 18 : 14,
                        fontWeight: FontWeight.bold,
                        color: pinColor,
                      ),
                    ),
                  ),
          ),
        ),
        if (isUrgent)
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Color(0xFFDC2626),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.priority_high_rounded, size: 10, color: Colors.white),
            ),
          ),
      ],
    );
  }

  Widget _buildPinDetailCard(CaseMapPin pin) {
    final person = pin.person;
    final isFound = person.reportStatus.toLowerCase() == 'found';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: AppPhotoView(
                    photoUrl: person.photoUrl,
                    width: 52,
                    height: 52,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            person.fullName,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isFound ? const Color(0xFFDCFCE7) : const Color(0xFFFEE2E2),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isFound ? 'Safe' : 'Missing',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isFound ? const Color(0xFF166534) : const Color(0xFF991B1B),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(Icons.location_on_rounded, size: 13, color: Color(0xFFEF4444)),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            person.lastSeenLocation,
                            style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          'Age ${person.age}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF2563EB)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 20, color: Color(0xFF94A3B8)),
                onPressed: () => setState(() => _selectedPin = null),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PersonDetailScreen(personId: person.id)),
                    );
                  },
                  icon: const Icon(Icons.description_rounded, size: 15),
                  label: const Text('Full Profile'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0F172A),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () {
                    final currentUid = AuthService().userId;
                    final isOwnReport = person.reportedBy != null &&
                        person.reportedBy!.isNotEmpty &&
                        person.reportedBy == currentUid;
                    if (isOwnReport) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ChatInboxScreen(),
                        ),
                      );
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            person: person,
                            peerUserId: person.reportedBy,
                            peerUserName: person.reporterName,
                            peerUserPhoto: person.reporterPhoto,
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.chat_bubble_rounded, size: 15),
                  label: const Text('Private Chat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Report Sighting at this location',
                icon: const Icon(Icons.visibility_rounded, color: Color(0xFF059669)),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFFECFDF5),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => ReportSightingDialog.show(context, person),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
