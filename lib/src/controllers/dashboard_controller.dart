import 'package:get/get.dart';

import '../services/mindaptix_v1_api.dart';

class DashboardController extends GetxController {
  DashboardController({required this.client});
  final MindaptixV1ApiClient client;

  final isLoading = true.obs;
  final tasks = <Map<String, dynamic>>[].obs;
  final notifications = <CrmNotificationItem>[].obs;
  final error = RxnString();

  int get openTasksCount =>
      tasks.where((t) => !['COMPLETED', 'CLOSED'].contains(t['status'])).length;
  int get inProgressCount =>
      tasks.where((t) => t['status'] == 'IN_PROGRESS').length;
  int get unreadAlertsCount =>
      notifications.where((n) => n.readAt == null).length;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  Future<void> load() async {
    isLoading.value = true;
    error.value = null;

    final taskResult = await client.getTasks(limit: 50);
    final notificationResult = await client.getNotifications(limit: 8);

    tasks.assignAll(taskResult.data ?? []);
    notifications.assignAll(notificationResult.data ?? []);
    error.value = taskResult.error ?? notificationResult.error;

    isLoading.value = false;
  }
}
