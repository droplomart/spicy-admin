import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// সার্ভারের ঠিকানা (শেষে / থাকবে)
const String kBaseUrl = 'https://spicy.droplomart.com/api/admin/';

/// সার্ভার বা নেটওয়ার্কের ভুল
class ApiException implements Exception {
  final String message;
  final int code; // 0 = ইন্টারনেট নেই, 401 = লগইন শেষ
  ApiException(this.message, [this.code = 0]);

  @override
  String toString() => message;
}

class Api {
  static String? _token;
  static String? username;

  /// টোকেন বাতিল হলে (অন্য ফোনে লগইন) অ্যাপ লগইন পেজে ফিরবে
  static void Function()? onUnauthorized;

  static bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  // ---------- টোকেন ফোনে সেভ / লোড ----------
  static Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _token = p.getString('token');
    username = p.getString('username');
  }

  static Future<void> _save(String? token, String? user) async {
    final p = await SharedPreferences.getInstance();
    _token = token;
    username = user;
    if (token == null) {
      await p.remove('token');
      await p.remove('username');
    } else {
      await p.setString('token', token);
      await p.setString('username', user ?? '');
    }
  }

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (isLoggedIn) 'Authorization': 'Bearer $_token',
        if (isLoggedIn) 'X-Auth-Token': _token!,
      };

  // ---------- GET ----------
  static Future<dynamic> get(String file, [Map<String, dynamic>? query]) async {
    final q = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) q[k] = v.toString();
    });
    final uri = Uri.parse(kBaseUrl + file).replace(queryParameters: q.isEmpty ? null : q);
    return _send(() => http.get(uri, headers: _headers));
  }

  // ---------- POST ----------
  static Future<dynamic> post(String file, Map<String, dynamic> body) async {
    final uri = Uri.parse(kBaseUrl + file);
    return _send(() => http.post(uri, headers: _headers, body: jsonEncode(body)));
  }

  // ---------- ছবি আপলোড ----------
  static Future<dynamic> upload(String file, Map<String, String> fields, String filePath) async {
    final req = http.MultipartRequest('POST', Uri.parse(kBaseUrl + file));
    req.headers['Accept'] = 'application/json';
    if (isLoggedIn) {
      req.headers['Authorization'] = 'Bearer $_token';
      req.headers['X-Auth-Token'] = _token!;
    }
    req.fields.addAll(fields);
    req.files.add(await http.MultipartFile.fromPath('image', filePath));
    return _send(
      () async => http.Response.fromStream(await req.send()),
      timeout: const Duration(seconds: 60),
    );
  }

  static Future<dynamic> _send(
    Future<http.Response> Function() call, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    http.Response res;
    try {
      res = await call().timeout(timeout);
    } on SocketException {
      throw ApiException('No internet connection', 0);
    } on TimeoutException {
      throw ApiException('Server is not responding', 0);
    } on http.ClientException {
      throw ApiException('No internet connection', 0);
    }

    Map<String, dynamic> json;
    try {
      json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Server error (${res.statusCode})', res.statusCode);
    }

    if (json['success'] == true) return json['data'];

    if (res.statusCode == 401 && isLoggedIn) {
      await _save(null, null);
      onUnauthorized?.call();
    }
    throw ApiException((json['message'] ?? 'Something went wrong').toString(), res.statusCode);
  }

  // ---------- লগইন / লগআউট ----------
  static Future<void> login(String user, String pass) async {
    final data = await post('login.php', {'username': user, 'password': pass});
    await _save(data['token'] as String, data['username'] as String?);
  }

  static Future<void> logout() async {
    try {
      await post('settings.php', {'action': 'logout'});
    } catch (_) {
      // ইন্টারনেট না থাকলেও ফোন থেকে লগআউট হবে
    }
    await _save(null, null);
  }
}
