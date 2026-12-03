# I-STOCK Mobile — Architecture and folder structure

This document describes the architecture that currently exists in the Flutter app. The intended product scope is in [`requirements.md`](requirements.md), visual guidance is in [`design_system.md`](design_system.md), and API contracts are in [`api/openapi.yaml`](api/openapi.yaml). A folder listed here does not imply that every planned feature has been implemented.

## Application structure

The app separates authentication, inventory, and movement history into the following layers:

```text
lib/
├── main.dart
├── cubits/
├── exceptions/
├── models/
├── repositories/
├── states/
└── views/
```

- `main.dart` is the composition root: it loads environment configuration, creates the login repository, secure session store, and native device authenticator, provides `LoginCubit`, and starts the Flutter app.
- `views/` contains screens and UI widgets. `login_page.dart` renders the login form; `stock_home.dart` renders Pastilles after sign-in and provides the signed-in navigation. `stock_movements.dart` renders the search and read-only movement history.
- `cubits/` coordinates user actions with repositories. Login owns authentication and session expiry. Stock Home loads, filters, and manages stock. Stock Movements loads and filters the read-only history. The signed-in route provides both stock Cubits and refreshes history after a confirmed operation.
- `states/` defines immutable UI states for Login, Pastilles, and Movement history. Pastilles also tracks the movement form and its submission state.
- `views/widgets/` contains stock cards, the movement form and confirmation, and the composition widget for the signed-in stock session.
- `models/` contains data objects passed between layers, such as login credentials, the session returned by the API, and the locally stored session with its expiry and optional stock cache account key.
- `repositories/` defines data-access contracts and their implementations. The login repository calls I-STOCK Manager; the session store uses platform-secure storage, and the device authenticator uses the native biometric prompt with device credential fallback. The stock repository coordinates the remote API, network status, and the local database.
- `exceptions/` contains login-specific exceptions used to communicate request, response, and credential failures from the repository to the Cubit.

For the implemented login flow, the view sends actions to the Cubit; the Cubit validates input and calls the repository; the repository communicates with the API and returns a model or raises an exception; the Cubit emits a state for the view to render. After password login, the user can opt in to saving a short-lived session. The lock action returns to Login without clearing that session; sign-out clears it. On a later launch or after locking, the Cubit checks its expiry and invokes device authentication before reading the saved JWT.

## Offline stock data

- `AppDatabase` owns the device's SQLite schema. `StockLocalDataSource` stores a snapshot for each account and dataset. Snapshots preserve returned order and are replaced in one transaction after successful reads. A saved empty list is distinct from an account that has not loaded that dataset.
- `StockCacheAccount` derives the partition key from the authenticated email and API environment. The secure session store persists that key together with the opted-in session. Biometric unlock restores access only while that session is valid. Logout and expiry remove access and preserve the account's snapshots.
- `StockRepository` uses the API as the source of truth and falls back to SQLite when the network is unavailable or a read fails at the transport layer. A 401 goes to the session expiry flow. The signed-in Cubits update data when connectivity returns and keep filters active for cached records.
- Stock movements require API access. The application checks reachability before submitting, then refreshes pastilles and movement history after server confirmation. Offline stock operations are unavailable.

## Tests

```text
test/
├── cubits/
├── repositories/
└── widget_test.dart
```

- `test/cubits/` covers login state transitions, session expiry, and biometric unlock behavior.
- `test/repositories/` covers HTTP requests, API response handling, and the offline stock flow with SQLite.
- `test/widget_test.dart` covers login screen behavior, opt-in, and unlock navigation. `test/helpers/` holds controlled session and device-authentication fakes.
- Keep Flutter feature tests, fixtures, and helpers under `test/`. See the testing rules in [`AGENTS.md`](../AGENTS.md).

## Documentation and platform folders

- `docs/` contains product requirements, visual guidance, this architecture guide, and the API contract in `docs/api/openapi.yaml`.
- `android/` and `ios/` contain Flutter host projects and native configuration for the mobile platforms.
- `linux/` and `web/` are generated Flutter host targets currently present in the repository; their presence does not add them to the mobile product scope.
- Root configuration files such as `pubspec.yaml` declare Dart/Flutter dependencies, assets, and package settings; `analysis_options.yaml` configures Dart analysis.

## Current boundaries

The client implements login, Pastilles with stock actions, and read-only movement history. Optional biometric unlocking and secure session storage are implemented for Android and iOS. The movement endpoints used by the client are not documented in the repository’s Swagger. Add new layers or folders only when a feature needs them, and keep tests for each new feature under `test/`.
