import '../data/models/models.dart';

/// Wire-level message passed between paired devices over LAN WebSocket
/// (Phase 1) or optional Cloud Relay (Phase 2).
class SyncEnvelope {
  const SyncEnvelope({
    required this.type,
    required this.senderId,
    required this.timestamp,
    required this.payload,
  });

  final String type;
  final String senderId;
  final int timestamp;
  final Map<String, dynamic> payload;

  Map<String, dynamic> toJson() => {
        'type': type,
        'senderId': senderId,
        'timestamp': timestamp,
        'payload': payload,
      };

  factory SyncEnvelope.fromJson(Map<String, dynamic> m) => SyncEnvelope(
        type: m['type'] as String,
        senderId: m['senderId'] as String,
        timestamp: (m['timestamp'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        payload: Map<String, dynamic>.from((m['payload'] as Map?) ?? const {}),
      );
}

/// Pluggable transport abstraction so Phase-2 Cloud Relay Sync can be added
/// alongside LAN WebSocket sync with zero changes to app controllers or UI.
abstract class SyncTransport {
  Stream<SyncEnvelope> get incomingMessages;
  Stream<List<DiscoveredPeer>> get discoveredPeers;
  Stream<Set<String>> get onlineDeviceIds;

  bool get isRunning;
  String get localIp;
  int get serverPort;
  String get activePairingPin;

  Future<void> start({
    required String localDeviceId,
    required String localDeviceName,
    required DeviceRole localRole,
    required List<PairedDevice> pairedDevices,
  });

  void updatePairedDevices(List<PairedDevice> devices);

  Future<PairedDevice?> pairWithHost({
    required String host,
    required int port,
    required String pin,
    required String localDeviceId,
    required String localDeviceName,
    required DeviceRole localRole,
    String? qrKey,
  });

  Future<void> broadcast(SyncEnvelope envelope);
  Future<void> stop();
}
