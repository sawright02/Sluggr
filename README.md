# Sluggr

Looks up a baseball or football card, by name or from a photo, and shows its current prices. Runs on iPhone, Android and the web, at [app.sluggr.app](https://app.sluggr.app), where only looking up by name works. See [SPEC.md](SPEC.md).

- `lib/models/`: Dart data model, mirroring the database rows
- `lib/theme.dart`: colors, text and button styles, light and dark; the app follows the device's setting unless the user picks one
- `assets/icon/`: the app icon's artwork. The iPhone, Android and web icons are resized copies of it
- `supabase/migrations/`: Postgres schema and row-level security

Run with `flutter run`; test with `flutter test`.

Accounts, collections and the card catalog are stored in Supabase; the project is set in `lib/config.dart`. To set up a new project, run each file in `supabase/migrations/` in order in its SQL editor, after deploying the Edge Functions below. The `daily_prices` migration contains the project's address, so change it there too.

Emailed links (account confirmation and password reset) need two settings under Authentication → URL Configuration. **Site URL** is where they lead: `https://app.sluggr.app`. **Redirect URLs** lists every address the web app runs at, each followed by `/**`: that one, and `http://localhost:8123` for running it locally with `flutter run -d web-server --web-port 8123`. On iPhone and Android, these links open the website, since they can't open the app yet.

Those emails are sent through [Resend](https://resend.com) from `mail.sluggr.app`, because Supabase's own sender only reaches the project's team. It is set under Authentication → Notifications → Email → SMTP Settings, with a Resend API key as the password. The domain's DNS records are in Cloudflare.

Building for iOS needs a text recognition model. Run this once after cloning:

    ios/download_ocr_model.sh

To install on an iPhone, put your Apple team ID in `ios/Flutter/Signing.xcconfig`, which git ignores:

    DEVELOPMENT_TEAM = YOUR_TEAM_ID

Then run `flutter run --release` from this folder.

## Website

The web version is a Cloudflare Pages project named `sluggr`. Pushing to GitHub doesn't publish it. To publish, after `npx wrangler login` once:

    flutter build web --release
    npx wrangler pages deploy build/web --project-name sluggr --branch main

Scanning a card isn't available there, because the text recognition it uses has no web version.

## Deleting accounts

People delete their own account from the account menu in My collections, after entering their password. The `delete-account` Edge Function does it, since the app itself isn't allowed to; the database then deletes their collections too. It needs no secrets of its own.

    supabase functions deploy delete-account --project-ref pjfhlewmqoceozzqnobl --use-api

## eBay and sold prices

Three Edge Functions in `supabase/functions/` call eBay's Browse API, sharing the code in `_shared/`. The first two need a signed-in user, to protect eBay's daily call limit.

- **`card-search`** builds the card catalog. A query not searched in the last week is looked up on eBay; grades such as "PSA 10" are left out. The function gets up to 200 listings in one call, then reads the item specifics of the top 20 (player, year, set, card number and parallel) and the titles of the rest. Every listing that clearly names one card counts, and the cards named most come first. A broad query, such as a player's name alone, is also searched within the five sets listed most. Cards already in the catalog that fit are added to the results. If nothing fits every word, it returns near misses and says so. It remembers the query and the cards found on eBay in `catalog_searches`, so searching it again within a week doesn't call eBay, or within a day if it found fewer than 10 cards; a query with no exact match isn't remembered. Each new query costs up to 27 eBay calls out of 5,000 a day.
- **`ebay-listings`** returns a catalog card's current Buy It Now listings. It only keeps listings whose title names the card's year, set and number. It also saves the median price at each grade to `asking_prices`, one row a day, and a link to a photo of the card from one of the listings, replaced once that listing ends.
- **`daily-prices`** does the same for every card in a collection that has no price saved yet that day, and for any card with no photo, up to 500 cards, at one eBay call each. The database calls it at 10:17 UTC, on the schedule set in the `daily_prices` migration, with a password that the migration generates and keeps in the database's vault.

They need two secrets, set under Edge Functions → Secrets in the Supabase dashboard: `EBAY_CLIENT_ID` and `EBAY_CLIENT_SECRET`, from a Production keyset at developer.ebay.com.

Deploy them with the Supabase CLI (`brew install supabase/tap/supabase`, then `supabase login`):

    supabase functions deploy card-search ebay-listings --project-ref pjfhlewmqoceozzqnobl --use-api
    supabase functions deploy daily-prices --project-ref pjfhlewmqoceozzqnobl --use-api --no-verify-jwt

`daily-prices` is deployed separately because its caller isn't a signed-in user; it checks the password instead.

### Sold prices

**`sold-prices`** saves what each card in a collection typically sold for, at the grades owned, to `sold_prices`, one row a day. It searches [The Card API](https://www.thecardapi.com) once per card and grade for sales in the last 90 days, or from the 90 before that if there are none, keeps those whose title names exactly that card and whose price is confirmed, and takes the middle price of the newest 25. Only that price is saved, never the sales. The database calls it at 10:37 UTC, on the schedule set in the `sold_prices` migration, with the same password as `daily-prices`; it prices up to 45 cards, or as many as it can start in 65 seconds.

It needs the `CARD_API_KEY` secret. The Card API's free plan doesn't allow saving prices, so the function checks the plan first and saves nothing on the free one.

    supabase functions deploy sold-prices --project-ref pjfhlewmqoceozzqnobl --use-api --no-verify-jwt

Test the functions' logic with `node --test supabase/functions/`.

Anyone may read the catalog, but only these functions add to it. Scanning a photo matches against cards already in the catalog. If none fit, or the user says none is right, the app picks out the player, year, brand and card number from the photo's text and tries up to two searches with them (signed-in users only). Only those words are sent, never the photo. The app's tests use the sample cards in `lib/data/mock_card_catalog.dart`.

The app goes by a card's typical sold price if it has one from the last two weeks at that grade, and otherwise by its typical asking price, and says which. Cards in a collection get an asking price saved every day they have matching listings; other cards only on days someone opens them. A new card gets its first sold price at the next daily run.
