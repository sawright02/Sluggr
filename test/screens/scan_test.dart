import 'package:card_price_app/data/card_photo_reader.dart';
import 'package:card_price_app/data/providers.dart';
import 'package:card_price_app/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes.dart';

class _FakeReader implements CardPhotoReader {
  _FakeReader(this.onRead, {this.isSupported = true});

  Future<String?> Function(PhotoSource source) onRead;

  @override
  final bool isSupported;

  @override
  Future<String?> read(PhotoSource source) => onRead(source);
}

void main() {
  Future<void> openScan(WidgetTester tester, _FakeReader reader) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackend(),
          cardPhotoReaderProvider.overrideWithValue(reader),
        ],
        child: const CardPriceApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan card'));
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
    expect(find.text('Card prices'), findsOneWidget);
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

  testWidgets('no scan button where scanning is unsupported', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...fakeBackend(),
          cardPhotoReaderProvider.overrideWithValue(
            _FakeReader((_) async => null, isSupported: false),
          ),
        ],
        child: const CardPriceApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Scan card'), findsNothing);
  });
}
