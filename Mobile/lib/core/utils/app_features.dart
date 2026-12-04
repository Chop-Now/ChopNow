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

  /// "Pay in person" (cash at pickup / on delivery) is switched off: customers
  /// pay with MTN Mobile Money or Airtel Money only. The checkout option, its
  /// copy and the order handling stay in the code; set this to true (and the
  /// server's `cashPaymentsEnabled` option) to bring it back.
  static bool payInPerson = false;

  @visibleForTesting
  static void setPayInPerson(bool on) => payInPerson = on;

  /// Tests that exercise the rider screens turn the switch on and put it back.
  @visibleForTesting
  static void setRiderApp(bool on) => riderApp = on;
}
