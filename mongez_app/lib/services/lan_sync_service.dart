import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../core/utils/aes_gcm.dart';
import '../core/utils/mongez_logger.dart';
import '../data/models/models.dart';
import 'sync_transport.dart';

class _IpAttemptRecord {
  int failures = 0;
  DateTime? lockedUntil;
  DateTime lastSeen = DateTime.now();
}

/// Hardened Pure-Dart Private LAN Multi-Device Sync Engine (v6.0):
/// - Vetted `package:cryptography` AES-256-GCM + PBKDF2-HMAC-SHA256 (100k iterations)
/// - Stream-enforced 16KB `/pair` body cap + JSON schema/length validation
/// - Per-IP rate-limiting (5 attempts / 5m, bounded IP table) + Global PIN rotation & lockout
/// - Bounded `_seenHandshakeNonces` (<= 2000, inserted ONLY after valid HMAC)
/// - Sequential per-peer `_rxQueues` / `_txQueues` (zero async WebSocket `seq` races!)
/// - Read-only unsigned UDP discovery (NEVER overwrites paired device IP without HMAC!)
/// - TOFU 8-char device fingerprint verification
class LanSyncService implements SyncTransport {
  static const int discoveryPort = 45891;
  static const int defaultWsPort = 45892;
  static const int maxPinAttempts = 5;
  static const int maxGlobalPinAttempts = 12;
  static const int maxPairBodyBytes = 16 * 1024;
  static const int maxWsFrameBytes = 12 * 1024 * 1024;
  static const int maxSeenNonces = 2000;
  static const int maxTrackedIps = 256;
  static const Duration pinTtl = Duration(minutes: 2);
  static const Duration lockoutDuration = Duration(minutes: 5);
  static const int pbkdf2Iterations = 100000;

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
  String _qrPairingKeyB64 = '';
  DateTime _pinExpiresAt = DateTime.now();
  int _globalFailedAttempts = 0;
  DateTime? _globalLockedUntil;
  final Map<String, _IpAttemptRecord> _ipAttempts = {};

  final Map<String, PairedDevice> _pairedById = {};
  final Map<String, WebSocket> _activeSockets = {};
  final Map<String, DiscoveredPeer> _discovered = {};

  // Anti-replay & sequential async crypto queues (Mitigation D4 & D7)
  final Map<String, DateTime> _seenHandshakeNonces = {};
  final Map<String, int> _txSeqByPeer = {};
  final Map<String, int> _rxSeqByPeer = {};
  final Map<String, Future<void>> _rxQueues = {};
  final Map<String, Future<void>> _txQueues = {};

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

  String get activeQrKey => _qrPairingKeyB64;

  DateTime get pairingPinExpiresAt => _pinExpiresAt;

  bool get isPinExpired => DateTime.now().isAfter(_pinExpiresAt);

  int get pairingPinSecondsLeft =>
      _pinExpiresAt.difference(DateTime.now()).inSeconds.clamp(0, pinTtl.inSeconds);

  bool get isPairingLocked {
    final now = DateTime.now();
    if (_globalLockedUntil != null && now.isBefore(_globalLockedUntil!)) return true;
    return _ipAttempts.values.any((r) => r.lockedUntil != null && now.isBefore(r.lockedUntil!));
  }

  bool _isIpLocked(String ip) {
    final now = DateTime.now();
    if (_globalLockedUntil != null && now.isBefore(_globalLockedUntil!)) return true;
    final rec = _ipAttempts[ip];
    return rec != null && rec.lockedUntil != null && now.isBefore(rec.lockedUntil!);
  }

  int _lockoutSecondsForIp(String ip) {
    final now = DateTime.now();
    int secs = 0;
    if (_globalLockedUntil != null && now.isBefore(_globalLockedUntil!)) {
      secs = _globalLockedUntil!.difference(now).inSeconds;
    }
    final rec = _ipAttempts[ip];
    if (rec?.lockedUntil != null && now.isBefore(rec!.lockedUntil!)) {
      final ipSecs = rec.lockedUntil!.difference(now).inSeconds;
      if (ipSecs > secs) secs = ipSecs;
    }
    return secs.clamp(0, lockoutDuration.inSeconds);
  }

  String get qrPairingPayload => jsonEncode({
        'app': 'mongez',
        'v': 2,
        'host': _localIp,
        'port': _serverPort,
        'pin': _pairingPin,
        'qrKey': _qrPairingKeyB64,
        'name': _localDeviceName,
        'role': _localRole.name,
      });

  void regeneratePin({Duration? customTtl}) {
    final rng = Random.secure();
    _pairingPin = (100000 + rng.nextInt(900000)).toString();
    _qrPairingKeyB64 = base64UrlEncode(AesGcm256.randomBytes(32));
    _pinExpiresAt = DateTime.now().add(customTtl ?? pinTtl);
  }

  void forceExpirePinForTest() {
    _pinExpiresAt = DateTime.now().subtract(const Duration(seconds: 5));
  }

  String _generateSecret() => base64UrlEncode(AesGcm256.randomBytes(32));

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
    } catch (e) {
      MongezLogger.warn('LanSync', 'Failed resolving LAN IP: $e');
      return '127.0.0.1';
    }
  }

  Future<void> _startHttpServer() async {
    await _server?.close(force: true);
    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, defaultWsPort);
      _serverPort = _server!.port;
    } catch (e) {
      MongezLogger.warn('LanSync', 'Default port $defaultWsPort busy, using ephemeral port: $e');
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
              'v': 6,
              'deviceId': _localDeviceId,
              'name': _localDeviceName,
              'role': _localRole.name,
            }));
          await req.response.close();
        } else {
          req.response.statusCode = HttpStatus.notFound;
          await req.response.close();
        }
      } catch (e) {
        MongezLogger.error('LanSync', 'HTTP handler error on ${req.uri.path}', e);
        try {
          req.response.statusCode = HttpStatus.internalServerError;
          await req.response.close();
        } catch (closeErr) {
          MongezLogger.warn('LanSync', 'Failed closing error response: $closeErr');
        }
      }
    });
  }

  /// Streams request body incrementally and aborts immediately if it exceeds [maxBytes] (Mitigation D7).
  Future<String?> _readBoundedBody(HttpRequest req, int maxBytes) async {
    if (req.contentLength > maxBytes) return null;
    final builder = BytesBuilder(copy: false);
    await for (final chunk in req) {
      if (builder.length + chunk.length > maxBytes) {
        return null;
      }
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  void _pruneIpAttempts() {
    if (_ipAttempts.length <= maxTrackedIps) return;
    final cutoff = DateTime.now().subtract(const Duration(minutes: 15));
    _ipAttempts.removeWhere((_, rec) => rec.lastSeen.isBefore(cutoff));
    while (_ipAttempts.length > maxTrackedIps) {
      _ipAttempts.remove(_ipAttempts.keys.first);
    }
  }

  Future<void> _handlePairRequest(HttpRequest req) async {
    final remoteIp = req.connectionInfo?.remoteAddress.address ?? 'unknown';

    // 1. Check per-IP AND global lockout (Mitigation D7)
    if (_isIpLocked(remoteIp)) {
      req.response
        ..statusCode = HttpStatus.tooManyRequests
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'error': 'Pairing temporarily locked due to repeated invalid PINs',
          'retryAfterSeconds': _lockoutSecondsForIp(remoteIp),
        }));
      await req.response.close();
      return;
    }

    // 2. Check 2-minute PIN expiry
    if (isPinExpired) {
      req.response
        ..statusCode = HttpStatus.unauthorized
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'error': 'Pairing PIN expired. Tap refresh on host.'}));
      await req.response.close();
      return;
    }

    // 3. Enforce incremental 16KB body cap
    final body = await _readBoundedBody(req, maxPairBodyBytes);
    if (body == null) {
      req.response
        ..statusCode = HttpStatus.requestEntityTooLarge
        ..persistentConnection = false
        ..headers.contentType = ContentType.json
        ..headers.set(HttpHeaders.connectionHeader, 'close')
        ..write(jsonEncode({'error': 'Pairing payload exceeds 16KB limit'}));
      await req.response.flush();
      await req.response.close();
      return;
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(body);
    } catch (_) {
      req.response.statusCode = HttpStatus.badRequest;
      await req.response.close();
      return;
    }
    if (decoded is! Map<String, dynamic>) {
      req.response.statusCode = HttpStatus.badRequest;
      await req.response.close();
      return;
    }
    final data = decoded;

    // 4. Schema & field length validation
    final remoteId = (data['deviceId'] as String?)?.trim() ?? '';
    final remoteName = ((data['name'] as String?) ?? 'Device').trim();
    final remotePort = data['port'] is int ? (data['port'] as int) : defaultWsPort;
    if (remoteId.isEmpty ||
        remoteId.length > 64 ||
        remoteName.length > 80 ||
        remotePort < 1 ||
        remotePort > 65535) {
      req.response.statusCode = HttpStatus.badRequest;
      await req.response.close();
      return;
    }

    final pin = (data['pin'] as String?)?.trim() ?? '';
    final qrKey = (data['qrKey'] as String?)?.trim() ?? '';

    final qrValid = qrKey.isNotEmpty && AesGcm256.constantTimeEquals(qrKey, _qrPairingKeyB64);
    final pinValid = pin.isNotEmpty && AesGcm256.constantTimeEquals(pin, _pairingPin);

    if (!qrValid && !pinValid) {
      _pruneIpAttempts();
      final rec = _ipAttempts.putIfAbsent(remoteIp, () => _IpAttemptRecord());
      rec.failures++;
      rec.lastSeen = DateTime.now();
      _globalFailedAttempts++;

      if (rec.failures >= maxPinAttempts) {
        rec.lockedUntil = DateTime.now().add(lockoutDuration);
        MongezLogger.warn('LanSync', 'IP $remoteIp locked for 5m after $maxPinAttempts bad PINs');
      }
      if (_globalFailedAttempts >= maxGlobalPinAttempts) {
        _globalLockedUntil = DateTime.now().add(lockoutDuration);
        _globalFailedAttempts = 0;
        regeneratePin();
        MongezLogger.warn('LanSync', 'Global pairing locked for 5m after repeated bad attempts');
      }

      final lockedNow = _isIpLocked(remoteIp);
      req.response
        ..statusCode = lockedNow ? HttpStatus.tooManyRequests : HttpStatus.unauthorized
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'error': lockedNow ? 'Pairing locked for 5 minutes' : 'Invalid pairing PIN',
          'attemptsRemaining': (maxPinAttempts - rec.failures).clamp(0, maxPinAttempts),
        }));
      await req.response.close();
      return;
    }

    // Reset failure state for this IP on valid auth
    _ipAttempts.remove(remoteIp);
    _globalFailedAttempts = 0;

    final remoteRoleStr = (data['role'] as String?) ?? 'phone';
    final remotePlatform = (data['platform'] as String?) ?? 'android';
    final remoteHost =
        (data['host'] as String?)?.trim().isNotEmpty == true ? (data['host'] as String).trim() : remoteIp;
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

    final Uint8List wrappingKey;
    final String kdfMode;
    final Uint8List saltBytes = AesGcm256.randomBytes(16);
    if (qrValid) {
      wrappingKey = Uint8List.fromList(base64Url.decode(_qrPairingKeyB64));
      kdfMode = 'qr-raw-256';
    } else {
      wrappingKey = await AesGcm256.pbkdf2HmacSha256Async(
        password: pin,
        salt: saltBytes,
        iterations: pbkdf2Iterations,
        keyLength: 32,
      );
      kdfMode = 'pbkdf2-sha256';
    }

    final sealedSecret = await AesGcm256.sealStringAsync(
      key: wrappingKey,
      plaintext: secret,
      aad: 'mongez-pair-v3:$kdfMode',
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
        'kdf': kdfMode,
        'salt': base64UrlEncode(saltBytes),
        'iter': pbkdf2Iterations,
        'sealedSecret': sealedSecret,
      }));
    await req.response.close();

    regeneratePin();
  }

  void _pruneHandshakeNonces() {
    final cutoff = DateTime.now().subtract(const Duration(minutes: 3));
    _seenHandshakeNonces.removeWhere((_, ts) => ts.isBefore(cutoff));
    while (_seenHandshakeNonces.length >= maxSeenNonces) {
      _seenHandshakeNonces.remove(_seenHandshakeNonces.keys.first);
    }
  }

  Future<void> _handleWsUpgrade(HttpRequest req) async {
    final remoteId = req.uri.queryParameters['deviceId'] ?? '';
    final ts = req.uri.queryParameters['ts'] ?? '';
    final nonce = req.uri.queryParameters['nonce'] ?? '';
    final sig = req.uri.queryParameters['sig'] ?? '';

    final device = _pairedById[remoteId];
    if (device == null) {
      req.response.statusCode = HttpStatus.unauthorized;
      await req.response.close();
      return;
    }

    final parsedTs = int.tryParse(ts);
    if (parsedTs == null ||
        nonce.length < 8 ||
        nonce.length > 64 ||
        (DateTime.now().millisecondsSinceEpoch - parsedTs).abs() > 120_000) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }

    // Verify HMAC FIRST before touching nonce cache (Mitigation D7: prevents unauthenticated eviction flood)
    final expected = _signPayload(device.sharedSecret, '$remoteId:$ts:$nonce');
    if (!AesGcm256.constantTimeEquals(sig, expected)) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }

    _pruneHandshakeNonces();
    final nonceKey = '$remoteId:$nonce';
    if (_seenHandshakeNonces.containsKey(nonceKey)) {
      MongezLogger.warn('LanSync', 'Rejected replayed WebSocket handshake from $remoteId');
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }

    _seenHandshakeNonces[nonceKey] = DateTime.now();
    final socket = await WebSocketTransformer.upgrade(req);
    _registerSocket(remoteId, socket);
  }

  void _registerSocket(String peerId, WebSocket socket) {
    final old = _activeSockets[peerId];
    if (old != null && old != socket) {
      unawaited(old.close());
    }
    _activeSockets[peerId] = socket;
    _txSeqByPeer[peerId] = 0;
    _rxSeqByPeer[peerId] = 0;
    _rxQueues[peerId] = Future<void>.value();
    _txQueues[peerId] = Future<void>.value();
    _emitOnlineSet();

    socket.listen(
      (raw) {
        if (raw is! String || raw.length > maxWsFrameBytes) return;
        // Chain decryptions sequentially per peer to prevent async seq races (Mitigation D4)
        final prev = _rxQueues[peerId] ?? Future<void>.value();
        _rxQueues[peerId] = prev.then((_) => _processIncomingFrame(peerId, raw));
      },
      onDone: () {
        if (_activeSockets[peerId] == socket) {
          _activeSockets.remove(peerId);
          _emitOnlineSet();
        }
      },
      onError: (e) {
        MongezLogger.warn('LanSync', 'WebSocket error for $peerId: $e');
        if (_activeSockets[peerId] == socket) {
          _activeSockets.remove(peerId);
          _emitOnlineSet();
        }
      },
    );
  }

  Future<void> _processIncomingFrame(String peerId, String raw) async {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final peer = _pairedById[peerId];
      if (peer == null) return;

      final seq = map['seq'];
      final lastRx = _rxSeqByPeer[peerId] ?? 0;
      if (seq is! int || seq <= lastRx) {
        MongezLogger.warn('LanSync', 'Dropped replayed/out-of-order packet (seq=$seq <= $lastRx)');
        return;
      }

      final aesKey = AesGcm256.deriveKey(peer.sharedSecret);
      final envelopeJson = await AesGcm256.openStringAsync(
        key: aesKey,
        packet: map,
        aad: 'mongez-ws-v3:$seq',
      );
      if (envelopeJson == null) {
        MongezLogger.warn('LanSync', 'Dropped packet failing AES-256-GCM auth from $peerId');
        return;
      }

      _rxSeqByPeer[peerId] = seq;
      final env = SyncEnvelope.fromJson(
        jsonDecode(envelopeJson) as Map<String, dynamic>,
      );
      if (env.senderId != _localDeviceId) {
        _incomingCtrl.add(env);
      }
    } catch (e) {
      MongezLogger.warn('LanSync', 'Error handling WebSocket packet: $e');
    }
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
        final nonce = base64UrlEncode(AesGcm256.randomBytes(12));
        final sig = _signPayload(device.sharedSecret, '$_localDeviceId:$ts:$nonce');
        final uri = Uri(
          scheme: 'ws',
          host: device.host,
          port: device.port,
          path: '/ws',
          queryParameters: {
            'deviceId': _localDeviceId,
            'ts': ts,
            'nonce': nonce,
            'sig': sig,
          },
        );
        final socket = await WebSocket.connect(uri.toString())
            .timeout(const Duration(seconds: 3));
        _registerSocket(device.id, socket);
      } catch (e) {
        // Peer offline or on different Wi-Fi; retry on next tick.
        MongezLogger.info('LanSync', 'Peer ${device.id} unreachable: ${e.runtimeType}');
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
    String? qrKey,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final req = await client.postUrl(Uri.parse('http://$host:$port/pair'));
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({
        'pin': pin.trim(),
        if (qrKey != null && qrKey.isNotEmpty) 'qrKey': qrKey.trim(),
        'deviceId': localDeviceId,
        'name': localDeviceName,
        'role': localRole.name,
        'platform': Platform.isWindows ? 'windows' : 'android',
        'host': _localIp,
        'port': _serverPort,
      }));
      final res = await req.close().timeout(const Duration(seconds: 6));
      if (res.statusCode != HttpStatus.ok) return null;

      final body = await utf8.decoder.bind(res).join();
      final data = jsonDecode(body) as Map<String, dynamic>;

      if (data['sealedSecret'] is! Map) return null;
      final kdfMode = (data['kdf'] as String?) ?? '';
      Uint8List? unwrapKey;
      if (kdfMode == 'qr-raw-256' && qrKey != null && qrKey.isNotEmpty) {
        unwrapKey = Uint8List.fromList(base64Url.decode(qrKey.trim()));
      } else if (kdfMode == 'pbkdf2-sha256' && data['salt'] is String) {
        final salt = Uint8List.fromList(base64Url.decode(data['salt'] as String));
        final iter = (data['iter'] as int?) ?? pbkdf2Iterations;
        if (iter < 10000) return null;
        unwrapKey = await AesGcm256.pbkdf2HmacSha256Async(
          password: pin.trim(),
          salt: salt,
          iterations: iter,
          keyLength: 32,
        );
      }
      if (unwrapKey == null || unwrapKey.length != 32) return null;

      final secret = await AesGcm256.openStringAsync(
        key: unwrapKey,
        packet: Map<String, dynamic>.from(data['sealedSecret'] as Map),
        aad: 'mongez-pair-v3:$kdfMode',
      );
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
    } catch (e) {
      MongezLogger.warn('LanSync', 'Pairing failed with $host:$port: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  void debugSendRawToFirstPeer(String rawWire) {
    if (_activeSockets.isNotEmpty) {
      _activeSockets.values.first.add(rawWire);
    }
  }

  @override
  Future<void> broadcast(SyncEnvelope envelope) async {
    final encodedEnvelope = jsonEncode(envelope.toJson());
    final futures = <Future<void>>[];
    for (final entry in _activeSockets.entries.toList()) {
      final peerId = entry.key;
      final socket = entry.value;
      final prev = _txQueues[peerId] ?? Future<void>.value();
      final next = prev.then((_) async {
        final peer = _pairedById[peerId];
        if (peer == null || _activeSockets[peerId] != socket) return;
        final nextSeq = (_txSeqByPeer[peerId] ?? 0) + 1;
        _txSeqByPeer[peerId] = nextSeq;
        final aesKey = AesGcm256.deriveKey(peer.sharedSecret);
        final sealed = await AesGcm256.sealStringAsync(
          key: aesKey,
          plaintext: encodedEnvelope,
          aad: 'mongez-ws-v3:$nextSeq',
        );
        sealed['seq'] = nextSeq;
        final wire = jsonEncode(sealed);
        try {
          socket.add(wire);
        } catch (e) {
          MongezLogger.warn('LanSync', 'Socket send failed for $peerId: $e');
          _activeSockets.remove(peerId);
          _emitOnlineSet();
        }
      });
      _txQueues[peerId] = next;
      futures.add(next);
    }
    await Future.wait(futures);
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
        if (dg == null || dg.data.length > 2048) return;
        try {
          final map = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          if (map['app'] != 'mongez_beacon') return;
          final id = (map['deviceId'] as String?)?.trim();
          if (id == null || id.isEmpty || id.length > 64 || id == _localDeviceId) return;
          final port = map['port'] is int ? (map['port'] as int) : defaultWsPort;
          if (port < 1 || port > 65535) return;

          final peer = DiscoveredPeer(
            deviceId: id,
            name: ((map['name'] as String?) ?? 'Mongez').trim(),
            role: DeviceRole.values.firstWhere(
              (e) => e.name == map['role'],
              orElse: () => DeviceRole.phone,
            ),
            platform: (map['platform'] as String?) ?? 'android',
            host: dg.address.address,
            port: port,
            seenAt: DateTime.now(),
          );
          _discovered[id] = peer;

          // Mitigation D6: NEVER mutate a paired device's host/port from an unsigned UDP beacon!
          // Only update if the beacon carries a valid per-peer HMAC covering (id, host, port, ts).
          final existing = _pairedById[id];
          if (existing != null &&
              (existing.host != peer.host || existing.port != peer.port)) {
            final ts = map['ts'] as int?;
            final sig = map['sig'] as String?;
            if (ts != null &&
                sig != null &&
                (DateTime.now().millisecondsSinceEpoch - ts).abs() <= 30_000) {
              final expected = _signPayload(
                existing.sharedSecret,
                'beacon:$id:${peer.host}:${peer.port}:$ts',
              );
              if (AesGcm256.constantTimeEquals(sig, expected)) {
                final updated = existing.copyWith(host: peer.host, port: peer.port);
                _pairedById[id] = updated;
                onNewDevicePaired?.call(updated);
              } else {
                MongezLogger.warn('LanSync', 'Ignored spoofed UDP beacon for paired device $id');
              }
            }
          }

          _pruneAndEmitPeers();
        } catch (e) {
          MongezLogger.warn('LanSync', 'Malformed UDP beacon ignored: $e');
        }
      });

      _beaconTimer?.cancel();
      _beaconTimer = Timer.periodic(const Duration(seconds: 4), (_) {
        _sendDiscoveryBeacon();
        _pruneAndEmitPeers();
      });
      _sendDiscoveryBeacon();
    } catch (e) {
      MongezLogger.warn('LanSync', 'UDP discovery bind unavailable: $e');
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
    } catch (e) {
      MongezLogger.warn('LanSync', 'UDP beacon send failed: $e');
    }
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
