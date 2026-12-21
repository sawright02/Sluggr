import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/card_catalog.dart';
import '../data/card_photo_reader.dart';
import '../data/photo_query.dart';
import '../data/providers.dart';
import '../router.dart';
import '../theme.dart';
import 'app_scaffold.dart';
import 'card_tile.dart';
import 'page_body.dart';
import 'tile_grid.dart';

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
  bool _searching = false;
  String _message = _intro;

  /// The last photo's text, while eBay is still worth searching for it.
  String? _unsearched;
  List<CatalogEntry> _matches = const [];

  Future<void> _scan(PhotoSource source) async {
    setState(() => _busy = true);
    var message = _message;
    var matches = _matches;
    var unsearched = _unsearched;
    try {
      final text = await ref.read(cardPhotoReaderProvider).read(source);
      // Null means the user backed out, so leave things as they were.
      if (text != null) {
        matches = await ref.read(cardCatalogProvider).identify(text);
        unsearched = photoQueries(text).isEmpty ? null : text;
        message = matches.isNotEmpty
            ? 'Which card is it?'
            : text.trim().isEmpty
            ? 'No text found in that photo. Try again closer up, or try the '
                  'other side of the card.'
            : _noMatch;
      }
    } on PlatformException catch (error) {
      matches = const [];
      unsearched = null;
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
      unsearched = null;
      message = _failed;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = message;
      _matches = matches;
      _unsearched = unsearched;
    });
    // Nobody has searched for this card yet, so look for it on eBay.
    if (matches.isEmpty && unsearched != null && !_mustSignIn) {
      await _searchEbay();
    }
  }

  bool get _mustSignIn =>
      ref.read(cardCatalogProvider).searchNeedsSignIn &&
      ref.read(currentUserProvider) == null;

  /// Looks on eBay for cards other than those already shown.
  Future<void> _searchEbay() async {
    final text = _unsearched;
    if (text == null) return;
    setState(() => _busy = _searching = true);
    var message = _message;
    var matches = _matches;
    String? unsearched;
    try {
      final result = await searchFromPhoto(
        ref.read(cardCatalogProvider),
        text,
        except: {for (final entry in matches) entry.card.id},
      );
      if (result != null && result.matches.isNotEmpty) {
        matches = result.matches;
        message = 'Which card is it?';
      } else if (result != null) {
        message = matches.isEmpty
            ? '$_noMatch\n\nSearched eBay for “${result.query}”.'
            : 'No other cards found on eBay for “${result.query}”.';
      }
    } on Exception {
      message = 'eBay search isn’t working right now. Try again shortly.';
      unsearched = text;
    }
    if (!mounted) return;
    setState(() {
      _busy = _searching = false;
      _message = message;
      _matches = matches;
      _unsearched = unsearched;
    });
  }

  static const _noMatch =
      'No matching card found. Try the other side of the card, or search by '
      'name.';

  static const _failed = 'That photo couldn’t be read. Try another one.';

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(cardPhotoReaderProvider).isSupported;
    ref.watch(currentUserProvider); // Signing in changes the eBay button.
    final text = Theme.of(context).textTheme;
    return AppScaffold(
      tab: AppTab.scan,
      appBar: const PageTitleBar('Scan a card'),
      body: PageBody(
        child: !supported
            ? const PageMessage(
                'Scanning works in the iOS and Android apps. Here, search by '
                'name instead.',
              )
            : _busy
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    if (_searching) ...[
                      const SizedBox(height: 16),
                      const Text('Searching eBay listings…'),
                    ],
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: TileGrid(
                      header: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_matches.isEmpty) const _CardOutline(),
                            Text(
                              _message,
                              style: _matches.isEmpty
                                  ? text.bodyLarge
                                  : text.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      itemCount: _matches.length,
                      itemBuilder: (context, index, width) => CardTile(
                        entry: _matches[index],
                        width: width,
                        // Pushed, so going back returns to these matches.
                        onTap: () =>
                            context.push(cardPath(_matches[index].card.id)),
                      ),
                      footer: _unsearched == null
                          ? null
                          : _mustSignIn
                          ? OutlinedButton(
                              onPressed: () =>
                                  context.push(signInPath(from: '/scan')),
                              child: const Text('Sign in to search eBay'),
                            )
                          : OutlinedButton.icon(
                              onPressed: _searchEbay,
                              icon: const Icon(Icons.search),
                              label: Text(
                                _matches.isEmpty
                                    ? 'Search eBay'
                                    : 'None of these? Search eBay',
                              ),
                            ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Row(
                      spacing: 10,
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _scan(PhotoSource.camera),
                            child: const Text('Take photo'),
                          ),
                        ),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _scan(PhotoSource.library),
                            child: const Text('Choose photo'),
                          ),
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

/// Where a card's photo will go.
class _CardOutline extends StatelessWidget {
  const _CardOutline();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.symmetric(vertical: 24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: cardTint(context, 'scan'),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Container(
        width: 120,
        height: 168,
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          Icons.photo_camera_outlined,
          size: 40,
          color: colors.primary,
        ),
      ),
    );
  }
}
