import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/media_service.dart';
import '../data/auth_service.dart';
import '../models/user_profile.dart';
import '../utils/image_pick.dart';
import '../utils/validators.dart';
import '../widgets/app_card.dart';
import '../widgets/media_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onSave,
    this.email,
  });

  final UserProfile profile;
  final String? email;
  final Future<void> Function(UserProfile profile) onSave;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _bio;
  String? _style;
  String? _experience;
  late final Set<String> _markets;
  String? _avatarPath;
  Uint8List? _pickedBytes;
  String? _pickedType;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _name = TextEditingController(text: p.name);
    _bio = TextEditingController(text: p.bio);
    _style = traderStyles.contains(p.style) ? p.style : null;
    _experience = experienceLevels.contains(p.experience) ? p.experience : null;
    _markets = {...p.markets};
    _avatarPath = p.avatarPath;
  }

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    try {
      final img = await pickImage();
      if (img == null) return;
      setState(() {
        _pickedBytes = img.bytes;
        _pickedType = img.contentType;
      });
    } on FormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open that image.')),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final media = MediaService.instance;
      final old = widget.profile.avatarPath;
      var avatar = _avatarPath;
      if (_pickedBytes != null) {
        avatar = await media.upload(
          bytes: _pickedBytes!,
          folder: 'avatar',
          name: 'avatar-${DateTime.now().millisecondsSinceEpoch}',
          contentType: _pickedType ?? 'image/jpeg',
        );
      }
      if (old != null && old != avatar) media.remove(old);

      await widget.onSave(
        UserProfile(
          name: _name.text.trim(),
          style: _style,
          experience: _experience,
          markets: _markets.toList(),
          bio: _bio.text.trim(),
          avatarPath: avatar,
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved')));
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        final detail = e is AuthException ? friendlyAuthError(e) : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save your profile. $detail')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    final shownName = _name.text.trim().isEmpty ? 'Trader' : _name.text.trim();
    final hasPhoto =
        _pickedBytes != null ||
        (_avatarPath != null && _avatarPath!.isNotEmpty);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Column(
                    children: [
                      Stack(
                        children: [
                          UserAvatar(
                            name: shownName,
                            path: _avatarPath,
                            memory: _pickedBytes,
                            radius: 52,
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: IconButton.filled(
                              onPressed: _busy ? null : _pickPhoto,
                              icon: const Icon(Icons.photo_camera, size: 20),
                            ),
                          ),
                        ],
                      ),
                      if (hasPhoto)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                  _pickedBytes = null;
                                  _avatarPath = null;
                                }),
                          child: const Text('Remove photo'),
                        ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'About you',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Full name',
                        ),
                        validator: validateName,
                        onChanged: (_) => setState(() {}),
                      ),
                      if (widget.email != null) ...[
                        gap,
                        InputDecorator(
                          decoration: const InputDecoration(labelText: 'Email'),
                          child: Text(widget.email!),
                        ),
                      ],
                      gap,
                      TextFormField(
                        controller: _bio,
                        maxLength: 200,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'About me / trading goal',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
                gap,
                AppCard(
                  title: 'Trading persona',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _style,
                        decoration: const InputDecoration(
                          labelText: 'Trading style',
                        ),
                        items: [
                          for (final s in traderStyles)
                            DropdownMenuItem(value: s, child: Text(s)),
                        ],
                        onChanged: (v) => setState(() => _style = v),
                      ),
                      gap,
                      DropdownButtonFormField<String>(
                        initialValue: _experience,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Experience',
                        ),
                        items: [
                          for (final e in experienceLevels)
                            DropdownMenuItem(value: e, child: Text(e)),
                        ],
                        onChanged: (v) => setState(() => _experience = v),
                      ),
                      gap,
                      Text(
                        'Markets you trade',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final m in marketOptions)
                            FilterChip(
                              label: Text(m),
                              selected: _markets.contains(m),
                              onSelected: (v) => setState(() {
                                if (v) {
                                  _markets.add(m);
                                } else {
                                  _markets.remove(m);
                                }
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Save profile'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
