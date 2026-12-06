import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class TuyaDevice {
  TuyaDevice({required this.id, required this.name, required this.online});

  final String id;
  final String name;
  final bool online;
}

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

  /// All devices in the Cloud project (devices of the linked Smart Life account).
  Future<List<TuyaDevice>> listDevices() async {
    try {
      return await _listDevicesV2();
    } catch (_) {
      return _listDevicesAssociated();
    }
  }

  Future<List<TuyaDevice>> _listDevicesV2() async {
    final out = <TuyaDevice>[];
    String? lastId;
    for (var page = 0; page < 20; page++) {
      // Query keys must be in alphabetical order for the signature.
      final q = lastId == null
          ? 'page_size=20'
          : 'last_id=$lastId&page_size=20';
      final r = await _call('GET', '/v2.0/cloud/thing/device?$q', null);
      final list = (r['result'] as List?) ?? [];
      for (final d in list.cast<Map>()) {
        final custom = (d['customName'] ?? '').toString();
        out.add(
          TuyaDevice(
            id: d['id'].toString(),
            name: custom.isNotEmpty
                ? custom
                : (d['name'] ?? d['id']).toString(),
            online: d['isOnline'] == true,
          ),
        );
      }
      if (list.length < 20) break;
      lastId = (list.last as Map)['id'].toString();
    }
    return out;
  }

  Future<List<TuyaDevice>> _listDevicesAssociated() async {
    final out = <TuyaDevice>[];
    String? rowKey;
    for (var page = 0; page < 20; page++) {
      final q = rowKey == null ? 'size=100' : 'last_row_key=$rowKey&size=100';
      final r = await _call(
        'GET',
        '/v1.0/iot-01/associated-users/devices?$q',
        null,
      );
      final result = (r['result'] as Map?) ?? {};
      for (final d in ((result['devices'] as List?) ?? []).cast<Map>()) {
        out.add(
          TuyaDevice(
            id: d['id'].toString(),
            name: (d['name'] ?? d['id']).toString(),
            online: d['online'] == true,
          ),
        );
      }
      if (result['has_more'] != true) break;
      rowKey = result['last_row_key']?.toString();
      if (rowKey == null || rowKey.isEmpty) break;
    }
    return out;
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
      final res = r['result'];
      final list = res is List
          ? res
          : (res is Map ? (res['list'] ?? res['names'] ?? []) as List : []);
      for (final n in list.cast<Map>()) {
        final id = (n['identifier'] ?? n['code'] ?? '').toString();
        final name = (n['name'] ?? '').toString();
        if (id.isNotEmpty && name.isNotEmpty) names[id] = name;
      }
    } catch (_) {}
    return [
      for (final e in codes.entries)
        TuyaSwitch(code: e.key, name: names[e.key] ?? e.value),
    ];
  }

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
