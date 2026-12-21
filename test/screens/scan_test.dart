import 'package:sluggr/data/auth_service.dart';
import 'package:sluggr/data/card_catalog.dart';
import 'package:sluggr/data/card_photo_reader.dart';
import 'package:sluggr/data/mock_card_catalog.dart';
import 'package:sluggr/data/providers.dart';
import 'package:sluggr/data/sample_cards.dart';
import 'package:sluggr/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';

class _FakeReader implements CardPhotoReader {
  _FakeReader(this.onRead, {this.isSupported = true});

  Future<String?> Function(PhotoSource source) onRead;

  @override
  final bool isSupported;

  @override
  Future<String?> read(PhotoSource source) => onRead(source);
}

/// A live-style catalog: only [saved] cards can be identified, while
/// searching, which needs sign-in, finds every sample card.
class _EbayCatalog implements CardCatalog {
  _EbayCatalog({this.saved = const {}});

  static const _sample = MockCardCatalog();
  final Set<String> saved;
  final searches = <String>[];
  var broken = false;

  @override
  bool get searchNeedsSignIn => true;

  @override
  Future<List<CatalogEntry>> search(String query) async {
    searches.add(query);
    if (broken) throw Exception('eBay is down');
    return _sample.search(query);
  }

  @override
  Future<List<CatalogEntry>> identify(String photoText) async => [
    for (final entry in await _sample.identify(photoText))
      if (saved.contains(entry.card.id)) entry,
  ];

  @override
  Future<CatalogEntry?> find(String cardId) => _sample.find(cardId);
}

void main() {
  Future<void> openScan(
    WidgetTester tester,
    _FakeReader reader, {
    CardCatalog? catalog,
    AuthService? auth,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackend(catalog: catalog, auth: auth),
          cardPhotoReaderProvider.overrideWithValue(reader),
        ],
        child: const SluggrApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('scan, pick a match, and come back to the matches', (
    tester,
  ) async {
    final sources = <PhotoSource>[];
    final reader = _FakeReader((source) async {
      sources.add(source);
      return 'MIKE TROUT';
    });
    await openScan(tester, reader);

    await tap(tester, 'Take photo');
    expect(find.text('Which card is it?'), findsOneWidget);
    await tap(tester, '2011 Topps Update #US175 Gold');
    expect(find.text('Typical asking price'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('2011 Topps Update #US175 Gold'), findsOneWidget);

    // Backing out of a second photo keeps the matches.
    reader.onRead = (source) async {
      sources.add(source);
      return null;
    };
    await tap(tester, 'Choose photo');
    expect(find.text('2011 Topps Update #US175 Gold'), findsOneWidget);
    expect(sources, [PhotoSource.camera, PhotoSource.library]);
  });

  testWidgets('explains failures and allows another try', (tester) async {
    final reader = _FakeReader((_) async => '');
    await openScan(tester, reader);
    await tap(tester, 'Take photo');
    expect(find.textContaining('No text found'), findsOneWidget);

    reader.onRead = (_) async => 'SOMETHING ELSE';
    await tap(tester, 'Take photo');
    expect(find.textContaining('No matching card found'), findsOneWidget);

    reader.onRead = (_) async =>
        throw PlatformException(code: 'camera_access_denied');
    await tap(tester, 'Take photo');
    expect(find.textContaining('Camera access is off'), findsOneWidget);

    reader.onRead = (_) async => throw Exception('bad image');
    await tap(tester, 'Take photo');
    expect(find.textContaining('couldn’t be read'), findsOneWidget);
    expect(find.text('Choose photo'), findsOneWidget);
  });

  testWidgets('searches eBay for a card nobody has searched for', (
    tester,
  ) async {
    final catalog = _EbayCatalog();
    await openScan(
      tester,
      _FakeReader((_) async => 'YANKEES\nDEREK JETER'),
      catalog: catalog,
      auth: FakeAuthService(signedIn: FakeAuthService.user),
    );
    await tap(tester, 'Take photo');
    expect(catalog.searches, ['derek jeter']);
    expect(find.text('Which card is it?'), findsOneWidget);
    expect(find.text('1993 SP #279'), findsOneWidget);
    expect(find.textContaining('Search eBay'), findsNothing);
  });

  testWidgets('searches eBay when none of the saved cards is right', (
    tester,
  ) async {
    final catalog = _EbayCatalog(saved: {SampleCards.trout2011});
    await openScan(
      tester,
      _FakeReader((_) async => 'MIKE TROUT'),
      catalog: catalog,
      auth: FakeAuthService(signedIn: FakeAuthService.user),
    );
    await tap(tester, 'Take photo');
    expect(find.text('2011 Topps Update #US175'), findsOneWidget);
    expect(catalog.searches, isEmpty);

    // Shows only cards that weren't already ruled out.
    await tester.dragUntilVisible(
      find.text('None of these? Search eBay'),
      find.byType(ListView),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    await tap(tester, 'None of these? Search eBay');
    expect(find.text('2011 Topps Update #US175 Gold'), findsOneWidget);
    expect(find.text('2011 Topps Update #US175'), findsNothing);
  });

  testWidgets('says what it searched for, and retries after a failure', (
    tester,
  ) async {
    final catalog = _EbayCatalog()..broken = true;
    await openScan(
      tester,
      _FakeReader((_) async => 'MIKE PIAZZA'),
      catalog: catalog,
      auth: FakeAuthService(signedIn: FakeAuthService.user),
    );
    await tap(tester, 'Take photo');
    expect(find.textContaining('eBay search isn’t working'), findsOneWidget);

    catalog.broken = false;
    await tap(tester, 'Search eBay');
    expect(
      find.textContaining('Searched eBay for “mike piazza”.'),
      findsOneWidget,
    );
  });

  testWidgets('offers sign-in before searching eBay', (tester) async {
    final catalog = _EbayCatalog();
    await openScan(
      tester,
      _FakeReader((_) async => 'DEREK JETER'),
      catalog: catalog,
    );
    await tap(tester, 'Take photo');
    expect(catalog.searches, isEmpty);
    await tap(tester, 'Sign in to search eBay');
    expect(find.text('New here? Create an account'), findsOneWidget);
  });

  testWidgets('no scan button where scanning is unsupported', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackend(),
          cardPhotoReaderProvider.overrideWithValue(
            _FakeReader((_) async => null, isSupported: false),
          ),
        ],
        child: const SluggrApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Scan'), findsNothing);
  });
}
