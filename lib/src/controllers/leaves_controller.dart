import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/mindaptix_v1_api.dart';

class LeavesController extends GetxController {
  LeavesController({required this.client});
  final MindaptixV1ApiClient client;

  final isLoading = true.obs;
  final isSubmitting = false.obs;
  final error = RxnString();
  final successMessage = RxnString();

  final pendingCount = 0.obs;
  final approvedCount = 0.obs;
  final rejectedCount = 0.obs;
  final historyCount = 0.obs;
  final leaves = <Map<String, dynamic>>[].obs;

  final leaveType = 'PAID'.obs;
  final startDate = DateTime.now().obs;
  final endDate = DateTime.now().obs;
  final reasonController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    load();
  }

  @override
  void onClose() {
    reasonController.dispose();
    super.onClose();
  }

  Future<void> load() async {
    isLoading.value = true;
    error.value = null;

    final result = await client.getLeavesData();

    if (result.isSuccess && result.data != null) {
      final data = result.data!;
      final leavesList = (data['leaves'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();

      final summaryList = data['summaryCards'] as List<dynamic>?;
      int p = 0, a = 0, r = 0, h = leavesList.length;

      if (summaryList != null) {
        for (final item in summaryList) {
          final m = item as Map<String, dynamic>;
          final label = m['label']?.toString().toLowerCase();
          final val = int.tryParse(m['value']?.toString() ?? '0') ?? 0;
          if (label == 'pending') p = val;
          if (label == 'approved') a = val;
          if (label == 'rejected') r = val;
          if (label == 'history') h = val;
        }
      } else {
        p = leavesList.where((item) => item['status'] == 'PENDING').length;
        a = leavesList.where((item) => item['status'] == 'APPROVED').length;
        r = leavesList.where((item) => item['status'] == 'REJECTED').length;
      }

      leaves.assignAll(leavesList);
      pendingCount.value = p;
      approvedCount.value = a;
      rejectedCount.value = r;
      historyCount.value = h;
    } else {
      error.value = result.error;
    }

    isLoading.value = false;
  }

  Future<bool> applyLeave() async {
    final reason = reasonController.text.trim();
    if (reason.length < 6) {
      Get.snackbar(
        'Validation Error',
        'Please write a proper reason (minimum 6 characters).',
        backgroundColor: const Color(0xFF6D28D9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    if (endDate.value.isBefore(startDate.value)) {
      Get.snackbar(
        'Validation Error',
        'End date cannot be earlier than start date.',
        backgroundColor: const Color(0xFF6D28D9),
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      return false;
    }

    isSubmitting.value = true;
    error.value = null;
    successMessage.value = null;

    final startStr = _formatYMD(startDate.value);
    final endStr = _formatYMD(endDate.value);

    final result = await client.applyLeave(
      leaveType: leaveType.value,
      startDate: startStr,
      endDate: endStr,
      reason: reason,
    );

    isSubmitting.value = false;

    if (result.isSuccess) {
      reasonController.clear();
      successMessage.value = 'Leave request submitted successfully.';
      pendingCount.value += 1;
      historyCount.value += 1;
      leaves.insert(0, {
        'id': 'temp_${DateTime.now().millisecondsSinceEpoch}',
        'leaveType': leaveType.value,
        'startDate': startStr,
        'endDate': endStr,
        'reason': reason,
        'status': 'PENDING',
        'requestedDays': endDate.value.difference(startDate.value).inDays + 1,
      });
      load();
      return true;
    } else {
      error.value = result.error;
      return false;
    }
  }

  String _formatYMD(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
