# Sluggr: Baseball Card Price App Spec (v1)

## Goal
A mobile and web app that identifies a baseball card from a photo and shows current prices: active eBay listings plus sold-price history by grade. Users have accounts and can save cards to collections with an estimated total value.

Personal project for now. Possible publishing and monetization later.

## Platforms
- iOS, Android, and web from a single Flutter codebase.
- Flutter web covers the logged-in experience (search, collection). It is weak for SEO. If public, searchable card pages are wanted later, add a separate lightweight site (e.g., Next.js) on the same backend.

## Scope
- v1 sports: baseball, and football since December 2026.
- Data model must be sport-agnostic so basketball and others can be added later as catalog data, not new code.
- Graded cards in v1: grade is part of a card's identity (card + grade = price). The user picks the grade manually (Raw, PSA 9, PSA 10, etc.).
- v1.1: OCR the slab label and verify it against PSA's cert lookup.

## Core Features (v1)
1. Scan a card with the camera (photo upload on web) and identify it.
2. Manual search as a fallback, and to correct a wrong match.
3. Price screen: active eBay listings plus sold-price history by grade.
4. Accounts: email, Google, and Apple sign-in.
5. Collections: add cards with grade and quantity, and see total estimated value.

## Architecture
- **Client:** Flutter, Riverpod (state), go_router (navigation), Google ML Kit (on-device OCR).
- **Backend:** Supabase (Postgres, auth, storage). Edge functions proxy all third-party APIs so keys never ship in the app.
- **Identification pipeline:**
  1. On-device OCR extracts player, year, set, and card number.
  2. Match against the card catalog.
  3. If confidence is low, show the top candidates for the user to pick.
  4. Fallback: card-recognition API (e.g., Ximilar) if OCR is not enough.
- **Pricing providers** sit behind a single interface so sources can be swapped or added without app changes:
  - eBay Browse API: active listings.
  - Licensed sold-price source: PriceCharting / SportsCardsPro is the likely start.

## Data Model
```
sport -> set -> card (player, year, number, variant) -> price_point (source, grade, price, date)
user -> collection -> collection_item (card, grade, quantity)
```

## Constraints and Notes
- eBay Browse API provides active listings only. Sold/completed data requires Marketplace Insights API approval or a licensed third-party provider. Scraping is off the table (fragile, violates most terms).
- Commercial use of eBay and price-data APIs needs the right license tiers. eBay Partner Network affiliate links are a natural revenue path. Neither blocks personal use.

## Open Decisions
1. **Card catalog source:** the hardest data problem. Options: a licensed catalog, building one from the price provider's data, or relying on eBay listing titles. Check what the PriceCharting API returns before committing.
2. **Backend:** Supabase (recommended; relational data fits cards and collections) vs. Firebase.

## Build Plan
1. Scaffold the Flutter project and Supabase schema (data model above).
2. Scan -> search -> price flow using mock data.
3. Accounts and collections.
4. Wire real APIs (needs eBay developer keys).
5. Graded-card slab OCR and cert verification (v1.1).
6. Web polish, and later a separate SEO site if wanted.
