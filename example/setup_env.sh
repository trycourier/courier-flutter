#!/usr/bin/env bash
# Creates the gitignored files the example and its integration tests import, with placeholder
# values. Existing files are left alone. Run from anywhere: sh example/setup_env.sh
set -euo pipefail
cd "$(dirname "$0")"

# The example's values. There is no Courier API key here on purpose: the app gets sign-in
# tokens from a backend (scripts/dev_token_server.py for local development).
if [[ ! -e lib/env.dart ]]; then
  cat > lib/env.dart <<'DART'
import 'courier_environment.dart';

class Env {
  static const clientKey = "";
  static const brandId = "";
  static const preferenceTopicId = "";
  static const localEnvironments = <CourierEnvironment>[];
}
DART
fi

# The integration tests mint their own tokens, so they need an API key. Only the test build
# imports this file; the example app never does.
if [[ ! -e integration_test/test_env.dart ]]; then
  cat > integration_test/test_env.dart <<'DART'
class TestEnv {
  static const authKey = "";
}
DART
fi

# Placeholder Firebase config. Enough to build and run everything except push. For push,
# replace it with your own: `flutterfire configure` writes lib/firebase_options.dart,
# android/app/google-services.json and ios/Runner/GoogleService-Info.plist.
if [[ ! -e lib/firebase_options.dart ]]; then
  cat > lib/firebase_options.dart <<'DART'
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: '',
    appId: '',
    messagingSenderId: '',
    projectId: '',
  );
}
DART
fi

if [[ ! -e android/app/google-services.json ]]; then
  cat > android/app/google-services.json <<'JSON'
{
  "project_info": {
    "project_number": "000000000000",
    "project_id": "placeholder",
    "storage_bucket": "placeholder.appspot.com"
  },
  "client": [
    {
      "client_info": {
        "mobilesdk_app_id": "1:000000000000:android:0000000000000000",
        "android_client_info": { "package_name": "com.courier.flutter_app" }
      },
      "oauth_client": [],
      "api_key": [{ "current_key": "placeholder" }],
      "services": { "appinvite_service": { "other_platform_oauth_client": [] } }
    }
  ],
  "configuration_version": "1"
}
JSON
fi

if [[ ! -e ios/Runner/GoogleService-Info.plist ]]; then
  plutil -create xml1 ios/Runner/GoogleService-Info.plist 2>/dev/null || true
fi

echo "Example config files are in place. Fill in lib/env.dart and integration_test/test_env.dart."
