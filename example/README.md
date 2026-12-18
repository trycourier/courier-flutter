# courier_flutter example

The demo app for `courier_flutter`. It depends on the plugin from this checkout (`path: ../`), so changes to the plugin show up the next time you run it. It covers sign in, the prebuilt and custom inbox, preferences, and push.

## Run it

1. From the repo root: `flutter pub get`, then `cd example && flutter pub get`
2. From the repo root: `sh example/setup_env.sh`. It creates the gitignored config files the example imports, with placeholder values. See [CONTRIBUTING.md](../CONTRIBUTING.md) for what each one holds and how to add real Firebase config for push
3. Start the local token server with your Courier API key. The app never holds the key; it asks this server for a JWT:

   ```bash
   COURIER_API_KEY=<your key> python3 scripts/dev_token_server.py
   ```

4. From `example/`: `flutter run`, then enter a user ID on the Auth page and save

The default token URL reaches the server from the iOS simulator and the Android emulator. For a physical device, see [Signing in to the example](../CONTRIBUTING.md#signing-in-to-the-example). The token server is for local development only. In your own app, mint tokens on your backend for the user who is signed in.

## Integration tests

From `example/`, on a running simulator, emulator or device:

```bash
flutter test integration_test/client_tests.dart
flutter test integration_test/shared_tests.dart
```

They call the live Courier API with the values in `lib/env.dart` and `integration_test/test_env.dart`.
