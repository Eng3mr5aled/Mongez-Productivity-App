import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart' as crypto_hash;
import 'package:cryptography/cryptography.dart' as vetted;

/// Vetted AES-256-GCM & PBKDF2-HMAC-SHA256 cryptographic engine (v6.0).
/// Backed by `package:cryptography` (AesGcm.with256bits + Pbkdf2.hmacSha256),
/// preserving the wire-compatible `{v: 2, iv, ct, tag}` packet envelope and
/// NIST SP 800-38D compliance.
class AesGcm256 {
  static final _aesGcm = vetted.AesGcm.with256bits();

  /// Derives a 32-byte AES-256 key from a high-entropy 256-bit shared secret.
  static Uint8List deriveKey(String secret) {
    final digest = crypto_hash.sha256.convert(utf8.encode(secret));
    return Uint8List.fromList(digest.bytes);
  }

  /// Generates a short human-verifiable 8-char TOFU device fingerprint (e.g. `A4F2-9C18`).
  static String deviceFingerprint(String sharedSecret) {
    final bytes = crypto_hash.sha256.convert(utf8.encode('mongez-tofu:$sharedSecret')).bytes;
    final hex = bytes
        .take(4)
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join();
    return '${hex.substring(0, 4)}-${hex.substring(4, 8)}';
  }

  /// Vetted PBKDF2-HMAC-SHA256 key stretching (RFC 2898) for manual PIN pairing.
  static Future<Uint8List> pbkdf2HmacSha256Async({
    required String password,
    required Uint8List salt,
    int iterations = 100000,
    int keyLength = 32,
  }) async {
    final pbkdf2 = vetted.Pbkdf2(
      macAlgorithm: vetted.Hmac.sha256(),
      iterations: iterations,
      bits: keyLength * 8,
    );
    final secretKey = await pbkdf2.deriveKey(
      secretKey: vetted.SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return Uint8List.fromList(await secretKey.extractBytes());
  }

  /// Constant-time string comparison to prevent timing side-channels.
  static bool constantTimeEquals(String a, String b) {
    final ba = utf8.encode(a);
    final bb = utf8.encode(b);
    if (ba.length != bb.length) return false;
    var diff = 0;
    for (var i = 0; i < ba.length; i++) {
      diff |= ba[i] ^ bb[i];
    }
    return diff == 0;
  }

  static Uint8List randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rng.nextInt(256)));
  }

  /// Low-level AES-256-GCM encryption (for NIST SP 800-38D vector verification).
  static Future<({Uint8List ciphertext, Uint8List tag})> encryptAsync({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List plaintext,
    Uint8List? aad,
  }) async {
    if (key.length != 32) throw ArgumentError('AES-256 requires a 32-byte key');
    if (iv.length != 12) throw ArgumentError('GCM requires a 12-byte IV');
    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: vetted.SecretKey(key),
      nonce: iv,
      aad: aad ?? const <int>[],
    );
    return (
      ciphertext: Uint8List.fromList(box.cipherText),
      tag: Uint8List.fromList(box.mac.bytes),
    );
  }

  /// Low-level AES-256-GCM authenticated decryption; returns null on any tamper.
  static Future<Uint8List?> decryptAsync({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List ciphertext,
    required Uint8List tag,
    Uint8List? aad,
  }) async {
    if (key.length != 32 || iv.length != 12 || tag.length != 16) return null;
    try {
      final box = vetted.SecretBox(
        ciphertext,
        nonce: iv,
        mac: vetted.Mac(tag),
      );
      final plain = await _aesGcm.decrypt(
        box,
        secretKey: vetted.SecretKey(key),
        aad: aad ?? const <int>[],
      );
      return Uint8List.fromList(plain);
    } catch (_) {
      return null;
    }
  }

  /// High-level authenticated string seal producing `{v: 2, iv, ct, tag}`.
  static Future<Map<String, dynamic>> sealStringAsync({
    required Uint8List key,
    required String plaintext,
    String aad = '',
  }) async {
    final iv = randomBytes(12);
    final res = await encryptAsync(
      key: key,
      iv: iv,
      plaintext: Uint8List.fromList(utf8.encode(plaintext)),
      aad: aad.isEmpty ? null : Uint8List.fromList(utf8.encode(aad)),
    );
    return {
      'v': 2,
      'iv': base64UrlEncode(iv),
      'ct': base64UrlEncode(res.ciphertext),
      'tag': base64UrlEncode(res.tag),
    };
  }

  /// High-level authenticated string unseal; returns null if forged or tampered.
  static Future<String?> openStringAsync({
    required Uint8List key,
    required Map<String, dynamic> packet,
    String aad = '',
  }) async {
    try {
      final iv = Uint8List.fromList(base64Url.decode(packet['iv'] as String));
      final ct = Uint8List.fromList(base64Url.decode(packet['ct'] as String));
      final tag = Uint8List.fromList(base64Url.decode(packet['tag'] as String));
      final plain = await decryptAsync(
        key: key,
        iv: iv,
        ciphertext: ct,
        tag: tag,
        aad: aad.isEmpty ? null : Uint8List.fromList(utf8.encode(aad)),
      );
      if (plain == null) return null;
      return utf8.decode(plain);
    } catch (_) {
      return null;
    }
  }
}
