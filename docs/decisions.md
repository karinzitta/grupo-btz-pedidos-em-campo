# Decisions

Short notes on choices that are not obvious from the code, with the
alternatives that were considered. Newest last.

## Seed script lives in `tool/` and is written in Dart

**Context.** The API has no sign-up screen: users, customers and products can
only be created through authenticated calls. Without sample data the app opens
to an empty catalog and there is nothing to log in with, so a reviewer would
have to build it by hand in Swagger.

**Decision.** `tool/seed.dart` creates an admin, a seller, customers and
products. `tool/` is the folder the Dart ecosystem uses for development
scripts that are not part of the app, so nothing in it ships in the build.

**Alternatives.**

- **Bash with `curl` and `jq`.** Fine for a single call, but the script has to
  list what exists, compare and create only what is missing. That logic is hard
  to read in shell, hard to test, and needs tools that are not guaranteed to be
  installed (and do not exist on Windows).
- **Python.** Handles the logic well, but adds a second language and runtime to
  a Flutter repository. A reviewer would also need Python, an HTTP library and
  probably a virtualenv, which means more steps in the README, and the script
  could not reuse the HTTP client and tests already in the project.

**Why Dart.** The only requirement to run it is the Flutter SDK, which the
reviewer already has. It reuses `dio`, and the seeding logic is covered by a
test that does not touch the network (`test/tool/seeder_test.dart`). Running it
twice creates nothing new, and it stops at the first unexpected response
instead of retrying.

**Trade-off.** Dart has a slower start than a shell script and is less
familiar to people outside the Flutter world. For a script that runs once, the
start time does not matter.

**Revisit if** the script grows well beyond seeding, or the team already
automates this kind of task in another language.
