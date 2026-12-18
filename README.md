# Card Price App

Identifies a baseball card from a photo and shows its current prices. See [SPEC.md](SPEC.md).

- `lib/models/`: Dart data model, mirroring the database rows
- `supabase/migrations/`: Postgres schema and row-level security

Run with `flutter run`; test with `flutter test`.

Accounts and collections are stored in Supabase; the project is set in `lib/config.dart`. To set up a new project, run each file in `supabase/migrations/` in order in its SQL editor.

Building for iOS needs a text recognition model. Run this once after cloning:

    ios/download_ocr_model.sh

To install on an iPhone, put your Apple team ID in `ios/Flutter/Signing.xcconfig`, which git ignores:

    DEVELOPMENT_TEAM = YOUR_TEAM_ID

Then run `flutter run --release` from this folder.
