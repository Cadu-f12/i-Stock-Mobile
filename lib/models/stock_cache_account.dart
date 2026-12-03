import 'dart:convert';

import 'package:crypto/crypto.dart';

class StockCacheAccount {
  const StockCacheAccount._(this.key);

  factory StockCacheAccount.fromLogin(Uri apiBaseUri, String email) {
    final environment = _environmentKey(apiBaseUri);
    final identity = jsonEncode([environment, email.trim().toLowerCase()]);
    final account = sha256.convert(utf8.encode(identity));
    return StockCacheAccount._('$environment:$account');
  }

  final String key;

  static String? forEnvironment(String? key, Uri? apiBaseUri) {
    if (key == null || apiBaseUri == null) return null;
    return key.startsWith('${_environmentKey(apiBaseUri)}:') ? key : null;
  }

  static String _environmentKey(Uri uri) {
    final baseUrl = uri.toString().replaceFirst(RegExp(r'/+$'), '');
    return sha256.convert(utf8.encode(baseUrl)).toString();
  }
}
