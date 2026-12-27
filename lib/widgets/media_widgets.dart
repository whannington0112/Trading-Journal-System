import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../data/media_service.dart';

class StorageImage extends StatefulWidget {
  const StorageImage({super.key, required this.path, this.fit = BoxFit.cover});

  final String path;
  final BoxFit fit;

  @override
  State<StorageImage> createState() => _StorageImageState();
}

class _StorageImageState extends State<StorageImage> {
  late Future<Uint8List> _future = MediaService.instance.load(widget.path);

  @override
  void didUpdateWidget(StorageImage old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _future = MediaService.instance.load(widget.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, s) {
        if (s.hasError) {
          return const Center(child: Icon(Icons.broken_image_outlined));
        }
        final bytes = s.data;
        if (bytes == null) {
          return const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        return Image.memory(bytes, fit: widget.fit, gaplessPlayback: true);
      },
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.path,
    this.memory,
    this.radius = 20,
  });

  final String name;
  final String? path;
  final Uint8List? memory;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primary,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: radius * 0.9,
          fontWeight: FontWeight.w800,
          color: scheme.onPrimary,
        ),
      ),
    );
    if (memory != null) {
      return CircleAvatar(radius: radius, backgroundImage: MemoryImage(memory!));
    }
    final p = path;
    if (p == null || p.isEmpty) return fallback;
    return SizedBox(
      width: radius * 2,
      height: radius * 2,
      child: ClipOval(child: StorageImage(path: p)),
    );
  }
}

/// Full-screen, zoomable viewer for a stored or freshly picked image.
void showImageViewer(BuildContext context, {String? path, Uint8List? bytes}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog.fullscreen(
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: bytes != null
                    ? Image.memory(bytes)
                    : StorageImage(path: path!, fit: BoxFit.contain),
              ),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: IconButton.filledTonal(
              onPressed: () => Navigator.of(ctx).pop(),
              icon: const Icon(Icons.close),
            ),
          ),
        ],
      ),
    ),
  );
}