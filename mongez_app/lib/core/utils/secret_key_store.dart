import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../services/android_bridge.dart';
import 'aes_gcm.dart';
import 'mongez_logger.dart';

/// Platform-abstracted 256-bit Data Encryption Key (DEK) store (v6.0).
/// - Android: hardware-backed Keystore master key via AndroidBridge
/// - Windows/Desktop: user-scoped support directory DEK
/// - Tests / Headless CI: [InMemorySecretKeyStore] (zero platform channel failures!)
abstract class SecretKeyStore {
  Future<Uint8List> getOrCreateMasterKey();
}

class InMemorySecretKeyStore implements SecretKeyStore {
  InMemorySecretKeyStore([Uint8List? fixedKey])
      : _key = fixedKey ?? AesGcm256.randomBytes(32);

  final Uint8List _key;

  @override
  Future<Uint8List> getOrCreateMasterKey() async => _key;
}

class PlatformSecretKeyStore implements SecretKeyStore {
  PlatformSecretKeyStore({AndroidBridge? androidBridge})
      : _androidBridge = androidBridge;

  final AndroidBridge? _androidBridge;
  Uint8List? _cached;

  @override
  Future<Uint8List> getOrCreateMasterKey() async {
    if (_cached != null) return _cached!;

    // 1. Android hardware-backed Keystore wrapped DEK
    final bridge = _androidBridge;
    if (bridge != null && bridge.isSupported) {
      final nativeKey = await bridge.getOrCreateMasterKey();
      if (nativeKey != null && nativeKey.length == 32) {
        _cached = nativeKey;
        return _cached!;
      }
    }

    // 2. Desktop / fallback user-scoped DEK file
    try {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      final keyFile = File(p.join(dir.path, '.mongez_dek_v1'));
      if (keyFile.existsSync()) {
        final decoded = base64Url.decode((await keyFile.readAsString()).trim());
        if (decoded.length == 32) {
          _cached = Uint8List.fromList(decoded);
          return _cached!;
        }
      }
      final fresh = AesGcm256.randomBytes(32);
      await keyFile.writeAsString(base64UrlEncode(fresh), flush: true);
      _cached = fresh;
      return fresh;
    } catch (e) {
      MongezLogger.warn('SecretKeyStore', 'Using ephemeral DEK fallback: $e');
      _cached = AesGcm256.randomBytes(32);
      return _cached!;
    }
  }
}

/// Idempotent column-level AES-256-GCM cipher for SQLite sensitive columns (`enc:v1:...`).
class AtRestCipher {
  static const String prefix = 'enc:v1:';

  static bool isEncrypted(String value) => value.startsWith(prefix);

  static Future<String> encryptColumn({
    required Uint8List key,
    required String plaintext,
    required String aad,
  }) async {
    if (plaintext.isEmpty || isEncrypted(plaintext)) return plaintext;
    final pkt = await AesGcm256.sealStringAsync(
      key: key,
      plaintext: plaintext,
      aad: aad,
    );
    return '$prefix${pkt['iv']}.${pkt['ct']}.${pkt['tag']}';
  }

  static Future<String> decryptColumn({
    required Uint8List key,
    required String stored,
    required String aad,
  }) async {
    if (stored.isEmpty || !isEncrypted(stored)) return stored;
    final parts = stored.substring(prefix.length).split('.');
    if (parts.length != 3) return '';
    final opened = await AesGcm256.openStringAsync(
      key: key,
      packet: {'v': 2, 'iv': parts[0], 'ct': parts[1], 'tag': parts[2]},
      aad: aad,
    );
    return opened ?? '';
  }
}
