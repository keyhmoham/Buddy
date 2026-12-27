import 'dart:async';
import 'package:geolocator/geolocator.dart';

/// Where the person is: a point and how far off it may be, in metres.
typedef Fix = ({double lat, double lng, double accuracy});

/// Why the person's position is not known.
enum FixProblem { off, denied }

class FixException implements Exception {
  const FixException(this.problem);
  final FixProblem problem;
}

/// The device's position (the browser's on the web). Throws [FixException] when the position is off or not allowed.
Future<Fix> deviceFix() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const FixException(FixProblem.off);
  }
  var p = await Geolocator.checkPermission();
  if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
  if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
    throw const FixException(FixProblem.denied);
  }
  final pos = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 20),
    ),
  );
  return (lat: pos.latitude, lng: pos.longitude, accuracy: pos.accuracy);
}
