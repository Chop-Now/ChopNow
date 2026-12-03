import 'package:flutter/foundation.dart';

/// What this build of ChopNow includes.
///
/// [riderApp] is off: deliveries are carried by an outside courier partner
/// (the same one the website uses), booked by the shop when it sends an order
/// out. The customer sees the booking reference and the delivery help line,
/// the shop sends the order out and ChopNow marks it delivered. There is no
/// rider sign-up, rider home or rider role switch in the app. The rider
/// screens stay in the code, behind this switch, for a later build.
class AppFeatures {
  const AppFeatures._();

  static bool riderApp = false;

  /// Tests that exercise the rider screens turn the switch on and put it back.
  @visibleForTesting
  static void setRiderApp(bool on) => riderApp = on;
}
