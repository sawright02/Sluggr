import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../data/card_photo_reader.dart';
import '../data/providers.dart';
import 'card_tile.dart';
import 'page_body.dart';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  static const _intro =
      'Photograph the front or back of a card. Fill the frame, and avoid '
      'glare.';

  bool _busy = false;
  String _message = _intro;
  List<CatalogEntry> _matches = const [];

  Future<void> _scan(PhotoSource source) async {
    setState(() => _busy = true);
    var message = _message;
    var matches = _matches;
    try {
      final text = await ref.read(cardPhotoReaderProvider).read(source);
      // Null means the user backed out, so leave things as they were.
      if (text != null) {
        matches = await ref.read(cardCatalogProvider).identify(text);
        message = matches.isNotEmpty
            ? 'Which card is it?'
            : text.trim().isEmpty
            ? 'No text found in that photo. Try again closer up, or try the '
                  'other side of the card.'
            : 'No matching card found. Try the other side of the card, or go '
                  'back and search by name.';
      }
    } on PlatformException catch (error) {
      matches = const [];
      message = switch (error.code) {
        'camera_access_denied' || 'camera_access_restricted' =>
          'Camera access is off. Turn it on for this app in Settings, or '
              'choose a photo instead.',
        'photo_access_denied' || 'photo_access_restricted' =>
          'Photo access is off. Turn it on for this app in Settings.',
        'no_available_camera' =>
          'This device has no camera. Choose a photo instead.',
        _ => _failed,
      };
    } on Exception {
      matches = const [];
      message = _failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _matches = matches;
    });
  }

  static const _failed = 'That photo couldn’t be read. Try another one.';

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(cardPhotoReaderProvider).isSupported;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan card')),
      body: PageBody(
        child: !supported
            ? const PageMessage(
                'Scanning works in the iOS and Android apps. Go back to '
                'search by name.',
              )
            : _busy
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _message,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in _matches)
                    CardTile(
                      entry: entry,
                      // Pushed, so going back returns to these matches.
                      onTap: () => context.push(cardPath(entry.card.id)),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => _scan(PhotoSource.camera),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('Take photo'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _scan(PhotoSource.library),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Choose photo'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
