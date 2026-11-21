import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../utils/order_helpers.dart' show defaultCourierHelpPhone;

/// The few platform settings the app shows to people. Fetched from
/// GET /settings/public. Every field has a safe default so a slow or failed
/// request never blocks a screen: the help line in particular must always be
/// there when a delivery goes wrong.
class PlatformSettings {
  /// The number to call about a delivery that has a courier rider booked.
  final String courierHelpPhone;
  final String? supportEmail;
  final String? supportPhone;

  const PlatformSettings({
    this.courierHelpPhone = defaultCourierHelpPhone,
    this.supportEmail,
    this.supportPhone,
  });

  factory PlatformSettings.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return PlatformSettings(
      courierHelpPhone: clean(json['courierHelpPhone']) ?? defaultCourierHelpPhone,
      supportEmail: clean(json['supportEmail']),
      supportPhone: clean(json['supportPhone']),
    );
  }
}

final platformSettingsProvider = FutureProvider<PlatformSettings>((ref) async {
  try {
    final response = await ApiClient.instance.get('${AppEndpoints.settings}/public');
    final data = response.data;
    if (data is Map) {
      return PlatformSettings.fromJson(Map<String, dynamic>.from(data));
    }
  } catch (_) {
    // Fall through to the defaults below.
  }
  return const PlatformSettings();
});
