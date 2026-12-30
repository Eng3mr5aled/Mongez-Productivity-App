import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart';
import '../core/utils/aes_gcm.dart';
import '../data/models/models.dart';
import 'sync_transport.dart';

/// Pure-Dart Private LAN Multi-Device Sync Engine.
/// - UDP LAN Auto-Discovery (port 45891)
/// - HTTP Pairing Endpoint (POST /pair) with PIN-derived AES-256-GCM encrypted key exchange
/// - End-to-End AES-256-GCM Encrypted + HMAC-Authenticated WebSocket Mesh (port 45892)
/// Safe on shared university / campus Wi-Fi and home networks.
class LanSyncService implements SyncTransport {
  static const int discoveryPort = 45891;
  static const int defaultWsPort = 45892;

  final _incomingCtrl = StreamController<SyncEnvelope>.broadcast();
  final _peersCtrl = StreamController<List<DiscoveredPeer>>.broadcast();
  final _onlineCtrl = StreamController<Set<String>>.broadcast();

  HttpServer? _server;
  RawDatagramSocket? _udpSocket;
  Timer? _beaconTimer;
  Timer? _reconnectTimer;

  String _localDeviceId = '';
  String _localDeviceName = '';
  DeviceRole _localRole = DeviceRole.laptop;
  String _localIp = '127.0.0.1';
  int _serverPort = defaultWsPort;
  String _pairingPin = '';

  final Map<String, PairedDevice> _pairedById = {};
  final Map<String, WebSocket> _activeSockets = {};
  final Map<String, DiscoveredPeer> _discovered = {};

  void Function(PairedDevice device)? onNewDevicePaired;

  @override
  Stream<SyncEnvelope> get incomingMessages => _incomingCtrl.stream;

  @override
  Stream<List<DiscoveredPeer>> get discoveredPeers => _peersCtrl.stream;

  @override
  Stream<Set<String>> get onlineDeviceIds => _onlineCtrl.stream;

  @override
  bool get isRunning => _server != null;

  @override
  String get localIp => _localIp;

  @override
  int get serverPort => _serverPort;

  @override
  String get activePairingPin => _pairingPin;

  String get qrPairingPayload => jsonEncode({
        'app': 'mongez',
        'v': 1,
        'host': _localIp,
        'port': _serverPort,
        'pin': _pairingPin,
        'name': _localDeviceName,
        'role': _localRole.name,
      });

  void regeneratePin() {
    final rng = Random.secure();
    _pairingPin = (100000 + rng.nextInt(900000)).toString();
  }

  String _generateSecret() {
    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _signPayload(String secret, String message) {
    final hmac = Hmac(sha256, utf8.encode(secret));
    return hmac.convert(utf8.encode(message)).toString();
  }

  @override
  Future<void> start({
    required String localDeviceId,
    required String localDeviceName,
    required DeviceRole localRole,
    required List<PairedDevice> pairedDevices,
  }) async {
    _localDeviceId = localDeviceId;
    _localDeviceName = localDeviceName;
    _localRole = localRole;
    updatePairedDevices(pairedDevices);
    regeneratePin();
    _localIp = await _resolveLanIp();

    await _startHttpServer();
    await _startUdpDiscovery();

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _connectToOfflinePairedDevices(),
    );
    unawaited(_connectToOfflinePairedDevices());
  }

  @override
  void updatePairedDevices(List<PairedDevice> devices) {
    _pairedById
      ..clear()
      ..addEntries(devices.map((d) => MapEntry(d.id, d)));
  }

  Future<String> _resolveLanIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      String? fallback;
      for (final iface in interfaces) {
        final lower = iface.name.toLowerCase();
        if (lower.contains('vethernet') ||
            lower.contains('virtual') ||
            lower.contains('docker') ||
            lower.contains('vmware')) {
          continue;
        }
        for (final addr in iface.addresses) {
          if (addr.address.startsWith('192.168.') ||
              addr.address.startsWith('10.') ||
              addr.address.startsWith('172.')) {
            return addr.address;
          }
          fallback ??= addr.address;
        }
      }
      return fallback ?? '127.0.0.1';
    } catch (_) {
      return '127.0.0.1';
    }
  }

  Future<void> _startHttpServer() async {
    await _server?.close(force: true);
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, defaultWsPort);
      _serverPort = _server!.port;
    } catch (_) {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      _serverPort = _server!.port;
    }

    _server!.listen((HttpRequest req) async {
      try {
        if (req.uri.path == '/pair' && req.method == 'POST') {
          await _handlePairRequest(req);
        } else if (req.uri.path == '/ws') {
          await _handleWsUpgrade(req);
        } else if (req.uri.path == '/health') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(jsonEncode({
              'app': 'mongez',
              'deviceId': _localDeviceId,
              'name': _localDeviceName,
              'role': _localRole.name,
            }));
          await req.response.close();
        } else {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
        }
      } catch (_) {
        try {
          req.response.statusCode = HttpStatus.internalServerError;
          await req.response.close();
        } catch (_) {}
      }
    });
  }

  Future<void> _handlePairRequest(HttpRequest req) async {
    final body = await utf8.decoder.bind(req).join();
    final data = jsonDecode(body) as Map<String, dynamic>;
    final pin = (data['pin'] as String?)?.trim() ?? '';
    if (pin != _pairingPin) {
      req.response
        ..statusCode = HttpStatus.unauthorized
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Invalid pairing PIN'}));
      await req.response.close();
      return;
    }

    final remoteId = data['deviceId'] as String;
    final remoteName = (data['name'] as String?) ?? 'Device';
    final remoteRoleStr = (data['role'] as String?) ?? 'phone';
    final remotePlatform = (data['platform'] as String?) ?? 'android';
    final remotePort = (data['port'] as int?) ?? defaultWsPort;
    final remoteHost =
        (data['host'] as String?) ?? req.connectionInfo?.remoteAddress.address ?? '';
    final secret = _generateSecret();

    final paired = PairedDevice(
      id: remoteId,
      name: remoteName,
      role: DeviceRole.values.firstWhere(
        (e) => e.name == remoteRoleStr,
        orElse: () => DeviceRole.phone,
      ),
      platform: remotePlatform,
      host: remoteHost,
      port: remotePort,
      sharedSecret: secret,
      isOnline: false,
      lastSeenAt: DateTime.now(),
    );

    _pairedById[paired.id] = paired;
    onNewDevicePaired?.call(paired);

    // Protect the newly generated sharedSecret with PIN-derived AES-256-GCM
    final pairNonce = _generateSecret();
    final pairKey = AesGcm256.deriveKey('$pin:$pairNonce', context: 'mongez-pair-v2');
    final sealedSecret = AesGcm256.sealString(
      key: pairKey,
      plaintext: secret,
      aad: 'mongez-pair-secret',
    );

    req.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.json
      ..write(jsonEncode({
        'deviceId': _localDeviceId,
        'name': _localDeviceName,
        'role': _localRole.name,
        'platform': Platform.isWindows ? 'windows' : 'android',
        'host': _localIp,
        'port': _serverPort,
        'pairNonce': pairNonce,
        'sealedSecret': sealedSecret,
      }));
    await req.response.close();

    // Rotate PIN after successful pairing for security.
    regeneratePin();
  }

  Future<void> _handleWsUpgrade(HttpRequest req) async {
    final remoteId = req.uri.queryParameters['deviceId'] ?? '';
    final ts = req.uri.queryParameters['ts'] ?? '';
    final sig = req.uri.queryParameters['sig'] ?? '';

    final device = _pairedById[remoteId];
    if (device == null) {
      req.response.statusCode = HttpStatus.unauthorized;
      await req.response.close();
      return;
    }

    // Reject stale handshake timestamps (> 2 minutes skew) to prevent replay attacks
    final parsedTs = int.tryParse(ts);
    if (parsedTs == null ||
        (DateTime.now().millisecondsSinceEpoch - parsedTs).abs() > 120_000) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }

    final expected = _signPayload(device.sharedSecret, '$remoteId:$ts');
    if (sig != expected) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }

    final socket = await WebSocketTransformer.upgrade(req);
    _registerSocket(remoteId, socket);
  }

  void _registerSocket(String peerId, WebSocket socket) {
    final old = _activeSockets[peerId];
    if (old != null && old != socket) {
      unawaited(old.close());
    }
    _activeSockets[peerId] = socket;
    _emitOnlineSet();

    socket.listen(
      (raw) {
        try {
          if (raw is! String) return;
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final peer = _pairedById[peerId];
          if (peer == null) return;

          // Decrypt & verify AES-256-GCM authenticated packet
          final aesKey = AesGcm256.deriveKey(peer.sharedSecret);
          final envelopeJson = AesGcm256.openString(
            key: aesKey,
            packet: map,
            aad: 'mongez-ws-v2',
          );
          if (envelopeJson == null) return;

          final env = SyncEnvelope.fromJson(
            jsonDecode(envelopeJson) as Map<String, dynamic>,
          );
          if (env.senderId != _localDeviceId) {
            _incomingCtrl.add(env);
          }
        } catch (_) {}
      },
      onDone: () {
        if (_activeSockets[peerId] == socket) {
          _activeSockets.remove(peerId);
          _emitOnlineSet();
        }
      },
      onError: (_) {
        if (_activeSockets[peerId] == socket) {
          _activeSockets.remove(peerId);
          _emitOnlineSet();
        }
      },
    );
  }

  void _emitOnlineSet() {
    _onlineCtrl.add(_activeSockets.keys.toSet());
  }

  Future<void> _connectToOfflinePairedDevices() async {
    for (final device in _pairedById.values.toList()) {
      if (_activeSockets.containsKey(device.id)) continue;
      if (device.host.isEmpty) continue;
      try {
        final ts = DateTime.now().millisecondsSinceEpoch.toString();
        final sig = _signPayload(device.sharedSecret, '$_localDeviceId:$ts');
        final uri = Uri(
          scheme: 'ws',
          host: device.host,
          port: device.port,
          path: '/ws',
          queryParameters: {
            'deviceId': _localDeviceId,
            'ts': ts,
            'sig': sig,
          },
        );
        final socket = await WebSocket.connect(uri.toString())
            .timeout(const Duration(seconds: 3));
        _registerSocket(device.id, socket);
      } catch (_) {
        // Peer offline or different Wi-Fi; retry on next tick.
      }
    }
  }

  @override
  Future<PairedDevice?> pairWithHost({
    required String host,
    required int port,
    required String pin,
    required String localDeviceId,
    required String localDeviceName,
    required DeviceRole localRole,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.postUrl(Uri.parse('http://$host:$port/pair'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'pin': pin.trim(),
        'deviceId': localDeviceId,
        'name': localDeviceName,
        'role': localRole.name,
        'platform': Platform.isWindows ? 'windows' : 'android',
        'host': _localIp,
        'port': _serverPort,
      }));
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) return null;

      final body = await utf8.decoder.bind(res).join();
      final data = jsonDecode(body) as Map<String, dynamic>;

      String? secret;
      if (data['sealedSecret'] is Map && data['pairNonce'] is String) {
        final pairKey = AesGcm256.deriveKey(
          '${pin.trim()}:${data['pairNonce']}',
          context: 'mongez-pair-v2',
        );
        secret = AesGcm256.openString(
          key: pairKey,
          packet: Map<String, dynamic>.from(data['sealedSecret'] as Map),
          aad: 'mongez-pair-secret',
        );
      } else if (data['sharedSecret'] is String) {
        secret = data['sharedSecret'] as String;
      }
      if (secret == null || secret.isEmpty) return null;

      final paired = PairedDevice(
        id: data['deviceId'] as String,
        name: (data['name'] as String?) ?? 'Mongez Device',
        role: DeviceRole.values.firstWhere(
          (e) => e.name == data['role'],
          orElse: () => DeviceRole.laptop,
        ),
        platform: (data['platform'] as String?) ?? 'windows',
        host: host,
        port: (data['port'] as int?) ?? port,
        sharedSecret: secret,
        isOnline: false,
        lastSeenAt: DateTime.now(),
      );
      _pairedById[paired.id] = paired;
      unawaited(_connectToOfflinePairedDevices());
      return paired;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  @override
  Future<void> broadcast(SyncEnvelope envelope) async {
    final encodedEnvelope = jsonEncode(envelope.toJson());
    for (final entry in _activeSockets.entries.toList()) {
      final peer = _pairedById[entry.key];
      if (peer == null) continue;
      final aesKey = AesGcm256.deriveKey(peer.sharedSecret);
      final sealed = AesGcm256.sealString(
        key: aesKey,
        plaintext: encodedEnvelope,
        aad: 'mongez-ws-v2',
      );
      final wire = jsonEncode(sealed);
      try {
        entry.value.add(wire);
      } catch (_) {
        _activeSockets.remove(entry.key);
        _emitOnlineSet();
      }
    }
  }

  Future<void> _startUdpDiscovery() async {
    try {
      _udpSocket?.close();
      _udpSocket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        discoveryPort,
        reuseAddress: true,
      );
      _udpSocket!.broadcastEnabled = true;

      _udpSocket!.listen((event) {
        if (event != RawSocketEvent.read) return;
        final dg = _udpSocket?.receive();
        if (dg == null) return;
        try {
          final map = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (map['app'] != 'mongez_beacon') return;
          final id = map['deviceId'] as String?;
          if (id == null || id == _localDeviceId) return;

          final peer = DiscoveredPeer(
            deviceId: id,
            name: (map['name'] as String?) ?? 'Mongez',
            role: DeviceRole.values.firstWhere(
              (e) => e.name == map['role'],
              orElse: () => DeviceRole.phone,
            ),
            platform: (map['platform'] as String?) ?? 'android',
            host: dg.address.address,
            port: (map['port'] as int?) ?? defaultWsPort,
            seenAt: DateTime.now(),
          );
          _discovered[id] = peer;

          // Update IP if an already-paired device got a new DHCP IP on Wi-Fi!
          final existing = _pairedById[id];
          if (existing != null &&
              (existing.host != peer.host || existing.port != peer.port)) {
            final updated = existing.copyWith(host: peer.host, port: peer.port);
            _pairedById[id] = updated;
            onNewDevicePaired?.call(updated);
          }

          _pruneAndEmitPeers();
        } catch (_) {}
      });

      _beaconTimer?.cancel();
      _beaconTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        _sendDiscoveryBeacon();
        _pruneAndEmitPeers();
      });
      _sendDiscoveryBeacon();
    } catch (_) {
      // UDP bind can fail if restricted; direct IP/QR pairing still works.
    }
  }

  void _sendDiscoveryBeacon() {
    if (_udpSocket == null) return;
    final payload = utf8.encode(jsonEncode({
      'app': 'mongez_beacon',
      'deviceId': _localDeviceId,
      'name': _localDeviceName,
      'role': _localRole.name,
      'platform': Platform.isWindows ? 'windows' : 'android',
      'port': _serverPort,
    }));
    try {
      _udpSocket!.send(payload, InternetAddress('255.255.255.255'), discoveryPort);
    } catch (_) {}
  }

  void _pruneAndEmitPeers() {
    final now = DateTime.now();
    _discovered.removeWhere((_, p) => now.difference(p.seenAt).inSeconds > 15);
    _peersCtrl.add(_discovered.values.toList());
  }

  @override
  Future<void> stop() async {
    _beaconTimer?.cancel();
    _reconnectTimer?.cancel();
    _udpSocket?.close();
    _udpSocket = null;
    for (final ws in _activeSockets.values) {
      await ws.close();
    }
    _activeSockets.clear();
    await _server?.close(force: true);
    _server = null;
  }
}
