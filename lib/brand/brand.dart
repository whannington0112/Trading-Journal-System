class Brand {
  Brand._();

  static const name = 'Hangs Trading Journal';
  // Home-screen label: Android shows about 12 characters under the icon.
  static const shortName = 'Hangs Journal';
  static const tagline = 'Trade with a plan. Review with proof.';

  // Configure these at build time. Empty values hide the links in the app.
  static const supportEmail = '';
  static const privacyUrl = String.fromEnvironment('PRIVACY_POLICY_URL');
  static const accountDeletionUrl = String.fromEnvironment(
    'ACCOUNT_DELETION_URL',
  );
  static const termsUrl = String.fromEnvironment('TERMS_URL');
}
