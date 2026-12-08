# Pedidos em Campo

Offline-first Flutter app for field sales reps to view, create and edit orders
without a connection, syncing automatically when the network comes back.

The interface is in Portuguese by default and has an English version. The
language is switched from the user menu and is remembered on the device. It
follows the system light or dark mode.

<p>
  <img src="docs/demo.gif" width="30%" alt="Demo: create an order offline, reconnect, resolve a conflict">
</p>

The clip is sped up 4x. It creates an order offline, edits another, changes that
one on the server, reconnects and resolves the conflict.

<p>
  <img src="docs/screenshots/orders.png" width="19%" alt="Order list">
  <img src="docs/screenshots/order-detail.png" width="19%" alt="Order detail">
  <img src="docs/screenshots/new-order.png" width="19%" alt="New order form">
  <img src="docs/screenshots/offline-pending.png" width="19%" alt="Offline with a pending order">
  <img src="docs/screenshots/conflict-resolution.png" width="19%" alt="Conflict resolution">
</p>

More: [conflict notice](docs/screenshots/conflict-notice.png),
[user menu](docs/screenshots/user-menu.png),
[English list](docs/screenshots/orders-en.png),
[dark theme](docs/screenshots/orders-dark.png).

## Requirements

Where each requirement of the challenge lives in the code and in the tests.

| | Requirement | Code | Tests |
|---|---|---|---|
| R1 | Login, token and API key in secure storage | [credential_store.dart](lib/core/storage/credential_store.dart), [auth_repository.dart](lib/features/auth/data/auth_repository.dart) | [auth_repository_test.dart](test/features/auth/auth_repository_test.dart) |
| R2 | Expired token goes back to the login, nothing local is lost | [api_client.dart](lib/core/network/api_client.dart), [auth_notifier.dart](lib/features/auth/presentation/auth_notifier.dart) | [auth_notifier_test.dart](test/features/auth/auth_notifier_test.dart), [api_client_test.dart](test/core/network/api_client_test.dart) |
| R3 | Paginated list with loading, error and empty states | [orders_list_notifier.dart](lib/features/orders/presentation/orders_list_notifier.dart), [orders_screen.dart](lib/features/orders/presentation/orders_screen.dart) | [orders_list_notifier_test.dart](test/features/orders/orders_list_notifier_test.dart), [orders_screen_test.dart](test/features/orders/orders_screen_test.dart) |
| R4 | Create, edit and change the status of an order | [order_form_screen.dart](lib/features/orders/presentation/order_form_screen.dart), [order_detail_screen.dart](lib/features/orders/presentation/order_detail_screen.dart) | [order_form_screen_test.dart](test/features/orders/order_form_screen_test.dart), [order_detail_screen_test.dart](test/features/orders/order_detail_screen_test.dart) |
| R5 | Works offline, the list comes from SQLite | [orders_repository.dart](lib/features/orders/data/orders_repository.dart), [database/](lib/core/database) | [orders_repository_test.dart](test/features/orders/orders_repository_test.dart) |
| R6 | Sync queue drained when the connection returns | [sync_engine.dart](lib/core/sync/sync_engine.dart), [sync_engine_provider.dart](lib/features/orders/data/sync_engine_provider.dart), [order_sync_queue.dart](lib/features/orders/data/order_sync_queue.dart), [sent_create_finder.dart](lib/features/orders/data/sent_create_finder.dart) | [sync_engine_test.dart](test/core/sync/sync_engine_test.dart), [sync_engine_provider_test.dart](test/features/orders/sync_engine_provider_test.dart), [orders_repository_test.dart](test/features/orders/orders_repository_test.dart) |
| R7 | Synced, pending or conflict on each order | [sync_status_badge.dart](lib/features/orders/presentation/sync_status_badge.dart) | [orders_screen_test.dart](test/features/orders/orders_screen_test.dart) |
| R8 | 409: keep mine or use the server version | [conflict_screen.dart](lib/features/orders/presentation/conflict_screen.dart), [conflict_resolver.dart](lib/features/orders/data/conflict_resolver.dart), [order_conflict.dart](lib/features/orders/domain/order_conflict.dart) | [conflict_screen_test.dart](test/features/orders/conflict_screen_test.dart), [orders_repository_test.dart](test/features/orders/orders_repository_test.dart) |
| R9 | Riverpod for state and dependency injection | `Notifier` classes and providers with `riverpod_generator`, overridden in the tests | |
| R10 | Two migration versions | [app_database.dart](lib/core/database/app_database.dart), [drift_schemas/](drift_schemas) | [migration_test.dart](test/core/database/migration_test.dart) |
| R11 | Unit tests for a Notifier and a Repository | | [orders_list_notifier_test.dart](test/features/orders/orders_list_notifier_test.dart), [auth_notifier_test.dart](test/features/auth/auth_notifier_test.dart), [orders_repository_test.dart](test/features/orders/orders_repository_test.dart), [catalog_repository_test.dart](test/features/catalog/catalog_repository_test.dart) |
| R12 | README with how to run, architecture and trade-offs | This file and [docs/decisions.md](docs/decisions.md) | |

## Running

Requires the Flutter SDK. The API key is read at build time from `env.json`,
which is not versioned.

```sh
cp env.example.json env.json   # then put your key in it
flutter pub get
flutter run --dart-define-from-file=env.json
```

The key is stored in the secure storage on first launch. After that the stored
one wins, so a key changed inside the app survives restarts. Release builds
work the same way:

```sh
flutter build apk --release --dart-define-from-file=env.json
```

The challenge key expires 5 days after it is issued. When the server rejects
it, the app opens the API key screen with that explanation, and the seed script
stops with a message about the key. Generate a new key with
`POST /api/v1/candidate/key`, paste it into the app's API key screen and, for
the seed script, put it in `env.json` too. The demo above shows the whole flow,
so the behaviour can be checked without a valid key.

### Test data

The API has no sign-up. Users, customers and products are created by a script
that reads the key from `env.json`:

```sh
dart run tool/seed.dart --dry-run   # prints what it would create, sends nothing
dart run tool/seed.dart
```

It creates an admin (`admin@example.com`) and a seller (`seller@example.com`),
both with the password `FieldOrders1`, plus 6 customers and 8 products (one
inactive). It lists what already exists first, so running it again creates
nothing. It never retries: the first unexpected response stops the run.

### Screenshots and demo

The images and the clip above come from a script that drives the app on a
connected Android phone, so they can be regenerated after any visual change:

```sh
dart run tool/capture.dart
```

It builds and installs the release APK, wipes the app data, creates a few
orders on the server, and then walks through the screens by reading the
accessibility tree: it logs in, switches language and theme, creates an order
in airplane mode, edits another, changes that one on the server, reconnects and
resolves the conflict. The orders it created are deleted at the end. It needs
`adb`, `ffmpeg` and the Flutter SDK on the PATH, a valid `env.json` and USB
debugging on. Turn on Do Not Disturb first, so no notification lands on a
capture. `dart run tool/capture.dart --help` lists the options, and
`dart run tool/capture.dart dump` prints what the script sees on the screen.

### Tests

```sh
flutter analyze
flutter test
```

The suite covers the repositories against an in-memory database and a mocked
API, the sync engine, the notifiers, the v1 to v2 migration, the seed script,
the reader of the screen the capture script relies on and the screens that carry logic (list and its search, form, detail, conflict,
user menu), plus the contrast of the colors in both themes.
The same two commands run on every push to `master` and on every pull request,
in [.github/workflows/ci.yml](.github/workflows/ci.yml).

## How it works

The screens read only from the local SQLite database. The network never feeds
a screen directly: it writes into the database, and the screens react to it.
That is what makes the offline case the normal case instead of a fallback.

```
lib/
  core/
    network/    dio client, headers interceptor, typed API errors
    database/   drift tables, converters, migrations
    storage/    token, user and API key in the secure storage
    sync/       sync engine and retry delay
    theme/ l10n/ widgets/
  features/
    auth/       API key, login, session state, user menu
    catalog/    customers and products cached for offline orders
    orders/     list, detail, form, conflict; repository, sync queue and
                conflict resolver over a shared store
  l10n/         ARB files (pt, en) and generated localizations
```

Each feature is split in `data`, `domain` and `presentation`. State and
dependency injection use Riverpod with code generation.

### Local database

- `orders` holds a `local_id` generated by the app, a `server_uuid` that stays
  empty until the first sync, the server `version`, a `sync_status`
  (`synced`, `pending`, `conflict`) and the last server copy for the conflict
  screen.
- `order_items`, `customers` and `products` are the rest of what an order
  needs. The catalog is cached so an order can be built offline.
- `sync_queue` is an outbox: one row per operation (create, update, status)
  with its JSON payload, attempt count, next attempt time and last error.

Schema version 1 has the tables above. Version 2 adds the server snapshot and
the last sync error to `orders`, plus an index on `sync_queue(order_local_id)`.
The migration is tested from the dumped v1 schema.

### Writing without a connection

Saving an order writes the order and its queue row in the same transaction, so
a crash cannot leave one without the other. Editing an order whose `create` has
not been sent yet only rewrites that `create` payload, so the server gets a
single request with the final content.

### Sync

The engine runs when the network comes back, when the app returns to the
foreground, after every local write and on pull-to-refresh. Only one run is
active at a time; a trigger during a run makes it go around once more.

- The queue is ordered per order, not globally. A conflict on one order does not
  block the others.
- Network failures and 5xx responses are retried with exponential backoff
  (2 s, 4 s, 8 s, up to 5 minutes). A 429 waits for `Retry-After`. When the
  network is reported back, the backoff is dropped, because it was caused by
  the connection and not by the server.
- A 401 stops the queue and sends the user to the login. Nothing local is
  deleted, and the queue resumes after signing in.
- A 422 keeps the server message on the operation so it can be shown.
- A 409 marks only that order as conflict.

Connectivity alone is not trusted: `connectivity_plus` says there is a network,
not that there is internet, so a failed request counts as being offline too.

### Conflicts

On a 409 the app fetches the server order and keeps it as a snapshot. The
conflict screen puts both versions side by side and highlights what differs.

- Keep mine sends the local change again with the server `version`.
- Use the server version replaces the local order with the snapshot and drops
  its queued operations.

If the server order is no longer a draft, keeping the local change would be
refused, so only the server version is offered, with the reason. The same path
handles an order that was deleted on the server and an invoicing attempt by a
non-admin user.

## Decisions and trade-offs

Longer notes with the alternatives are in [docs/decisions.md](docs/decisions.md).

- **drift over sqflite.** Typed queries, migrations that can be tested and an
  in-memory database for the tests. The cost is code generation.
- **The database is the only source for the UI.** One path to render and one to
  test. The cost is that a write must land in the database before anything
  shows it, even when the server is one tap away.
- **Queue per order.** A global FIFO would let one bad order freeze the whole
  device. The cost is that operations of different orders can reach the server
  in a different order than they were made, which is fine because they do not
  depend on each other.
- **Total is an estimate offline.** The prices come from the cached catalog on
  the device. After the sync the total returned by the server replaces it, and
  the form says so.
- **Seed script instead of admin screens.** Users, customers and products are
  not something a seller creates in the field, and the API offers no sign-up.
- **API key in `env.json`.** It stays out of Git, and `env.example.json` shows
  the shape. A key typed or changed in the app goes to the secure storage.
- **Token without refresh.** The token lasts six hours and the API has no
  refresh. When it expires the user logs in again and loses nothing.
- **Status flow.** Draft goes to sent, sent goes to invoiced, and only an admin
  can invoice. A sent order can no longer be edited, which is what the API
  enforces; the app explains it instead of failing at sync time.
- **Orders cannot be deleted.** R4 asks for create, edit and status change, so
  deleting is left out. The queue already has a place for it.
- **Search runs on the device.** The box above the list filters the orders
  already saved locally by customer name, so it works offline and costs no
  request. An order that was never fetched cannot be found; the empty result
  says "on this device" for that reason. SQLite folds the case of ASCII letters
  only, so `ç` and `Ç` are different characters.
- **One user per device at a time.** Signing out keeps the local data, so a
  different user cannot sign in while the previous one still has orders to
  send or in conflict; the login says whose they are. When nothing is waiting,
  the previous user's orders are removed, since the API lists only a seller's
  own orders and they would otherwise stay on screen.
- **Status never relies on color alone.** The order status and the sync status
  each carry a word, and the sync status an icon too.

## Known limits

- **A create can be duplicated in a narrow case.** The API has no idempotency
  key. If a `POST /orders` reaches the server and the answer is lost, resending
  would create a second order. The queue row is marked as "sending" before the
  request; on the next attempt the app first looks for an order from the same
  customer with the same notes and items, created around or after the local
  one (with 10 minutes of clock tolerance), and links it instead of posting
  again. Two identical orders made at nearly the
  same time by the same seller would still be mistaken for each other.
- **Sync stops while the app is closed.** It runs in the foreground only, with
  no background task.

## With more time

- Background sync with WorkManager and BGTaskScheduler.
- Delete orders offline, through the queue.
- A screen that shows the queue and the last error of each operation.
- Integration tests on a device for the offline flow end to end.
