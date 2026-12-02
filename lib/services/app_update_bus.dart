import 'package:flutter/foundation.dart';

/// Categorized update event types for granular or app-wide refreshes across all HR pages.
enum HrUpdateType {
  all,
  attendance,
  leaves,
  documents,
  contracts,
  goals,
  employees,
  profile,
  company,
  assets,
  notifications,
}

/// Central Reactive Update Bus for instantaneous cross-page synchronization
/// whenever any action, mutation, or update occurs anywhere in the application.
class AppUpdateBus {
  AppUpdateBus._();

  static final ValueNotifier<int> _versionNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<HrUpdateType> _lastUpdateType =
      ValueNotifier<HrUpdateType>(HrUpdateType.all);
  static final ValueNotifier<Map<String, dynamic>> _lastPayload =
      ValueNotifier<Map<String, dynamic>>(const {});

  /// Listen to this notifier to trigger reactive page reloads.
  static ValueListenable<int> get updates => _versionNotifier;
  static ValueListenable<HrUpdateType> get lastType => _lastUpdateType;
  static ValueListenable<Map<String, dynamic>> get lastPayload => _lastPayload;

  /// Broadcast an instant update event across all active screens and listeners.
  static void notify([
    HrUpdateType type = HrUpdateType.all,
    Map<String, dynamic> payload = const {},
  ]) {
    _lastUpdateType.value = type;
    _lastPayload.value = payload;
    _versionNotifier.value++;
  }
}

