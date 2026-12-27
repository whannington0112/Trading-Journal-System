const traderStyles = ['Scalper', 'Day trader', 'Swing trader', 'Position trader'];

const experienceLevels = [
  'Beginner (under 1 year)',
  'Intermediate (1 to 3 years)',
  'Advanced (3+ years)',
];

const marketOptions = ['Forex', 'Metals', 'Energies', 'Indices', 'Treasury yields'];

class UserProfile {
  const UserProfile({
    this.name = '',
    this.style,
    this.experience,
    this.markets = const [],
    this.bio = '',
    this.avatarPath,
  });

  factory UserProfile.fromMetadata(Map<String, dynamic>? m, {String? email}) {
    final raw = (m?['full_name'] ?? m?['name']) as String?;
    final name = (raw != null && raw.trim().isNotEmpty)
        ? raw.trim()
        : (email?.split('@').first ?? '');
    return UserProfile(
      name: name,
      style: m?['trader_style'] as String?,
      experience: m?['experience'] as String?,
      markets: ((m?['markets'] as List?) ?? const []).map((e) => e.toString()).toList(),
      bio: (m?['bio'] as String?) ?? '',
      avatarPath: m?['avatar_path'] as String?,
    );
  }

  final String name;
  final String? style;
  final String? experience;
  final List<String> markets;
  final String bio;
  final String? avatarPath;

  Map<String, dynamic> toMetadata() => {
        'full_name': name,
        'trader_style': style,
        'experience': experience,
        'markets': markets,
        'bio': bio,
        'avatar_path': avatarPath,
      };
}