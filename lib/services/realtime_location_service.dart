import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class RealtimeLocationData {
  final double latitude;
  final double longitude;
  final double accuracy;
  final String address;
  final String locality;
  final String city;
  final String state;
  final String country;
  final bool isLiveGps;
  final String statusText;
  final DateTime timestamp;

  const RealtimeLocationData({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.address,
    this.locality = '',
    this.city = '',
    this.state = '',
    this.country = '',
    required this.isLiveGps,
    required this.statusText,
    required this.timestamp,
  });

  String get formattedCoordinates =>
      '${latitude.toStringAsFixed(5)}° N, ${longitude.toStringAsFixed(5)}° E';

  String get shortDisplay => address.isNotEmpty ? address : formattedCoordinates;
}

class RealtimeLocationService {
  RealtimeLocationService._();
  static final RealtimeLocationService instance = RealtimeLocationService._();

  final ValueNotifier<RealtimeLocationData?> currentLocationNotifier =
      ValueNotifier<RealtimeLocationData?>(null);

  final ValueNotifier<bool> isFetchingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<String?> errorNotifier = ValueNotifier<String?>(null);

  RealtimeLocationData? get currentLocation => currentLocationNotifier.value;

  /// High-accuracy reverse geocoding via OpenStreetMap Nominatim (street & building level)
  /// with BigDataCloud and coordinate fallbacks.
  Future<Map<String, String>> reverseGeocode(double lat, double lng) async {
    // 1. Try Nominatim for exact street, road, building & neighbourhood
    try {
      final url = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&addressdetails=1',
      );
      final response = await http
          .get(url, headers: {'User-Agent': 'iSafetyApp/1.0'})
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final addr = (data['address'] as Map<String, dynamic>?) ?? {};

        final houseNumber = (addr['house_number'] ?? '').toString().trim();
        final road = (addr['road'] ??
                addr['street'] ??
                addr['pedestrian'] ??
                addr['footway'] ??
                addr['path'] ??
                '')
            .toString()
            .trim();
        final building = (addr['building'] ??
                addr['amenity'] ??
                addr['industrial'] ??
                addr['commercial'] ??
                '')
            .toString()
            .trim();
        final suburb = (addr['suburb'] ??
                addr['neighbourhood'] ??
                addr['quarter'] ??
                addr['residential'] ??
                '')
            .toString()
            .trim();
        final city = (addr['city'] ??
                addr['town'] ??
                addr['village'] ??
                addr['county'] ??
                addr['city_district'] ??
                '')
            .toString()
            .trim();
        final state = (addr['state'] ?? '').toString().trim();
        final country = (addr['country'] ?? '').toString().trim();
        final postcode = (addr['postcode'] ?? '').toString().trim();

        final parts = <String>[];
        if (building.isNotEmpty) parts.add(building);
        if (houseNumber.isNotEmpty && road.isNotEmpty) {
          parts.add('$houseNumber $road');
        } else if (road.isNotEmpty) {
          parts.add(road);
        }
        if (suburb.isNotEmpty && !parts.contains(suburb)) parts.add(suburb);
        if (city.isNotEmpty && !parts.contains(city)) parts.add(city);
        if (postcode.isNotEmpty) parts.add(postcode);

        String fullAddress = parts.join(', ');
        if (fullAddress.isEmpty) {
          fullAddress = (data['display_name'] ?? '').toString().trim();
        }

        if (fullAddress.isNotEmpty) {
          return {
            'address': fullAddress,
            'locality': suburb.isNotEmpty ? suburb : city,
            'city': city,
            'state': state,
            'country': country,
          };
        }
      }
    } catch (_) {}

    // 2. Fallback to BigDataCloud
    try {
      final url = Uri.parse(
        'https://api.bigdatacloud.net/data/reverse-geocode-client?latitude=$lat&longitude=$lng&localityLanguage=en',
      );
      final response = await http.get(url).timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final locality = (data['locality'] ?? '').toString().trim();
        final city = (data['city'] ?? '').toString().trim();
        final principalSubdivision = (data['principalSubdivision'] ?? '').toString().trim();
        final countryName = (data['countryName'] ?? '').toString().trim();

        final parts = <String>[];
        if (locality.isNotEmpty) parts.add(locality);
        if (city.isNotEmpty && city != locality) parts.add(city);
        if (principalSubdivision.isNotEmpty && principalSubdivision != city) {
          parts.add(principalSubdivision);
        } else if (countryName.isNotEmpty && parts.isEmpty) {
          parts.add(countryName);
        }

        final address = parts.isNotEmpty
            ? parts.join(', ')
            : (countryName.isNotEmpty ? countryName : 'Area around ${lat.toStringAsFixed(3)}°, ${lng.toStringAsFixed(3)}°');

        return {
          'address': address,
          'locality': locality,
          'city': city,
          'state': principalSubdivision,
          'country': countryName,
        };
      }
    } catch (_) {}

    // Fallback if network lookup fails
    return {
      'address': '${lat.toStringAsFixed(4)}° N, ${lng.toStringAsFixed(4)}° E',
      'locality': '',
      'city': '',
      'state': '',
      'country': '',
    };
  }

  /// IP Fallback when GPS hardware is off or satellite unavailable indoors
  Future<RealtimeLocationData?> fetchIpFallback() async {
    try {
      final res = await http
          .get(Uri.parse('https://api.bigdatacloud.net/data/reverse-geocode-client'))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final lat = (data['latitude'] as num?)?.toDouble();
        final lon = (data['longitude'] as num?)?.toDouble();
        if (lat != null && lon != null) {
          final city = (data['city'] ?? data['locality'] ?? '').toString().trim();
          final region = (data['principalSubdivision'] ?? '').toString().trim();
          final country = (data['countryName'] ?? '').toString().trim();

          final parts = <String>[];
          if (city.isNotEmpty) parts.add(city);
          if (region.isNotEmpty && region != city) parts.add(region);
          if (country.isNotEmpty && parts.isEmpty) parts.add(country);

          final address = parts.isNotEmpty
              ? parts.join(', ')
              : 'Approx Network Location';

          return RealtimeLocationData(
            latitude: lat,
            longitude: lon,
            accuracy: 1000.0,
            address: address,
            city: city,
            state: region,
            country: country,
            isLiveGps: false,
            statusText: 'Approx Network Location',
            timestamp: DateTime.now(),
          );
        }
      }
    } catch (_) {}
    return null;
  }

  /// Master fetch: Tries cached GPS -> Live GPS -> IP Fallback with full address
  Future<RealtimeLocationData?> acquireRealtimeLocation({
    bool openSettingsIfDisabled = false,
    bool forceRefresh = false,
  }) async {
    if (isFetchingNotifier.value && !forceRefresh) return currentLocation;
    isFetchingNotifier.value = true;
    errorNotifier.value = null;

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (openSettingsIfDisabled) {
          await Geolocator.openLocationSettings();
          serviceEnabled = await Geolocator.isLocationServiceEnabled();
        }
        if (!serviceEnabled) {
          final ipData = await fetchIpFallback();
          if (ipData != null && currentLocation == null) {
            currentLocationNotifier.value = ipData;
          }
          isFetchingNotifier.value = false;
          errorNotifier.value = 'GPS service disabled on device';
          return currentLocation;
        }
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          final ipData = await fetchIpFallback();
          if (ipData != null && currentLocation == null) {
            currentLocationNotifier.value = ipData;
          }
          isFetchingNotifier.value = false;
          errorNotifier.value = 'Location permission denied';
          return currentLocation;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        final ipData = await fetchIpFallback();
        if (ipData != null && currentLocation == null) {
          currentLocationNotifier.value = ipData;
        }
        isFetchingNotifier.value = false;
        errorNotifier.value = 'Location permission permanently denied';
        return currentLocation;
      }

      // Step 1: Instant Last Known Position (0-10ms)
      Position? lastPos;
      try {
        lastPos = await Geolocator.getLastKnownPosition();
        if (lastPos != null && (currentLocation == null || forceRefresh)) {
          final geo = await reverseGeocode(lastPos.latitude, lastPos.longitude);
          currentLocationNotifier.value = RealtimeLocationData(
            latitude: lastPos.latitude,
            longitude: lastPos.longitude,
            accuracy: lastPos.accuracy,
            address: geo['address'] ?? '',
            locality: geo['locality'] ?? '',
            city: geo['city'] ?? '',
            state: geo['state'] ?? '',
            country: geo['country'] ?? '',
            isLiveGps: lastPos.accuracy <= 100,
            statusText: 'Last Known Position (±${lastPos.accuracy.round()}m)',
            timestamp: lastPos.timestamp,
          );
        }
      } catch (_) {}

      // Step 2: High-accuracy Live GPS Satellite Lock (fast 6s timeout)
      Position? livePos;
      try {
        livePos = await Geolocator.getCurrentPosition(
          locationSettings: defaultTargetPlatform == TargetPlatform.android
              ? AndroidSettings(
                  accuracy: LocationAccuracy.high,
                  distanceFilter: 0,
                  forceLocationManager: false,
                  intervalDuration: const Duration(seconds: 1),
                  timeLimit: const Duration(seconds: 6),
                )
              : const LocationSettings(
                  accuracy: LocationAccuracy.high,
                  timeLimit: Duration(seconds: 6),
                ),
        );
      } catch (_) {
        // Fallback A: Try medium accuracy (Wi-Fi/Cell) which is fast indoors
        try {
          livePos = await Geolocator.getCurrentPosition(
            locationSettings: defaultTargetPlatform == TargetPlatform.android
                ? AndroidSettings(
                    accuracy: LocationAccuracy.medium,
                    distanceFilter: 0,
                    forceLocationManager: false,
                    timeLimit: const Duration(seconds: 4),
                  )
                : const LocationSettings(
                    accuracy: LocationAccuracy.medium,
                    timeLimit: Duration(seconds: 4),
                  ),
          );
        } catch (_) {
          // Fallback B: If last known position was available, use it!
          if (lastPos != null) {
            livePos = lastPos;
          }
        }
      }

      if (livePos != null) {
        final liveGeo = await reverseGeocode(livePos.latitude, livePos.longitude);
        final result = RealtimeLocationData(
          latitude: livePos.latitude,
          longitude: livePos.longitude,
          accuracy: livePos.accuracy,
          address: liveGeo['address'] ?? '',
          locality: liveGeo['locality'] ?? '',
          city: liveGeo['city'] ?? '',
          state: liveGeo['state'] ?? '',
          country: liveGeo['country'] ?? '',
          isLiveGps: true,
          statusText: 'Live GPS Locked (±${livePos.accuracy.round()}m)',
          timestamp: livePos.timestamp,
        );

        currentLocationNotifier.value = result;
        isFetchingNotifier.value = false;
        return result;
      }

      // If livePos is still null, try IP fallback
      final ipData = await fetchIpFallback();
      if (ipData != null) {
        currentLocationNotifier.value = ipData;
      }
      isFetchingNotifier.value = false;
      return currentLocation;
    } catch (e) {
      if (currentLocation == null) {
        final ipData = await fetchIpFallback();
        if (ipData != null) {
          currentLocationNotifier.value = ipData;
        }
      }
      isFetchingNotifier.value = false;
      return currentLocation;
    }
  }

  Future<void> openSettings() async {
    await Geolocator.openLocationSettings();
  }
}

