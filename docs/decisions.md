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

## Screenshots come from a script that drives the phone

**Context.** The README shows the app in use: a clip and a set of screenshots,
including the offline, conflict and dark states. They go out of date with every
visual change, and some states need a sequence that is tedious by hand: go
offline, create an order, change it on the server from somewhere else, come
back online.

**Decision.** `tool/capture.dart` installs the release build, resets the app
and walks through the flow on a connected Android phone. It finds what to tap
by label in the `uiautomator` dump, which is how the system describes the
screen to accessibility services, and it plays the part of the other user by
calling the API directly. Everything it creates on the server is deleted at the
end.

**Alternatives.**

- **`integration_test` with screenshots.** Runs inside the app, so it cannot
  switch airplane mode or the system theme, cannot record a clip, and would
  need the server edit wired into the test.
- **Maestro or a similar tool.** Good at this, but it is one more install and a
  second language for the reviewer, and the step that edits the order on the
  server still lives outside it.
- **By hand.** Works once and is not repeatable.

**Why this one.** `adb` and `uiautomator` ship with Android, the release build
is exactly what the reviewer runs, and the labels come from the same
semantics a screen reader uses, so the script breaks when the labels change
and that is also when the accessibility of the screen changed.

**Trade-off.** The script holds the Portuguese labels, so renaming a button
means updating it. The height of the status bar cut from each capture is
measured for the phone the images were taken on and can be changed with
`--status-bar`. It reads nothing but the app's own nodes, so nothing from
another app on the phone can reach its output.

**Revisit if** the flow grows past a handful of screens, or the project gets
integration tests that could take over the screenshots.
