import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class TuyaSwitch {
  TuyaSwitch({required this.code, required this.name});

  /// DP code, for example switch_1.
  final String code;

  /// Name from the Smart Life app, for example "Gate A".
  final String name;
}

class TuyaException implements Exception {
  TuyaException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Minimal Tuya Cloud OpenAPI client (HMAC-SHA256 signature).
/// Docs: https://developer.tuya.com/en/docs/iot/new-singnature
class TuyaClient {
  TuyaClient({
    required this.endpoint,
    required this.clientId,
    required this.secret,
  });

  final String endpoint;
  final String clientId;
  final String secret;

  String? _token;
  DateTime _tokenExpiresAt = DateTime.fromMillisecondsSinceEpoch(0);

  static const regions = <String, String>{
    'Central Europe': 'https://openapi.tuyaeu.com',
    'Singapore': 'https://openapi-sg.iotbing.com',
    'Western America': 'https://openapi.tuyaus.com',
    'Eastern America': 'https://openapi-ueaz.tuyaus.com',
    'Western Europe': 'https://openapi-weaz.tuyaeu.com',
    'India': 'https://openapi.tuyain.com',
    'China': 'https://openapi.tuyacn.com',
  };

  /// Converts text from settings to a typed DP value.
  static Object parseValue(String s) {
    final t = s.trim();
    if (t.toLowerCase() == 'true') return true;
    if (t.toLowerCase() == 'false') return false;
    return int.tryParse(t) ?? t;
  }

  Future<void> sendCommand(String deviceId, String code, Object value) async {
    final body = jsonEncode({
      'commands': [
        {'code': code, 'value': value},
      ],
    });
    await _call('POST', '/v1.0/devices/$deviceId/commands', body);
  }

  /// On/off switches of a device, with the names set in the Smart Life app.
  Future<List<TuyaSwitch>> listSwitches(String deviceId) async {
    // 1. Boolean DP codes of the device.
    final codes = <String, String>{}; // code -> default name
    try {
      final r = await _call('GET', '/v1.0/devices/$deviceId/functions', null);
      final fns = ((r['result'] as Map?)?['functions'] as List?) ?? [];
      for (final f in fns.cast<Map>()) {
        if (f['type'] == 'Boolean')
          codes[f['code'].toString()] = (f['name'] ?? f['code']).toString();
      }
    } catch (_) {}
    if (codes.isEmpty) {
      for (final dp in (await status(deviceId)).cast<Map>()) {
        if (dp['value'] is bool)
          codes[dp['code'].toString()] = dp['code'].toString();
      }
    }
    // 2. Channel names the user set in the Smart Life app.
    final names = <String, String>{};
    try {
      final r = await _call(
        'GET',
        '/v1.0/devices/$deviceId/multiple-names',
        null,
      );
      names.addAll(parseNames(r['result']));
    } catch (_) {}
    return [
      for (final e in codes.entries)
        TuyaSwitch(code: e.key, name: names[e.key] ?? e.value),
    ];
  }

  /// Channel names from /multiple-names. Accepts a list of
  /// {identifier|code, name} maps, a map of code -> name, or a map with a list.
  static Map<String, String> parseNames(Object? res) {
    final names = <String, String>{};
    if (res is Map) {
      final inner = res['list'] ?? res['names'] ?? res['multiple_names'];
      if (inner != null) return parseNames(inner);
      res.forEach((k, v) {
        if (v is String && v.isNotEmpty) names[k.toString()] = v;
      });
    } else if (res is List) {
      for (final n in res.whereType<Map>()) {
        final id = (n['identifier'] ?? n['code'] ?? n['dp_code'] ?? '')
            .toString();
        final name = (n['name'] ?? n['value'] ?? '').toString();
        if (id.isNotEmpty && name.isNotEmpty) names[id] = name;
      }
    }
    return names;
  }

  /// On/off state of each boolean DP, for example {"switch_1": false}.
  Future<Map<String, bool>> switchStates(String deviceId) async => {
    for (final dp in (await status(deviceId)).whereType<Map>())
      if (dp['value'] is bool) dp['code'].toString(): dp['value'] as bool,
  };

  /// Device info: name, online, ...
  Future<Map<String, dynamic>> info(String deviceId) async =>
      ((await _call('GET', '/v1.0/devices/$deviceId', null))['result'] as Map?)
          ?.cast<String, dynamic>() ??
      {};

  /// Device status list, for example [{"code":"switch_1","value":false}].
  Future<List<dynamic>> status(String deviceId) async =>
      ((await _call('GET', '/v1.0/devices/$deviceId/status', null))['result']
          as List?) ??
      [];

  Future<Map<String, dynamic>> _call(
    String method,
    String path,
    String? body,
  ) async {
    var r = await _request(method, path, body, await _ensureToken());
    if (r['success'] == true) return r;
    // 1010 = token invalid, 1011 = token expired: refresh once and retry.
    if (r['code'] == 1010 || r['code'] == 1011) {
      _token = null;
      r = await _request(method, path, body, await _ensureToken());
      if (r['success'] == true) return r;
    }
    throw _error(r);
  }

  TuyaException _error(Map<String, dynamic> r) =>
      TuyaException('Tuya ${r['code']}: ${r['msg'] ?? 'unknown error'}');

  Future<String> _ensureToken() async {
    final now = DateTime.now();
    if (_token != null && now.isBefore(_tokenExpiresAt)) return _token!;
    final r = await _request('GET', '/v1.0/token?grant_type=1', null, null);
    if (r['success'] != true) throw _error(r);
    final result = r['result'] as Map<String, dynamic>;
    _token = result['access_token'] as String;
    final expire = (result['expire_time'] as num?)?.toInt() ?? 7200;
    // Refresh one minute early.
    _tokenExpiresAt = now.add(Duration(seconds: expire - 60));
    return _token!;
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path,
    String? body,
    String? accessToken,
  ) async {
    final t = DateTime.now().millisecondsSinceEpoch.toString();
    final nonce = _nonce();
    final bodyHash = sha256.convert(utf8.encode(body ?? '')).toString();
    final stringToSign = '$method\n$bodyHash\n\n$path';
    final sign = Hmac(sha256, utf8.encode(secret))
        .convert(
          utf8.encode('$clientId${accessToken ?? ''}$t$nonce$stringToSign'),
        )
        .toString()
        .toUpperCase();

    final headers = <String, String>{
      'client_id': clientId,
      'sign': sign,
      't': t,
      'nonce': nonce,
      'sign_method': 'HMAC-SHA256',
      'access_token': ?accessToken,
      if (body != null) 'Content-Type': 'application/json',
    };
    final uri = Uri.parse(endpoint.replaceAll(RegExp(r'/+$'), '') + path);
    final res =
        await (method == 'POST'
                ? http.post(uri, headers: headers, body: body)
                : http.get(uri, headers: headers))
            .timeout(const Duration(seconds: 10));
    if (res.body.isEmpty) throw TuyaException('HTTP ${res.statusCode}');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  String _nonce() {
    final ms = DateTime.now().microsecondsSinceEpoch;
    return sha256
        .convert(utf8.encode('$ms${identityHashCode(this)}'))
        .toString()
        .substring(0, 32);
  }
}
