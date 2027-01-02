import 'dart:async';

import 'package:sluggr/data/auth_service.dart';
import 'package:sluggr/data/card_catalog.dart';
import 'package:sluggr/data/collection_repository.dart';
import 'package:sluggr/data/mock_card_catalog.dart';
import 'package:sluggr/data/mock_pricing_provider.dart';
import 'package:sluggr/data/pricing_provider.dart';
import 'package:sluggr/data/providers.dart';
import 'package:sluggr/models/collection.dart';
import 'package:sluggr/models/grade.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// Stands in for Supabase sign-in. Accounts live in memory.
class FakeAuthService implements AuthService {
  FakeAuthService({AppUser? signedIn, this.confirmEmail = false})
    : _user = signedIn;

  static const user = AppUser(id: 'user-1', email: 'fan@example.com');

  /// Whether new accounts must be confirmed by email before signing in.
  final bool confirmEmail;

  final _passwords = <String, String>{};
  final _changes = StreamController<AppUser?>.broadcast();
  AppUser? _user;

  void _set(AppUser? user) {
    _user = user;
    _changes.add(user);
  }

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get userChanges => _changes.stream;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (_passwords[email] != password) {
      throw const AuthFailure('Invalid login credentials');
    }
    _set(AppUser(id: 'user-$email', email: email));
  }

  @override
  Future<SignUpResult> signUp({
    required String email,
    required String password,
  }) async {
    _passwords[email] = password;
    if (confirmEmail) return SignUpResult.confirmEmail;
    _set(AppUser(id: 'user-$email', email: email));
    return SignUpResult.signedIn;
  }

  @override
  Future<void> signOut() async => _set(null);

  /// Addresses sent a password reset link.
  final resetsSent = <String>[];
  final _recoveries = StreamController<void>.broadcast();

  @override
  Future<void> sendPasswordReset(String email) async => resetsSent.add(email);

  /// Acts as if [email] opened their reset link.
  void openResetLink(String email) {
    _set(AppUser(id: 'user-$email', email: email));
    _recoveries.add(null);
  }

  @override
  Stream<void> get passwordRecoveries => _recoveries.stream;

  @override
  Future<void> updatePassword(String password) async {
    final user = _user;
    if (user == null) throw const AuthFailure('Auth session missing!');
    _passwords[user.email] = password;
  }

  /// Makes deleting an account fail, as when offline.
  bool deletionBroken = false;

  @override
  Future<void> deleteAccount({required String password}) async {
    final email = _user!.email;
    if (_passwords[email] != password) {
      throw const AuthFailure('That password isn’t right.');
    }
    if (deletionBroken) throw const AuthFailure('Couldn’t reach the server.');
    _passwords.remove(email);
  }
}

/// Stands in for the collections tables. Ignores who is signed in.
class FakeCollectionRepository implements CollectionRepository {
  final _collections = <Collection>[];
  final _items = <CollectionItem>[];
  var _nextId = 1;

  /// Makes every call fail, as when offline.
  bool broken = false;

  String _id() => 'id-${_nextId++}';

  void _check() {
    if (broken) throw Exception('offline');
  }

  List<CollectionItem> get items => List.unmodifiable(_items);

  @override
  Future<List<CollectionContents>> collections() async {
    _check();
    return [
      for (final collection in [
        ..._collections,
      ]..sort((a, b) => a.name.compareTo(b.name)))
        CollectionContents(
          collection: collection,
          items: [
            for (final item in _items)
              if (item.collectionId == collection.id) item,
          ],
        ),
    ];
  }

  @override
  Future<Collection> createCollection(String name) async {
    _check();
    final collection = Collection(id: _id(), userId: 'user-1', name: name);
    _collections.add(collection);
    return collection;
  }

  @override
  Future<void> renameCollection(String collectionId, String name) async {
    _check();
    final index = _collections.indexWhere((c) => c.id == collectionId);
    _collections[index] = Collection(
      id: collectionId,
      userId: _collections[index].userId,
      name: name,
    );
  }

  @override
  Future<void> deleteCollection(String collectionId) async {
    _check();
    _collections.removeWhere((c) => c.id == collectionId);
    _items.removeWhere((i) => i.collectionId == collectionId);
  }

  @override
  Future<void> addCard({
    required String collectionId,
    required String cardId,
    required Grade grade,
    required int quantity,
  }) async {
    _check();
    final index = _items.indexWhere(
      (i) =>
          i.collectionId == collectionId &&
          i.cardId == cardId &&
          i.grade == grade,
    );
    if (index == -1) {
      _items.add(
        CollectionItem(
          id: _id(),
          collectionId: collectionId,
          cardId: cardId,
          grade: grade,
          quantity: quantity,
        ),
      );
    } else {
      await setQuantity(_items[index].id, _items[index].quantity + quantity);
    }
  }

  @override
  Future<void> setQuantity(String itemId, int quantity) async {
    _check();
    final index = _items.indexWhere((i) => i.id == itemId);
    final item = _items[index];
    _items[index] = CollectionItem(
      id: item.id,
      collectionId: item.collectionId,
      cardId: item.cardId,
      grade: item.grade,
      quantity: quantity,
    );
  }

  @override
  Future<void> removeItem(String itemId) async {
    _check();
    _items.removeWhere((i) => i.id == itemId);
  }
}

/// Replaces Supabase with in-memory fakes, and the catalog and prices with
/// sample data.
List<Override> fakeBackend({
  AuthService? auth,
  CollectionRepository? collections,
  PricingProvider? pricing,
  CardCatalog? catalog,
}) => [
  authServiceProvider.overrideWithValue(auth ?? FakeAuthService()),
  cardCatalogProvider.overrideWithValue(catalog ?? const MockCardCatalog()),
  collectionRepositoryProvider.overrideWithValue(
    collections ?? FakeCollectionRepository(),
  ),
  pricingProvider.overrideWithValue(pricing ?? const MockPricingProvider()),
];
