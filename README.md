# Card Price App

Identifies a baseball card from a photo and shows its current prices. See [SPEC.md](SPEC.md).

- `lib/models/`: Dart data model, mirroring the database rows
- `supabase/migrations/`: Postgres schema and row-level security

Run with `flutter run`; test with `flutter test`.

Building for iOS needs a text recognition model. Run this once after cloning:

    ios/download_ocr_model.sh
