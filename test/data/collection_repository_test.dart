import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sluggr/data/collection_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('asks for collections from A to Z', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    late Uri asked;
    server.listen((request) {
      asked = request.uri;
      request.response
        ..headers.contentType = ContentType.json
        ..write('[]')
        ..close();
    });
    final client = SupabaseClient(
      'http://${server.address.host}:${server.port}',
      'key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);

    await SupabaseCollectionRepository(client).collections();
    expect(asked.queryParameters['order'], startsWith('name.asc'));
  });
}
