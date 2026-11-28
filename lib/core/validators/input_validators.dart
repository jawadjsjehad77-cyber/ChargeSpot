class InputValidators {
  static String? name(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) {
      return 'Name is required';
    }
    if (RegExp(r'[0-9]').hasMatch(s)) {
      return 'Name must not contain numbers';
    }
    if (!RegExp(
      r"^[A-Za-z\u0600-\u06FF][A-Za-z\u0600-\u06FF .'-]{1,49}$",
    ).hasMatch(s)) {
      return 'Enter a valid name';
    }
    return null;
  }

  static String? email(String? v) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) {
      return 'Email is required';
    }
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(s)) {
      return 'Enter a valid email';
    }
    return null;
  }

  static String? password(String? v) {
    if (v == null || v.length < 8) {
      return 'Use at least 8 characters';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(v) || !RegExp(r'[0-9]').hasMatch(v)) {
      return 'Include at least one letter and one number';
    }
    return null;
  }

  static String? requiredText(String? v) =>
      v == null || v.trim().isEmpty ? 'This field is required' : null;
}
