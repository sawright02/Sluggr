# Sluggr

Identifies a baseball card from a photo and shows its current prices. See [SPEC.md](SPEC.md).

- `lib/models/`: Dart data model, mirroring the database rows
- `supabase/migrations/`: Postgres schema and row-level security

Run with `flutter run`; test with `flutter test`.

Accounts, collections and the card catalog are stored in Supabase; the project is set in `lib/config.dart`. To set up a new project, run each file in `supabase/migrations/` in order in its SQL editor, then deploy the Edge Functions below.

Emailed links (account confirmation and password reset) need two settings under Authentication → URL Configuration. **Site URL** must be the app's address, and the same address must be listed under **Redirect URLs**, followed by `/**`. For the web app run locally with `flutter run -d web-server --web-port 8123`, both are `http://localhost:8123`. On iPhone and Android, these links can't open the app yet.

Building for iOS needs a text recognition model. Run this once after cloning:

    ios/download_ocr_model.sh

To install on an iPhone, put your Apple team ID in `ios/Flutter/Signing.xcconfig`, which git ignores:

    DEVELOPMENT_TEAM = YOUR_TEAM_ID

Then run `flutter run --release` from this folder.

## eBay

Two Edge Functions in `supabase/functions/` call eBay's Browse API, sharing the code in `_shared/`. Both need a signed-in user, to protect eBay's daily call limit.

- **`card-search`** builds the card catalog. A query not searched in the last week is looked up on eBay. The function reads the item specifics of the top 20 listings (player, year, set, card number and parallel) and saves each card at least two listings agree on. A broad query, such as a player's name alone, is also searched within the three sets listed most. Cards already in the catalog that fit are added to the results. It remembers the query and the cards found on eBay in `catalog_searches`, so searching it again within a week doesn't call eBay; a query that finds nothing isn't remembered. Each new query costs 21 eBay calls, or up to 54 if broad, out of 5,000 a day.
- **`ebay-listings`** returns a catalog card's current Buy It Now listings. It only keeps listings whose title names the card's year, set and number. It also saves the median price at each grade to `asking_prices`, one row a day.

Both need two secrets, set under Edge Functions → Secrets in the Supabase dashboard: `EBAY_CLIENT_ID` and `EBAY_CLIENT_SECRET`, from a Production keyset at developer.ebay.com.

Deploy them with the Supabase CLI (`brew install supabase/tap/supabase`, then `supabase login`):

    supabase functions deploy card-search ebay-listings --project-ref pjfhlewmqoceozzqnobl --use-api

Test their logic with `node --test supabase/functions/`.

Anyone may read the catalog, but only these functions add to it. Scanning a photo matches against cards already in the catalog, so a card nobody has searched for can't be identified yet. The app's tests use the sample cards in `lib/data/mock_card_catalog.dart`.

Prices in the app are these typical asking prices, not sales, since there is no free source of sold prices. A day is saved only if someone opens the card, or a collection holding it, that day.
