import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';

import '../services/mindaptix_v1_api.dart';

class AttendanceController extends GetxController {
  AttendanceController({required this.client});
  final MindaptixV1ApiClient client;

  final isLoading = true.obs;
  final isSubmitting = false.obs;
  final checkedIn = false.obs;
  final checkedOut = false.obs;
  final mode = 'OFFICE'.obs;
  final checkInTime = RxnString();
  final checkInDate = RxnString();
  final checkOutTime = RxnString();
  final checkOutDate = RxnString();
  final detail = RxnString();
  final geoError = RxnString();
  final undoVisible = false.obs;
  final currentTime = DateTime.now().obs;

  Timer? _clockTimer;
  Timer? _undoTimer;

  static const double officeLat = 30.71033;
  static const double officeLng = 76.690894;
  static const double officeRadiusMeters = 1000;

  @override
  void onInit() {
    super.onInit();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      currentTime.value = DateTime.now();
    });
    load();
  }

  @override
  void onClose() {
    _clockTimer?.cancel();
    _undoTimer?.cancel();
    super.onClose();
  }

  Future<void> load() async {
    isLoading.value = true;
    geoError.value = null;

    final result = await client.getTodayAttendance();
    if (result.isSuccess && result.data != null) {
      final a = result.data!;
      checkedIn.value = a['status'] != null;
      checkedOut.value = a['status'] == 'COMPLETED';
      mode.value = a['workMode']?.toString() ?? 'OFFICE';
      if (a['checkInAt'] != null) {
        final dt = DateTime.tryParse(a['checkInAt'].toString());
        if (dt != null) {
          checkInTime.value = _formatTime12(dt.toLocal());
          checkInDate.value = _formatDateShort(dt.toLocal());
        }
      }
      if (a['checkOutAt'] != null) {
        final dt = DateTime.tryParse(a['checkOutAt'].toString());
        if (dt != null) {
          checkOutTime.value = _formatTime12(dt.toLocal());
          checkOutDate.value = _formatDateShort(dt.toLocal());
        }
      }
    }

    isLoading.value = false;
  }

  Future<Position> _position() async {
    var serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw 'Location services are disabled on your device.';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw 'Location permission was denied.';
      }
    }
    if (permission == LocationPermission.deniedForever) {
      throw 'Location permissions are permanently denied.';
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Future<void> checkIn() async {
    if (checkedIn.value && !checkedOut.value) return;
    isSubmitting.value = true;
    geoError.value = null;
    detail.value = null;

    try {
      final p = await _position();
      if (mode.value == 'OFFICE') {
        final distance = Geolocator.distanceBetween(
          p.latitude,
          p.longitude,
          officeLat,
          officeLng,
        );
        if (distance > officeRadiusMeters) {
          throw 'You are ${distance.round()}m away from the office. Office check-in is allowed only within ${officeRadiusMeters.round()}m.';
        }
      }

      final result = await client.checkIn(
        workMode: mode.value,
        latitude: p.latitude,
        longitude: p.longitude,
        accuracy: p.accuracy,
      );

      if (result.isSuccess) {
        checkedIn.value = true;
        checkedOut.value = false;
        final now = DateTime.now();
        checkInTime.value = _formatTime12(now);
        checkInDate.value = _formatDateShort(now);
        detail.value = 'Check-in recorded successfully.';
      } else {
        geoError.value = result.error ?? 'Check-in failed.';
      }
    } catch (e) {
      geoError.value = e.toString();
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> checkOut({String pendingReason = ''}) async {
    if (!checkedIn.value || checkedOut.value) return;
    isSubmitting.value = true;
    geoError.value = null;
    detail.value = null;

    try {
      final p = await _position();
      final result = await client.checkOut(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracy: p.accuracy,
        pendingTaskReason: pendingReason,
      );

      if (result.isSuccess) {
        checkedOut.value = true;
        final now = DateTime.now();
        checkOutTime.value = _formatTime12(now);
        checkOutDate.value = _formatDateShort(now);
        detail.value = 'Check-out recorded successfully.';
        undoVisible.value = true;
        _undoTimer?.cancel();
        _undoTimer = Timer(const Duration(minutes: 15), () {
          undoVisible.value = false;
        });
      } else {
        geoError.value = result.error ?? 'Check-out failed.';
      }
    } catch (e) {
      geoError.value = e.toString();
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> undo() async {
    isSubmitting.value = true;
    try {
      final result = await client.cancelCheckout();
      if (result.isSuccess) {
        checkedOut.value = false;
        checkOutTime.value = 'Not marked';
        checkOutDate.value = null;
        undoVisible.value = false;
        detail.value = 'Check-out cancelled.';
      } else {
        detail.value = result.error ?? 'Undo failed.';
      }
    } finally {
      isSubmitting.value = false;
    }
  }

  String _formatTime12(DateTime dt) {
    final hour = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final p = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$m $p';
  }

  String _formatDateShort(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }
}
