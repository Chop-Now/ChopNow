/// Password rules, matching the server (Backend/middleware/validation.js):
/// at least 8 characters with an uppercase letter, a lowercase letter and a
/// number. Checking here means people see what is missing before they submit,
/// instead of getting the server's refusal.
class PasswordRules {
  PasswordRules._();

  static bool hasLength(String v) => v.length >= 8;
  static bool hasNumber(String v) => RegExp(r'\d').hasMatch(v);
  static bool hasUpper(String v) => RegExp(r'[A-Z]').hasMatch(v);
  static bool hasLower(String v) => RegExp(r'[a-z]').hasMatch(v);

  /// True when the server would accept this password.
  static bool isValid(String v) =>
      hasLength(v) && hasNumber(v) && hasUpper(v) && hasLower(v);

  /// A short message saying what is missing, or null when it is valid.
  static String? problem(String v) {
    if (v.isEmpty) return 'Please enter a password.';
    if (!hasLength(v)) return 'Use at least 8 characters.';
    if (!hasUpper(v) || !hasLower(v)) {
      return 'Use both uppercase and lowercase letters.';
    }
    if (!hasNumber(v)) return 'Add at least one number.';
    return null;
  }

  /// 0 (empty) to 4 (strong), for the strength meter.
  static int strength(String v) {
    if (v.isEmpty) return 0;
    var score = 0;
    if (hasLength(v)) score++;
    if (hasUpper(v) && hasLower(v)) score++;
    if (hasNumber(v)) score++;
    if (v.length >= 12 || RegExp(r'[^A-Za-z0-9]').hasMatch(v)) score++;
    // A password that is too short can never read as strong.
    if (!hasLength(v)) score = score.clamp(0, 1);
    return score;
  }

  static String strengthLabel(String v) {
    if (v.isEmpty) return 'Min. 8 characters';
    if (!hasLength(v)) return 'Too short';
    switch (strength(v)) {
      case 4:
        return 'Strong password';
      case 3:
        return 'Good password';
      case 2:
        return 'Fair password';
      default:
        return 'Weak password';
    }
  }
}

/// Email check shared by the auth screens.
bool isValidEmail(String email) => RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(email.trim());
