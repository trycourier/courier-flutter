# Welcome to Courier Flutter contributing guide

## Getting Started

1. From root, run: `flutter pub get`, then `cd example && flutter pub get`
2. From root, run `sh example/setup_env.sh`. It creates the gitignored files the example imports, with placeholder values, and leaves existing files alone:
	- `example/lib/env.dart`: `clientKey`, `brandId`, `preferenceTopicId`, and `localEnvironments` (extra environments for the example's environment picker, see `courier_environment.dart`). There is no API key here on purpose
	- `example/integration_test/test_env.dart`: the Courier API key the integration tests mint their own tokens with. Only the test build imports it
	- `example/lib/firebase_options.dart`, `example/android/app/google-services.json` and `example/ios/Runner/GoogleService-Info.plist`: placeholder Firebase config, enough to build and run everything except push
3. For push notifications, replace the placeholder Firebase config with your own project's. [`flutterfire configure`](https://firebase.google.com/docs/flutter/setup) from `example/` writes all three files. The Android app id is `com.courier.flutter_app`

From here, you are all set to start working on the package! 🙌

### Signing in to the example

The example never holds a Courier API key. It gets a JWT from a backend, the way your app should. For local development, run the token server in this repo with your key in its environment:

```bash
COURIER_API_KEY=<your key> python3 scripts/dev_token_server.py
```

Then set a user ID on the example's Auth page and save. The default token URL reaches the server from the iOS simulator (`localhost`) and the Android emulator (`10.0.2.2`). On a physical device, start the server with `HOST=0.0.0.0 ALLOWED_HOSTS=<your computer's address>` and set the Token URL to your computer's address (on Android, also allow that host in `example/android/app/src/main/res/xml/network_security_config.xml`). The server mints a token for any user ID it's sent, so only run it on your own machine or a network you trust. For an EU workspace (or any environment other than US production), also set `COURIER_API_URL` to the REST URL the app uses, such as `https://api.eu.courier.com`. The app sends its REST URL with each token request, and the server refuses a mismatch with a message saying so. The server only answers JSON requests addressed to localhost, 127.0.0.1, 10.0.2.2 or `ALLOWED_HOSTS`. `python3 scripts/dev_token_server_smoke.py` checks it against a mock, with no real key.

## Testing, Debugging & Release

To make package changes there are 3 areas to keep in mind:
1. The plugin code itself lives in `lib`. This code is used to interface with the native sides of the SDK
2. `android` contains all flutter specific android code
3. `ios` contains all flutter specific ios code

The Flutter SDK, for the most part, simply depends on changes made to the base level iOS and Android SDKs.

If you make a change to a base level SDK and want it to be reflected in the Flutter SDK.
1. Update the `courier-ios` pin in `ios/courier_flutter/Package.swift` to the latest base SDK version. The `Courier_iOS` pin in `ios/courier_flutter.podspec` stays on 6.0.10, the last version on CocoaPods trunk
2. Update the `android/build.gradle` `com.github.trycourier:courier-android:xxx` dependency to reflect the latest base SDK version
3. If ready for release, test the app on a device, then release as below

To run automated tests:
1. Unit tests: `flutter test` from root (`test/`)
2. Integration tests, on a running simulator, emulator or device: `sh scripts/run_tests.sh`, or from `example/`, `flutter test integration_test/client_tests.dart` and `flutter test integration_test/shared_tests.dart`. These hit the live Courier API with the values in `env.dart` and `test_env.dart`

To release a new build of the SDK:
1. Change the pubspec.yaml version to the version you want to release, and add a CHANGELOG.md entry
2. Open a PR to `main`. Once it merges, the Deploy workflow tags the version, creates the GitHub release and publishes to pub.dev
