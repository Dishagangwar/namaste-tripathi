# Namaste Tripathi

A Flutter rebuild of the city super-app from the reference recording — food
delivery, hotel booking, real estate, bike taxi and a service-provider
directory, all behind one OTP sign-in.

**Supabase** is the only backend: catalogue, sign-in and everything the user
saves. There is no demo mode and no bundled sample data in the app. A build
without a key shows a setup error, and a server that cannot be reached shows a
retry screen.

## Running it

```bash
flutter pub get
flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=<your key>
```

The key is required. Tested on
Flutter 3.47 / Dart 3.13. iOS, Android and web targets are generated.

## Supabase

Project: `https://cwfozayeingrqomplcgg.supabase.co`
(set in `lib/core/supabase_config.dart`, overridable with
`--dart-define=SUPABASE_URL=`).

### 1. The key

The publishable (anon) key is **not** committed. Pass it at build time:

| Where | How |
| --- | --- |
| CLI | `flutter run --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_...` |
| VS Code | `.vscode/launch.json` -> `toolArgs` (a template is checked in) |
| Android Studio | Run > Edit Configurations > Additional run args |
| CI | read it from a secret and pass the same flag |

`SUPABASE_ANON_KEY` is accepted too, for a project still on a legacy anon JWT.
Find the key under Project Settings > API Keys. Never put the **service role**
key in the app -- it bypasses row level security.

### 2. The schema

`supabase/migrations/` holds the schema and `supabase/seed.sql` the catalogue.
Either paste both into the dashboard SQL editor (migration first), or use the
CLI:

```bash
supabase link --project-ref cwfozayeingrqomplcgg
supabase db push
psql "$(supabase db url)" -f supabase/seed.sql
```

The seed upserts on every primary key, so it is safe to re-run after editing.

### 3. Phone sign-in

The OTP screens call `signInWithOtp` / `verifyOTP`, which needs an SMS
provider under Authentication > Providers > Phone. Until one is attached:

- **hosted** -- add the number under Authentication > Users as a test phone
  with a fixed code; or
- **local** -- `supabase start` picks up `[auth.sms.test_otp]` in
  `supabase/config.toml` (`+91 99999 99999` / `123456`).

### Server functions

| Function | What it does |
| --- | --- |
| `places-search` | Nearby restaurants and hotels from Google Places |
| `route-estimate` | Road distance and trip time for bike taxi fares |

Both need a Google key held as a secret, and do nothing until it is set and
they are deployed. See [docs/google-places-setup.md](docs/google-places-setup.md).

### What lives where

| Table | Read by | Written by |
| --- | --- | --- |
| `restaurants`, `menu_items`, `coupons`, `hotels`, `offers` | everyone | dashboard only |
| `properties` | everyone (published ones) | owners, who can post and delete their own |
| `property_contacts` | signed-in users | the listing's owner |
| `provider_businesses`, `provider_services` | everyone (online businesses), and their owner | the owning provider |
| `provider_jobs` | the provider and the customer on it | customers raise requests, the provider moves them on |
| `profiles`, `bookings`, `favourites`, `orders`, `rides` | the signed-in user | the signed-in user |

Listing photos are in the public `property-photos` Storage bucket, where each
user can only write inside their own folder. The seeded sample properties and
professionals are hidden (`published = false`).

Everything is protected by row level security. Order totals, ride fares and
job prices are set by database triggers, not taken from the app. A trigger on
`auth.users` creates the profile row at sign-up.

Icons and brand colours cannot travel over the wire, so Supabase stores short
names (`electrical_services`) and hex strings (`#0B4EA2`), which
`lib/data/icon_registry.dart` and `lib/data/remote/mappers.dart` resolve. An
unknown name degrades to a neutral icon instead of crashing a detail screen.

## What is built

**Onboarding & auth**
- Auto-advancing photo carousel (Bike Services / Home Services / Food Delivery)
- Continue with OTP, Continue with Google
- Mobile number entry with a country-code picker
- Six-box OTP screen with a live resend countdown and paste support
- Role picker: *I am a User* / *I am a Service Provider*

**Home**
- Location switcher, notification bell, blue hero card with search
- Category grid (Food Delivery, Hotel Booking, Real Estate, Bike Taxi) plus the
  wide Service Providers tile
- Top Restaurants, Top Hotels, a rental strip and Top Properties for Sale
- Five-tab bottom bar: Home, Services, Bookings, Offers, Profile

**Food delivery**
- A *Nearby* tab of real restaurants (Hotels has one too), for discovery only
- Restaurant list with cuisine filters, search and a top-rated sort
- Restaurant detail: hero image, floating info card, coupons, pinned category
  chips, popular/recommended sections, the floating Menu button
- Add-to-cart steppers and the sticky cart bar
- Cart: line items, suggestions, coupon apply/remove, live bill breakdown,
  partner instructions
- Payment method picker, then an order-confirmation screen. Orders need a
  chosen delivery address, and nothing reports kitchen or courier progress yet
- Its own Explore / Orders / Saved / Profile bar, as in the video

**Hotels**
- Hotel list with category filters and amenity chips
- Hotel detail: gallery header, description, a real date-range picker that
  recalculates nights, fees and the total
- Guest information form with validation and guest steppers
- Confirmation screen; the booking lands in My Bookings

**Real estate**
- Its own shell with Explore / Favorites / Schedule / Profile
- Owners list a property with photos; buyers call them from the listing
- Property cards with beds, baths, area and a working favourite toggle
- Property detail with a swipeable gallery and stat row
- Schedule Visit: month-navigable calendar that blocks past days and times,
  morning/afternoon/evening slots, confirmation dialog, and the visit is added
  to My Bookings

**Service providers**
- Directory of providers who signed up in the app, with trade filters and search
- Partner page with their services and prices, a request form, and
  *My requests* to follow each one
- Provider side: jobs, services and profile are shown at once and then saved;
  if a save is refused the change is undone and a message says so

**Bike taxi**
- Pickup row, destination entry with recent destinations
- Fares per ride type priced from the real road distance, and a
  searching-for-a-ride sheet (there is no driver side yet)

**Bookings, Offers, Profile**
- Bookings with status badges, an empty state and pull to refresh
- Offer cards with copy-to-clipboard codes
- Profile with stats, grouped settings and log out

## Layout

```
assets/
  images/      59 bundled photos, referenced by lib/data/images.dart
lib/
  core/        theme tokens, shared widgets, app state, Supabase config
  data/        models, repository interfaces, photo catalogue, icon registry
    remote/      Supabase client, repositories, row mappers
test/
  support/     fake server and sample data, used by tests only
supabase/
  migrations/  schema, RLS policies, sign-up trigger
  seed.sql     the catalogue as SQL
  features/
    auth/        onboarding, phone, OTP, role
    shell/       five-tab shell, services hub, global search
    home/        home screen
    food/        list, detail, cart, payment, order success, side tabs
    hotels/      list, detail, booking details, confirmation
    realestate/  shell, property detail, schedule visit
    providers/   list, partner detail
    biketaxi/    ride booking
    bookings/ offers/ profile/
```

State is `flutter_bloc`. Screens read the catalogue through `CatalogBloc`, so
the database is the source of truth.

## Notes

- Photos are bundled under `assets/images/` and catalogued in
  `lib/data/images.dart`, so the app renders identically offline and on first
  launch. To swap artwork, drop a replacement over the file of the same name --
  no screen code changes. `AppImage` still accepts an `http` URL if you ever
  want a remote image, and falls back to a branded gradient placeholder rather
  than a broken box. `test/assets_test.dart` fails the build if a catalogue
  entry points at a file that is not there, or if a bundled image goes unused.
- The photos come from Unsplash, under the Unsplash License. They are
  placeholders for a demo -- swap them for licensed artwork before shipping.
- Prices use `rupees()` in `lib/core/theme.dart`, which applies Indian digit
  grouping (1,20,000 rather than 120,000).
- The cart does real coupon maths against the minimum-order rule, so totals
  differ slightly from the fixed numbers shown in the recording.
- Supabase failures are logged. A failed catalogue or config load shows a
  retry screen. `test/supabase_mapping_test.dart` pins the row mapping; `test/supabase_seed_test.dart` fails the build
  if the seed points at a missing asset, an unregistered icon, or a table no
  migration creates.
- Images are still bundled assets, and the seed stores those same asset paths.
  Move them to a Storage bucket by replacing the paths with public URLs --
  `AppImage` already handles `http`.
