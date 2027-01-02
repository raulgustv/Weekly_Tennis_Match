import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'data.dart';

class ApiFailure implements Exception {
  const ApiFailure(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

class ApiReply {
  const ApiReply(this.status, this.data, {this.refreshToken});
  final int status;
  final Object? data;
  final String? refreshToken;
}

abstract interface class Transport {
  Future<ApiReply> send(String method, String path,
      {Json? body, String? bearer, String? refresh});
  void close();
}

/// HTTPS in release; the Android emulator loopback is the only debug HTTP exception.
class HttpsTransport implements Transport {
  static const configuredOrigin = String.fromEnvironment('MTC_API_ORIGIN',
      defaultValue: kDebugMode ? 'http://10.0.2.2:7000' : 'https://weekly-tennis-match.onrender.com');
  HttpsTransport({String origin = configuredOrigin})
      : origin = validateOrigin(origin);

  final Uri origin;
  bool get isLocalTest => _isLocalTest(origin);
  static bool get configuredForLocalTest => _isLocalTest(validateOrigin(configuredOrigin));
  static bool _isLocalTest(Uri u) => kDebugMode && u.scheme == 'http' &&
      u.host == '10.0.2.2' && u.port == 7000;
  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  static const _timeout = Duration(seconds: 35);
  static const _maxResponseBytes = 8 * 1024 * 1024;

  static Uri validateOrigin(String input) {
    final u = Uri.tryParse(input);
    if (u == null || (!(u.scheme == 'https' && u.port == 443) && !_isLocalTest(u)) || u.host.isEmpty ||
        u.userInfo.isNotEmpty || u.hasQuery || u.hasFragment ||
        (u.path.isNotEmpty && u.path != '/')) {
      throw const FormatException('API origin must be an HTTPS origin on port 443.');
    }
    return u.replace(path: '');
  }

  static Uri endpoint(Uri origin, String path) {
    if (!RegExp(r'^/[a-zA-Z0-9_-]+(?:/[a-zA-Z0-9_-]+)*$').hasMatch(path)) {
      throw const FormatException('Invalid API path');
    }
    return origin.replace(path: '/api$path');
  }

  @override
  Future<ApiReply> send(String method, String path,
      {Json? body, String? bearer, String? refresh}) async {
    final uri = endpoint(origin, path);
    if (refresh != null &&
        (!{'/user/refresh','/user/logout'}.contains(path) ||
        !RegExp(r'^[0-9a-f]{128}$').hasMatch(refresh))) {
      throw const ApiFailure('Invalid session.');
    }
    HttpClientRequest? request;
    var timedOut = false;
    try {
      return await (() async {
        final req = await _http.openUrl(method, uri);
        request = req;
        if (timedOut) {
          req.abort();
          throw const ApiFailure('Connection timed out.');
        }
        req.followRedirects = false;
        req.maxRedirects = 0;
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        req.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
        req.headers.set(HttpHeaders.userAgentHeader, 'MTC-Mobile/0.1');
        if (bearer != null) req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
        if (refresh != null) req.headers.set(HttpHeaders.cookieHeader, 'refreshToken=$refresh');
        if (body != null) {
          req.headers.contentType = ContentType.json;
          req.add(utf8.encode(jsonEncode(body)));
        }
        final res = await req.close();
        if (res.statusCode >= 300 && res.statusCode < 400) {
          await res.drain<void>();
          throw const ApiFailure('Unexpected server redirect.');
        }
        final bytes = <int>[];
        await for (final chunk in res) {
          if (bytes.length + chunk.length > _maxResponseBytes) {
            req.abort();
            throw const ApiFailure('The response is too large.');
          }
          bytes.addAll(chunk);
        }
        Object? data;
        if (bytes.isNotEmpty && res.headers.contentType?.mimeType == 'application/json') {
          data = jsonDecode(utf8.decode(bytes));
        } else if (res.statusCode >= 200 && res.statusCode < 300) {
          throw const ApiFailure('Unexpected server response.');
        }
        String? rotated;
        if ({'/user/login','/user/register','/user/refresh'}.contains(path) &&
            res.statusCode >= 200 && res.statusCode < 300) {
          for (final cookie in res.cookies) {
            if (cookie.name == 'refreshToken' && (cookie.secure || isLocalTest) && cookie.httpOnly &&
                cookie.path == '/api/user' &&
                RegExp(r'^[0-9a-f]{128}$').hasMatch(cookie.value) &&
                (cookie.domain == null || cookie.domain == origin.host)) {
              rotated = cookie.value;
            }
          }
        }
        return ApiReply(res.statusCode, data, refreshToken: rotated);
      })().timeout(_timeout, onTimeout: () {
        timedOut = true;
        request?.abort();
        throw const ApiFailure('Connection timed out. Check your connection and try again.');
      });
    } on ApiFailure {
      rethrow;
    } catch (_) {
      request?.abort();
      throw const ApiFailure('Unable to connect securely. Please try again.');
    }
  }

  @override
  void close() => _http.close(force: true);
}

class Session extends ChangeNotifier {
  Session(this.transport);
  final Transport transport;
  String? _access;
  String? _refresh;
  Json? _user;
  String? _termsVersion;
  bool _termsRequired = true;
  int _generation = 0;
  Future<void>? _refreshing;
  bool _authBusy = false;
  bool _registrationPending = false;
  bool _disposed = false;

  Json? get user => _user;
  bool get signedIn => _user != null && _access != null;
  bool get authBusy => _authBusy;
  bool get termsRequired => _termsRequired;
  String? get termsVersion => _termsVersion;
  String get uid => idOf(_user);
  bool get verified => flag(_user?['isVerified']);
  bool get registrationVerificationPending => signedIn && _registrationPending && !verified;
  void dismissRegistrationVerification() { _registrationPending = false; _notify(); }

  void _notify() { if (!_disposed) notifyListeners(); }
  void _clear() {
    _generation++;
    _access = null;
    _refresh = null;
    _user = null;
    _termsVersion = null;
    _termsRequired = true;
    _registrationPending = false;
    _refreshing = null;
    _notify();
  }
  void _checkGeneration(int generation) {
    if (_generation != generation || _disposed) throw const ApiFailure('Session has ended.');
  }
  static String _accessToken(Object? value) {
    final s = string(value);
    if (s.length > 4096 || !RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+$').hasMatch(s)) {
      throw const ApiFailure('Invalid server session.');
    }
    return s;
  }
  static Object? _checked(ApiReply r, {bool auth = false}) {
    if (r.status >= 200 && r.status < 300) {
      if (object(r.data)['ok'] == false) {
        throw const ApiFailure('The server declined this request. Refresh and check your details.');
      }
      return r.data;
    }
    const standard = {
      401: 'Please sign in again.',
      403: 'You do not have permission to perform this action.',
      404: 'This item is no longer available.',
      429: 'Too many requests. Please wait before trying again.',
    };
    final message = auth ? 'Unable to sign in. Check your credentials or try again later.' :
        standard[r.status] ?? ((r.status == 400 || r.status == 409 || r.status == 422)
        ? 'The server declined this request. Refresh the screen and check your details.'
        : 'The service is temporarily unavailable.');
    throw ApiFailure(message, status: r.status);
  }

  Future<void> authenticate(String path, Json payload) async {
    if (_authBusy || signedIn || !{'/user/login','/user/register'}.contains(path)) return;
    _authBusy = true;
    _notify();
    final generation = _generation;
    try {
      final reply = await transport.send('POST', path, body: payload);
      _checkGeneration(generation);
      if (path == '/user/register' && (reply.status < 200 || reply.status >= 300)) {
        final message = switch(reply.status) {
          409 => 'Unable to create account. If your email is registered, try signing in.',
          400 || 422 => 'Check your registration details and accepted terms.',
          429 => 'Too many registration attempts. Please try again later.',
          _ => 'Unable to create an account right now. If it was created, try signing in.',
        };
        throw ApiFailure(message,status:reply.status);
      }
      final result = object(_checked(reply, auth: true));
      _access = _accessToken(result['accessToken']);
      _refresh = reply.refreshToken;
      if (_refresh == null) throw const ApiFailure('The server did not establish a secure session.');
      _registrationPending = path == '/user/register';
      await reloadUser();
      if (!signedIn) throw const ApiFailure('Unable to establish your session.');
    } catch (_) {
      if (_generation == generation) {
        final cookie = _refresh;
        _clear();
        if (cookie != null) {
          try { await transport.send('POST', '/user/logout', refresh: cookie); } catch (_) {}
        }
      }
      rethrow;
    } finally {
      _authBusy = false;
      _notify();
    }
  }

  Future<void> _refreshSession(int generation) {
    final existing = _refreshing;
    if (existing != null) return existing;
    final cookie = _refresh;
    if (cookie == null) { _clear(); throw const ApiFailure('Session expired. Please sign in again.'); }
    final future = (() async {
      try {
        final reply = await transport.send('POST', '/user/refresh', refresh: cookie);
        // If logout raced a successful rotation, revoke the newly issued cookie too.
        if (generation != _generation && reply.refreshToken != null) {
          try { await transport.send('POST', '/user/logout', refresh: reply.refreshToken); } catch (_) {}
        }
        _checkGeneration(generation);
        final data = object(_checked(reply));
        _access = _accessToken(data['accessToken']);
        _refresh = reply.refreshToken ?? cookie;
      } catch (_) {
        if (_generation == generation) _clear();
        rethrow;
      }
    })();
    _refreshing = future;
    return future.whenComplete(() {
      if (identical(_refreshing, future)) _refreshing = null;
    });
  }

  Future<Object?> request(String method, String path, {Json? body}) async {
    final generation = _generation;
    final token = _access;
    if (token == null) throw const ApiFailure('Please sign in.');
    if (method != 'GET' && _termsRequired &&
        !{'/user/terms/accept','/user/verification','/user/resend-verification'}.contains(path)) {
      throw const ApiFailure('Please review the current terms first.');
    }
    var reply = await transport.send(method, path, body: body, bearer: token);
    _checkGeneration(generation);
    if (reply.status == 401) {
      if (_access == token) await _refreshSession(generation);
      _checkGeneration(generation);
      // Reads may be retried once. Never automatically repeat a mutation.
      if (method != 'GET') throw const ApiFailure('Session refreshed. Review the current state before retrying.');
      reply = await transport.send(method, path, bearer: _access);
      _checkGeneration(generation);
      if (reply.status == 401) _clear();
    }
    return _checked(reply);
  }

  Future<void> reloadUser() async {
    final generation = _generation;
    final result = object(await request('GET','/user/auth'));
    _checkGeneration(generation);
    final u = object(result['user']);
    if (!validId(idOf(u)) || !flag(u['isActive'])) {
      _clear();
      throw const ApiFailure('This account is unavailable.');
    }
    // Only keep the fields used by the app. No token, history or internal fields.
    const fields = ['_id','name','lastname','email','role','isActive','ntrplvl','walletBalance',
      'phone','country','isVerified','suspendedUntil','isRanked','termsVersion','walletPaymentAllowed'];
    _user = Map.unmodifiable({for (final key in fields) key: u[key]});
    _termsVersion = string(result['currentTermsVersion']);
    _termsRequired = result['termsUpdateRequired'] != false || (_termsVersion?.isEmpty ?? true);
    if (verified) _registrationPending = false;
    _notify();
  }

  Future<void> resetPassword(String email) async {
    _checked(await transport.send('POST','/profile/reset-password',body: {'email':email}));
  }
  Future<void> acceptTerms() async {
    if (_termsVersion != 'v1') throw const ApiFailure('A new terms version is available on the website.');
    try {
      await request('POST','/user/terms/accept',body: {'accept':true});
    } on ApiFailure {
      await reloadUser();
      if (_termsRequired) rethrow;
      return;
    }
    await reloadUser();
  }
  Future<void> logout() async {
    final cookie = _refresh;
    _clear();
    if (cookie != null) {
      _checked(await transport.send('POST','/user/logout',refresh: cookie));
    }
  }
  @override
  void dispose() {
    _disposed = true;
    _access = null;
    _refresh = null;
    _user = null;
    _generation++;
    transport.close();
    super.dispose();
  }
}
