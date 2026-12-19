import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;
Json obj(dynamic value) => value is Map ? Map<String, dynamic>.from(value) : {};
List<Json> rows(dynamic value) =>
    value is List ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : [];
String id(dynamic value) => value is Map ? (value['_id'] ?? value['id'] ?? '').toString() : (value ?? '').toString();
String str(dynamic value, [String fallback = '']) => value == null ? fallback : value.toString();
double number(dynamic value) => double.tryParse(str(value)) ?? 0;
String fullName(dynamic value) {
  final m = obj(value);
  return [str(m['name']), str(m['lastname'])].where((s) => s.isNotEmpty).join(' ');
}

class ApiError implements Exception {
  final String message;
  final int? status;
  const ApiError(this.message, [this.status]);
  @override
  String toString() => message;
}

abstract class RefreshStore {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}
class SecureRefreshStore implements RefreshStore {
  final _storage = const FlutterSecureStorage();
  final String key;
  SecureRefreshStore(this.key);
  @override
  Future<String?> read() => _storage.read(key: key);
  @override
  Future<void> write(String value) => _storage.write(key: key, value: value);
  @override
  Future<void> clear() => _storage.delete(key: key);
}

/// Access token in RAM and refresh cookie in Keychain/Keystore. No passwords,
/// user data, or response bodies are persisted. Refresh is single-flight.
class Api {
  static const defaultBase = 'https://weekly-tennis-match.onrender.com/api';
  final Uri base;
  final http.Client client;
  final RefreshStore store;
  String? _access, _cookie;
  Future<String>? _refreshing;
  int _generation = 0;
  VoidCallback? onExpired;

  Api({String baseUrl = const String.fromEnvironment('API_URL', defaultValue: defaultBase),
    http.Client? client, RefreshStore? store})
      : base = Uri.parse(baseUrl.replaceFirst(RegExp(r'/+$'), '')),
        client = client ?? http.Client(),
        store = store ?? SecureRefreshStore('mtc.refresh.' + Uri.parse(baseUrl).authority) {
    final local = ['localhost', '127.0.0.1', '10.0.2.2'].contains(base.host);
    if (base.scheme != 'https' && !(kDebugMode && local && base.scheme == 'http')) {
      throw ArgumentError('API_URL must use HTTPS (HTTP only for local debug).');
    }
    if (base.host.isEmpty || base.userInfo.isNotEmpty || base.hasQuery || base.hasFragment) {
      throw ArgumentError('Invalid API_URL');
    }
  }

  Future<dynamic> _send(String method, String path, {Json? body, bool cookie = false,
    bool auth = true, bool captureCookie = false}) async {
    if (!path.startsWith('/') || path.startsWith('//')) throw ArgumentError('Relative API path required');
    final request = http.Request(method, Uri.parse('${base.toString()}$path'))
      ..followRedirects = false
      ..headers['Accept'] = 'application/json'
      ..headers['User-Agent'] = 'MTC-Mobile/0.1';
    if (auth && _access != null) request.headers['Authorization'] = 'Bearer $_access';
    if (cookie && _cookie != null) request.headers['Cookie'] = 'refreshToken=$_cookie';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    http.Response response;
    final generation = _generation;
    try {
      response = await (() async {
        final streamed = await client.send(request);
        return http.Response.fromStream(streamed);
      })().timeout(const Duration(seconds: 35));
    } on TimeoutException {
      throw const ApiError('The server took too long to respond. Check the latest data before retrying.');
    } on SocketException {
      throw const ApiError('No connection. Please try again.');
    } on http.ClientException {
      throw const ApiError('Unable to connect to the server.');
    }
    if (generation != _generation) throw const ApiError('Your session changed.');
    dynamic data;
    try { data = response.body.isEmpty ? null : jsonDecode(response.body); }
    catch (_) { data = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final m = obj(data);
      final errors = rows(m['errors']);
      final msg = str(m['message'] ?? m['error'] ?? (errors.isNotEmpty ? errors.first['msg'] : null),
          response.statusCode == 429 ? 'Too many requests. Try again later.' : 'Request failed (${response.statusCode}).');
      throw ApiError(msg, response.statusCode);
    }
    if (captureCookie) {
      final header = response.headers['set-cookie'];
      if (header != null) {
        final c = Cookie.fromSetCookieValue(header);
        if (c.name == 'refreshToken' && c.value.isNotEmpty) {
          _cookie = c.value;
          await store.write(c.value);
          if (generation != _generation) {
            await store.clear();
            throw const ApiError('Your session changed.');
          }
        }
      }
    }
    return data;
  }

  Future<Json> login(String email, String password) async {
    await clear();
    final data = obj(await _send('POST', '/user/login', body: {'email': email.trim(), 'password': password},
        auth: false, captureCookie: true));
    _access = str(data['accessToken']);
    if (_access!.isEmpty || _cookie == null) {
      await clear();
      throw const ApiError('The server did not return a valid session.');
    }
    return obj(data['user']);
  }

  Future<bool> restore() async {
    _cookie = await store.read();
    if (_cookie == null || _cookie!.isEmpty) return false;
    await refresh();
    return true;
  }

  Future<String> refresh() {
    return _refreshing ??= _performRefresh().whenComplete(() => _refreshing = null);
  }

  Future<String> _performRefresh() async {
    try {
      if (_cookie == null) throw const ApiError('Please sign in again.', 401);
      final data = obj(await _send('POST', '/user/refresh', cookie: true, auth: false, captureCookie: true));
      final token = str(data['accessToken']);
      if (token.isEmpty) throw const ApiError('Invalid session.', 401);
      _access = token;
      return token;
    } on ApiError catch (e) {
      // A timeout or 5xx is not proof that the refresh token has expired.
      if (e.status == 401 || e.status == 403) {
        await clear();
        onExpired?.call();
      }
      rethrow;
    }
  }

  Future<dynamic> request(String method, String path, {Json? body}) async {
    final old = _access;
    try {
      return await _send(method, path, body: body);
    } on ApiError catch (e) {
      if (e.status != 401) rethrow;
      if (_access == old || _access == null) await refresh();
      return _send(method, path, body: body);
    }
  }
  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, [Json? body]) => request('POST', path, body: body);
  Future<dynamic> put(String path, [Json? body]) => request('PUT', path, body: body);
  Future<void> clear() async {
    _generation++;
    _access = null;
    _cookie = null;
    await store.clear();
  }
  Future<void> logout() async {
    try {
      if (_refreshing != null) {
        try { await _refreshing; } catch (_) {}
      }
      if (_cookie != null) await _send('POST', '/user/logout', cookie: true, auth: false);
    } finally { await clear(); }
  }
}
