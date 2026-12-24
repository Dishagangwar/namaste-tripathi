/// Null when [value] looks like a complete email address.
String? validateEmail(String? value) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((value ?? '').trim())
    ? null
    : 'Enter a valid email';

/// Null when [value] has at least ten digits and nothing but the usual
/// phone punctuation.
String? validatePhone(String? value) {
  final text = (value ?? '').trim();
  final digits = RegExp(r'\d').allMatches(text).length;
  return digits >= 10 && RegExp(r'^[\d +()-]+$').hasMatch(text)
      ? null
      : 'Enter a valid phone number';
}

/// Null when [value] could be a mobile number in [countryCode]. A leading
/// zero, the trunk prefix people dial within a country, is ignored.
String? validateMobile(String countryCode, String? value) {
  final digits = (value ?? '')
      .replaceAll(RegExp(r'\D'), '')
      .replaceFirst(RegExp(r'^0+'), '');
  final valid = countryCode == '+91'
      ? RegExp(r'^[6-9]\d{9}$').hasMatch(digits)
      : digits.length >= 7 && digits.length <= 12;
  return valid ? null : 'Enter a valid mobile number';
}
