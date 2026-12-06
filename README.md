# Pedidos em Campo

Offline-first Flutter app for field sales reps to view, create and edit orders
without a connection, syncing automatically when the network comes back.

## Running

The API key is read at build time from `env.json`, which is not versioned.

```sh
cp env.example.json env.json   # then put your key in it
flutter pub get
flutter run --dart-define-from-file=env.json
```

## Seeding test data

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

## Decisions

Choices that are not obvious from the code, and the alternatives considered,
are recorded in [docs/decisions.md](docs/decisions.md).
