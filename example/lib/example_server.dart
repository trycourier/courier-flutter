import 'dart:convert';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;

/// Gets a Courier JWT for the example's sign in.
///
/// The app never holds a Courier API key. It asks a backend for a token, the way a production app
/// would. For local development, run `scripts/dev_token_server.py` with your key in its
/// environment; the default token URL points at it. In your own app, point this at your backend,
/// which should authenticate the request and only mint a token for the user who is signed in.
class ExampleServer {

  /// The local development token server. 10.0.2.2 is the Android emulator's alias for the
  /// computer running it, and the iOS simulator shares the Mac's network. A physical device
  /// needs the computer's address instead.
  static String get defaultTokenUrl =>
      Platform.isAndroid ? 'http://10.0.2.2:8080/token' : 'http://localhost:8080/token';

  /// [restUrl] is the REST URL the app signs in with. The token server refuses it when it mints
  /// for a different environment, such as US tokens for an EU sign in.
  static Future<String> fetchJwt({
    required String tokenUrl,
    required String userId,
    required String restUrl,
  }) async {
    final http.Response response;
    try {
      response = await http.post(
        Uri.parse(tokenUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'user_id': userId, 'rest_url': restUrl}),
      );
    } catch (error) {
      throw Exception('Couldn\'t reach the token server at $tokenUrl. Is scripts/dev_token_server.py running? $error');
    }

    if (response.statusCode != 200) {
      throw Exception('The token server returned ${response.statusCode}: ${response.body}');
    }

    final token = jsonDecode(response.body)['token'];
    if (token is! String) {
      throw Exception('The token server at $tokenUrl returned no token');
    }
    return token;
  }

}
