import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../../services/realtime_location_service.dart';

class LocationPickerResult {
  final String address;
  final double latitude;
  final double longitude;

  const LocationPickerResult({
    required this.address,
    required this.latitude,
    required this.longitude,
  });
}

class LocationPickerMapModal extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialAddress;

  const LocationPickerMapModal({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialAddress,
  });

  static Future<LocationPickerResult?> show(
    BuildContext context, {
    double? initialLat,
    double? initialLng,
    String? initialAddress,
  }) {
    return showModalBottomSheet<LocationPickerResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      enableDrag: false,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.92,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: LocationPickerMapModal(
            initialLat: initialLat,
            initialLng: initialLng,
            initialAddress: initialAddress,
          ),
        ),
      ),
    );
  }

  @override
  State<LocationPickerMapModal> createState() => _LocationPickerMapModalState();
}

class _LocationPickerMapModalState extends State<LocationPickerMapModal> {
  final MapController _mapController = MapController();

  LatLng? _selectedLatLng;
  bool _isInitializing = true;
  bool _gpsDisabled = false;
  String _resolvedAddress = '';
  bool _isResolvingAddress = false;
  bool _isRecentering = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _initCoordinates();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initCoordinates() async {
    // 1. If explicit coordinates were passed
    if (widget.initialLat != null && widget.initialLng != null) {
      final pos = LatLng(widget.initialLat!, widget.initialLng!);
      setState(() {
        _selectedLatLng = pos;
        _isInitializing = false;
        _resolvedAddress = widget.initialAddress?.isNotEmpty == true
            ? widget.initialAddress!
            : 'Locating address...';
      });
      _resolveAddressFor(pos);
      return;
    }

    // 2. Check if device location service is enabled
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _gpsDisabled = true;
      }
    } catch (_) {}

    // 3. Check cached live location
    final cached = RealtimeLocationService.instance.currentLocation;
    if (cached != null) {
      final pos = LatLng(cached.latitude, cached.longitude);
      setState(() {
        _selectedLatLng = pos;
        _resolvedAddress = cached.shortDisplay;
        _isInitializing = !cached.isLiveGps;
      });
      _resolveAddressFor(pos);
      // Only skip live GPS acquisition if cached location is a genuine live GPS lock with high accuracy
      if (cached.isLiveGps && cached.accuracy <= 50) {
        return;
      }
    }

    // 4. Acquire fresh satellite GPS lock
    try {
      final live =
          await RealtimeLocationService.instance.acquireRealtimeLocation(
        forceRefresh: true,
      );
      if (!mounted) return;

      if (live != null) {
        final pos = LatLng(live.latitude, live.longitude);
        setState(() {
          _selectedLatLng = pos;
          _resolvedAddress = live.shortDisplay;
          _isInitializing = false;
          _gpsDisabled = false;
        });
        _mapController.move(pos, 17.5);
        _resolveAddressFor(pos);
        return;
      }
    } catch (_) {}

    if (!mounted) return;

    // Fallback: Default Singapore coordinates if device GPS is completely disabled
    const fallback = LatLng(1.3521, 103.8198);
    setState(() {
      _selectedLatLng = fallback;
      _resolvedAddress = 'Select location on map';
      _isInitializing = false;
    });
    _resolveAddressFor(fallback);
  }

  Future<void> _recenterToGps() async {
    setState(() => _isRecentering = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await Geolocator.openLocationSettings();
        serviceEnabled = await Geolocator.isLocationServiceEnabled();
      }
      if (serviceEnabled) {
        setState(() => _gpsDisabled = false);
      }
      final live =
          await RealtimeLocationService.instance.acquireRealtimeLocation(
        forceRefresh: true,
        openSettingsIfDisabled: true,
      );
      if (live != null && mounted) {
        final newPos = LatLng(live.latitude, live.longitude);
        setState(() {
          _selectedLatLng = newPos;
          _resolvedAddress = live.shortDisplay;
          _gpsDisabled = false;
        });
        _mapController.move(newPos, 17.5);
        _resolveAddressFor(newPos);
      }
    } catch (_) {}
    if (mounted) setState(() => _isRecentering = false);
  }

  void _onPositionChanged(MapCamera camera, bool hasGesture) {
    if (hasGesture) {
      setState(() {
        _selectedLatLng = camera.center;
        _isResolvingAddress = true;
      });

      _debounceTimer?.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 500), () {
        _resolveAddressFor(camera.center);
      });
    }
  }

  Future<void> _resolveAddressFor(LatLng pos) async {
    if (!mounted) return;
    setState(() => _isResolvingAddress = true);
    try {
      final geo = await RealtimeLocationService.instance
          .reverseGeocode(pos.latitude, pos.longitude);
      if (mounted) {
        setState(() {
          _resolvedAddress = geo['address'] ??
              '${pos.latitude.toStringAsFixed(5)}° N, ${pos.longitude.toStringAsFixed(5)}° E';
          _isResolvingAddress = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _resolvedAddress =
              '${pos.latitude.toStringAsFixed(5)}° N, ${pos.longitude.toStringAsFixed(5)}° E';
          _isResolvingAddress = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing || _selectedLatLng == null) {
      return Container(
        color: Colors.white,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Center(
                  child: SizedBox(
                    width: 30,
                    height: 30,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Color(0xFF4F46E5),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Locking Exact GPS Location...',
                style: GoogleFonts.outfit(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Connecting to satellites for high precision coordinates',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentPos = _selectedLatLng!;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. FlutterMap Tile Layer
          Positioned.fill(
            child: FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: currentPos,
                initialZoom: 17.5,
                minZoom: 4,
                maxZoom: 19,
                onPositionChanged: _onPositionChanged,
                onTap: (tapPosition, point) {
                  _mapController.move(point, _mapController.camera.zoom);
                  setState(() => _selectedLatLng = point);
                  _resolveAddressFor(point);
                },
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.isafety.app',
                ),
              ],
            ),
          ),

          // 2. Fixed Center Pin (Pointer)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    'Exact Site Location',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                const Icon(
                  Icons.location_pin,
                  color: Color(0xFFEF4444),
                  size: 44,
                ),
                Container(
                  width: 8,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: Colors.black38,
                    shape: BoxShape.circle,
                  ),
                ),
                // Offset spacer so the pin point matches the exact map center
                const SizedBox(height: 48),
              ],
            ),
          ),

          // 3. Top Header Card
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Color(0xFF0F172A)),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Pinpoint Meeting Location',
                          style: GoogleFonts.outfit(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Drag the map to position the pin directly on the site',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3.1 GPS Disabled Warning Banner
          if (_gpsDisabled)
            Positioned(
              top: MediaQuery.of(context).padding.top + 76,
              left: 16,
              right: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_off_rounded,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Device Location is OFF. Turn ON to lock exact site.',
                        style: GoogleFonts.outfit(
                          fontSize: 11.5,
                          color: const Color(0xFF991B1B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () async {
                        await Geolocator.openLocationSettings();
                        _recenterToGps();
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Turn ON',
                          style: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // 4. GPS Recenter Button
          Positioned(
            bottom: 215,
            right: 16,
            child: Material(
              color: Colors.white,
              elevation: 4,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _isRecentering ? null : _recenterToGps,
                child: Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  child: _isRecentering
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF4F46E5),
                          ),
                        )
                      : const Tooltip(
                          message: 'Snap to Live GPS',
                          child: Icon(
                            Icons.my_location_rounded,
                            color: Color(0xFF4F46E5),
                            size: 22,
                          ),
                        ),
                ),
              ),
            ),
          ),

          // 5. Bottom Confirmation Card
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(context).padding.bottom + 16,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 14,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF2FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFF4F46E5),
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Selected Location',
                              style: GoogleFonts.outfit(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            _isResolvingAddress
                                ? Row(
                                    children: [
                                      const SizedBox(
                                        width: 13,
                                        height: 13,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF4F46E5),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Resolving exact street address...',
                                        style: GoogleFonts.outfit(
                                          fontSize: 13,
                                          fontStyle: FontStyle.italic,
                                          color: const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  )
                                : Text(
                                    _resolvedAddress.isNotEmpty
                                        ? _resolvedAddress
                                        : 'Locating place...',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF0F172A),
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                            const SizedBox(height: 3),
                            Text(
                              '${currentPos.latitude.toStringAsFixed(5)}° N, ${currentPos.longitude.toStringAsFixed(5)}° E',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: const Color(0xFF94A3B8),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () {
                        final finalAddress = _resolvedAddress.trim().isNotEmpty
                            ? _resolvedAddress.trim()
                            : '${currentPos.latitude.toStringAsFixed(5)}° N, ${currentPos.longitude.toStringAsFixed(5)}° E';
                        Navigator.of(context).pop(
                          LocationPickerResult(
                            address: finalAddress,
                            latitude: currentPos.latitude,
                            longitude: currentPos.longitude,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1E1B4B),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              size: 18, color: Color(0xFFC7D2FE)),
                          const SizedBox(width: 8),
                          Text(
                            'Confirm Location',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
