final _emailRe = RegExp(r'^[A-Za-z0-9._%+\-]+@([A-Za-z0-9\-]+\.)+[A-Za-z]{2,}$');

const _blockedDomains = {
  'mailinator.com', '10minutemail.com', 'guerrillamail.com', 'tempmail.com',
  'temp-mail.org', 'yopmail.com', 'trashmail.com', 'sharklasers.com',
  'getnada.com', 'throwawaymail.com', 'fakeinbox.com', 'dispostable.com',
  'maildrop.cc', 'example.com', 'example.org', 'example.net', 'test.com',
  'test.test', 'localhost', 'invalid',
};

const _typoDomains = {
  'gmial.com': 'gmail.com',
  'gmai.com': 'gmail.com',
  'gamil.com': 'gmail.com',
  'gnail.com': 'gmail.com',
  'gmail.co': 'gmail.com',
  'hotmial.com': 'hotmail.com',
  'hotmail.co': 'hotmail.com',
  'yaho.com': 'yahoo.com',
  'yahooo.com': 'yahoo.com',
  'outlok.com': 'outlook.com',
  'icloud.co': 'icloud.com',
};

String? validateEmail(String? v) {
  final s = (v ?? '').trim().toLowerCase();
  if (s.isEmpty) return 'Enter your email';
  if (!_emailRe.hasMatch(s) || s.contains('..')) {
    return 'Enter a valid email address';
  }
  final domain = s.split('@').last;
  final fix = _typoDomains[domain];
  if (fix != null) return 'Did you mean @$fix?';
  if (_blockedDomains.contains(domain)) {
    return 'Please use a real email address you can access';
  }
  return null;
}

String? validateName(String? v) {
  final s = (v ?? '').trim();
  if (s.length < 2) return 'Enter your name';
  if (s.length > 60) return 'That name is too long';
  return null;
}

String? validatePassword(String? v) {
  final s = v ?? '';
  if (s.length < 8) return 'Use at least 8 characters';
  if (!RegExp(r'[A-Za-z]').hasMatch(s) || !RegExp(r'\d').hasMatch(s)) {
    return 'Include at least one letter and one number';
  }
  return null;
}

/// 0 (empty/very weak) to 5 (excellent).
int passwordStrength(String p) {
  var score = 0;
  if (p.length >= 8) score++;
  if (p.length >= 12) score++;
  if (RegExp(r'[a-z]').hasMatch(p) && RegExp(r'[A-Z]').hasMatch(p)) score++;
  if (RegExp(r'\d').hasMatch(p)) score++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(p)) score++;
  return score;
}