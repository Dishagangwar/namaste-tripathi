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
