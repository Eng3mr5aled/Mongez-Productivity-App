import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Standard NIST SP 800-38D AES-256-GCM Authenticated Encryption in Pure Dart.
/// Provides confidentiality + integrity + tamper detection for Mongez's LAN
/// multi-device sync with zero external native dependencies.
class AesGcm256 {
  static final _rng = Random.secure();

  // FIPS 197 AES Forward S-Box
  static const List<int> _sbox = [
    0x63, 0x7c, 0x77, 0x7b, 0xf2, 0x6b, 0x6f, 0xc5, 0x30, 0x01, 0x67, 0x2b, 0xfe, 0xd7, 0xab, 0x76,
    0xca, 0x82, 0xc9, 0x7d, 0xfa, 0x59, 0x47, 0xf0, 0xad, 0xd4, 0xa2, 0xaf, 0x9c, 0xa4, 0x72, 0xc0,
    0xb7, 0xfd, 0x93, 0x26, 0x36, 0x3f, 0xf7, 0xcc, 0x34, 0xa5, 0xe5, 0xf1, 0x71, 0xd8, 0x31, 0x15,
    0x04, 0xc7, 0x23, 0xc3, 0x18, 0x96, 0x05, 0x9a, 0x07, 0x12, 0x80, 0xe2, 0xeb, 0x27, 0xb2, 0x75,
    0x09, 0x83, 0x2c, 0x1a, 0x1b, 0x6e, 0x5a, 0xa0, 0x52, 0x3b, 0xd6, 0xb3, 0x29, 0xe3, 0x2f, 0x84,
    0x53, 0xd1, 0x00, 0xed, 0x20, 0xfc, 0xb1, 0x5b, 0x6a, 0xcb, 0xbe, 0x39, 0x4a, 0x4c, 0x58, 0xcf,
    0xd0, 0xef, 0xaa, 0xfb, 0x43, 0x4d, 0x33, 0x85, 0x45, 0xf9, 0x02, 0x7f, 0x50, 0x3c, 0x9f, 0xa8,
    0x51, 0xa3, 0x40, 0x8f, 0x92, 0x9d, 0x38, 0xf5, 0xbc, 0xb6, 0xda, 0x21, 0x10, 0xff, 0xf3, 0xd2,
    0xcd, 0x0c, 0x13, 0xec, 0x5f, 0x97, 0x44, 0x17, 0xc4, 0xa7, 0x7e, 0x3d, 0x64, 0x5d, 0x19, 0x73,
    0x60, 0x81, 0x4f, 0xdc, 0x22, 0x2a, 0x90, 0x88, 0x46, 0xee, 0xb8, 0x14, 0xde, 0x5e, 0x0b, 0xdb,
    0xe0, 0x32, 0x3a, 0x0a, 0x49, 0x06, 0x24, 0x5c, 0xc2, 0xd3, 0xac, 0x62, 0x91, 0x95, 0xe4, 0x79,
    0xe7, 0xc8, 0x37, 0x6d, 0x8d, 0xd5, 0x4e, 0xa9, 0x6c, 0x56, 0xf4, 0xea, 0x65, 0x7a, 0xae, 0x08,
    0xba, 0x78, 0x25, 0x2e, 0x1c, 0xa6, 0xb4, 0xc6, 0xe8, 0xdd, 0x74, 0x1f, 0x4b, 0xbd, 0x8b, 0x8a,
    0x70, 0x3e, 0xb5, 0x66, 0x48, 0x03, 0xf6, 0x0e, 0x61, 0x35, 0x57, 0xb9, 0x86, 0xc1, 0x1d, 0x9e,
    0xe1, 0xf8, 0x98, 0x11, 0x69, 0xd9, 0x8e, 0x94, 0x9b, 0x1e, 0x87, 0xe9, 0xce, 0x55, 0x28, 0xdf,
    0x8c, 0xa1, 0x89, 0x0d, 0xbf, 0xe6, 0x42, 0x68, 0x41, 0x99, 0x2d, 0x0f, 0xb0, 0x54, 0xbb, 0x16,
  ];

  static const List<int> _rcon = [
    0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x20, 0x40, 0x80, 0x1b, 0x36,
  ];

  /// Derives a 256-bit (32-byte) domain-separated AES key using SHA-256.
  static Uint8List deriveKey(String secret, {String context = 'mongez-aes256gcm-v2'}) {
    return Uint8List.fromList(sha256.convert(utf8.encode('$context:$secret')).bytes);
  }

  /// Standard RFC 2898 PBKDF2-HMAC-SHA256 key derivation for hardening 6-digit PIN
  /// pairing against offline dictionary/brute-force attacks (default 100,000 rounds).
  static Uint8List pbkdf2HmacSha256({
    required String password,
    required Uint8List salt,
    int iterations = 100000,
    int keyLength = 32,
  }) {
    final hmac = Hmac(sha256, utf8.encode(password));
    const hLen = 32;
    final blocks = (keyLength + hLen - 1) ~/ hLen;
    final out = Uint8List(blocks * hLen);

    for (int block = 1; block <= blocks; block++) {
      final saltBlock = Uint8List(salt.length + 4);
      saltBlock.setRange(0, salt.length, salt);
      saltBlock[salt.length] = (block >> 24) & 0xff;
      saltBlock[salt.length + 1] = (block >> 16) & 0xff;
      saltBlock[salt.length + 2] = (block >> 8) & 0xff;
      saltBlock[salt.length + 3] = block & 0xff;

      var u = Uint8List.fromList(hmac.convert(saltBlock).bytes);
      final t = Uint8List.fromList(u);
      for (int i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (int j = 0; j < hLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.setRange((block - 1) * hLen, block * hLen, t);
    }
    return Uint8List.sublistView(out, 0, keyLength);
  }

  /// Constant-time string comparison to eliminate timing side-channels on PINs & HMACs.
  static bool constantTimeEquals(String a, String b) {
    final ab = utf8.encode(a);
    final bb = utf8.encode(b);
    int diff = ab.length ^ bb.length;
    final len = ab.length < bb.length ? ab.length : bb.length;
    for (int i = 0; i < len; i++) {
      diff |= ab[i] ^ bb[i];
    }
    return diff == 0;
  }

  /// Generates random cryptographically secure bytes of length [length].
  static Uint8List randomBytes(int length) {
    return Uint8List.fromList(List<int>.generate(length, (_) => _rng.nextInt(256)));
  }

  /// Generates a fresh 96-bit (12-byte) cryptographic random nonce.
  static Uint8List generateIv() => randomBytes(12);

  /// Encrypts [plaintext] with 32-byte [key] and 12-byte [iv].
  /// Returns `(ciphertext, tag)` where `tag` is 16 bytes.
  static ({Uint8List ciphertext, Uint8List tag}) encrypt({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List plaintext,
    Uint8List? aad,
  }) {
    if (key.length != 32) throw ArgumentError('AES-256 key must be 32 bytes');
    if (iv.length != 12) throw ArgumentError('GCM IV must be 12 bytes');

    final rk = _expandKey256(key);
    final h = _encryptBlock(Uint8List(16), rk);

    // J0 = IV || 0x00000001
    final j0 = Uint8List(16);
    j0.setRange(0, 12, iv);
    j0[15] = 1;

    final ciphertext = _gctr(rk, _inc32(j0), plaintext);
    final s = _ghash(h, aad ?? Uint8List(0), ciphertext);
    final eJ0 = _encryptBlock(j0, rk);
    final tag = Uint8List(16);
    for (int i = 0; i < 16; i++) {
      tag[i] = s[i] ^ eJ0[i];
    }
    return (ciphertext: ciphertext, tag: tag);
  }

  /// Verifies 16-byte [tag] in constant time and decrypts [ciphertext].
  /// Returns `null` if authentication fails (tampered ciphertext, IV, AAD, or tag).
  static Uint8List? decrypt({
    required Uint8List key,
    required Uint8List iv,
    required Uint8List ciphertext,
    required Uint8List tag,
    Uint8List? aad,
  }) {
    if (key.length != 32 || iv.length != 12 || tag.length != 16) return null;

    final rk = _expandKey256(key);
    final h = _encryptBlock(Uint8List(16), rk);

    final j0 = Uint8List(16);
    j0.setRange(0, 12, iv);
    j0[15] = 1;

    final s = _ghash(h, aad ?? Uint8List(0), ciphertext);
    final eJ0 = _encryptBlock(j0, rk);

    int diff = 0;
    for (int i = 0; i < 16; i++) {
      diff |= (s[i] ^ eJ0[i]) ^ tag[i];
    }
    if (diff != 0) return null;

    return _gctr(rk, _inc32(j0), ciphertext);
  }

  /// High-level helper: encrypts UTF-8 string into a compact JSON-friendly map.
  static Map<String, dynamic> sealString({
    required Uint8List key,
    required String plaintext,
    String aad = 'mongez-ws-v2',
  }) {
    final iv = generateIv();
    final res = encrypt(
      key: key,
      iv: iv,
      plaintext: Uint8List.fromList(utf8.encode(plaintext)),
      aad: Uint8List.fromList(utf8.encode(aad)),
    );
    return {
      'v': 2,
      'iv': base64UrlEncode(iv),
      'ct': base64UrlEncode(res.ciphertext),
      'tag': base64UrlEncode(res.tag),
    };
  }

  /// High-level helper: decrypts and authenticates a map created by [sealString].
  static String? openString({
    required Uint8List key,
    required Map<String, dynamic> packet,
    String aad = 'mongez-ws-v2',
  }) {
    if (packet['v'] != 2) return null;
    final ivB64 = packet['iv'] as String?;
    final ctB64 = packet['ct'] as String?;
    final tagB64 = packet['tag'] as String?;
    if (ivB64 == null || ctB64 == null || tagB64 == null) return null;
    try {
      final iv = Uint8List.fromList(base64Url.decode(ivB64));
      final ct = Uint8List.fromList(base64Url.decode(ctB64));
      final tag = Uint8List.fromList(base64Url.decode(tagB64));
      final plain = decrypt(
        key: key,
        iv: iv,
        ciphertext: ct,
        tag: tag,
        aad: Uint8List.fromList(utf8.encode(aad)),
      );
      if (plain == null) return null;
      return utf8.decode(plain);
    } catch (_) {
      return null;
    }
  }

  // ---------- Internal AES-256 & GHASH Primitives ----------

  static Uint8List _expandKey256(Uint8List key) {
    // 15 round keys * 16 bytes = 240 bytes
    final w = Uint8List(240);
    w.setRange(0, 32, key);
    int bytesGenerated = 32;
    int rconIter = 1;
    final temp = Uint8List(4);

    while (bytesGenerated < 240) {
      for (int i = 0; i < 4; i++) {
        temp[i] = w[bytesGenerated - 4 + i];
      }
      if (bytesGenerated % 32 == 0) {
        // RotWord + SubWord + Rcon
        final t = temp[0];
        temp[0] = _sbox[temp[1]] ^ _rcon[rconIter++];
        temp[1] = _sbox[temp[2]];
        temp[2] = _sbox[temp[3]];
        temp[3] = _sbox[t];
      } else if (bytesGenerated % 32 == 16) {
        // SubWord only (AES-256 extra step)
        for (int i = 0; i < 4; i++) {
          temp[i] = _sbox[temp[i]];
        }
      }
      for (int i = 0; i < 4; i++) {
        w[bytesGenerated] = w[bytesGenerated - 32] ^ temp[i];
        bytesGenerated++;
      }
    }
    return w;
  }

  static int _xtime(int x) {
    final res = x << 1;
    return (res & 0x100) != 0 ? (res ^ 0x1b) & 0xff : res & 0xff;
  }

  static Uint8List _encryptBlock(Uint8List input, Uint8List rk) {
    final s = Uint8List.fromList(input);

    // Initial AddRoundKey (round 0)
    for (int i = 0; i < 16; i++) {
      s[i] ^= rk[i];
    }

    // 13 full rounds
    for (int round = 1; round < 14; round++) {
      // SubBytes
      for (int i = 0; i < 16; i++) {
        s[i] = _sbox[s[i]];
      }
      // ShiftRows (column-major state)
      var t = s[1]; s[1] = s[5]; s[5] = s[9]; s[9] = s[13]; s[13] = t;
      t = s[2]; s[2] = s[10]; s[10] = t;
      t = s[6]; s[6] = s[14]; s[14] = t;
      t = s[15]; s[15] = s[11]; s[11] = s[7]; s[7] = s[3]; s[3] = t;

      // MixColumns
      for (int c = 0; c < 16; c += 4) {
        final a0 = s[c], a1 = s[c + 1], a2 = s[c + 2], a3 = s[c + 3];
        final x = a0 ^ a1 ^ a2 ^ a3;
        s[c] = a0 ^ x ^ _xtime(a0 ^ a1);
        s[c + 1] = a1 ^ x ^ _xtime(a1 ^ a2);
        s[c + 2] = a2 ^ x ^ _xtime(a2 ^ a3);
        s[c + 3] = a3 ^ x ^ _xtime(a3 ^ a0);
      }

      // AddRoundKey
      final off = round * 16;
      for (int i = 0; i < 16; i++) {
        s[i] ^= rk[off + i];
      }
    }

    // Final round (round 14, no MixColumns)
    for (int i = 0; i < 16; i++) {
      s[i] = _sbox[s[i]];
    }
    var t = s[1]; s[1] = s[5]; s[5] = s[9]; s[9] = s[13]; s[13] = t;
    t = s[2]; s[2] = s[10]; s[10] = t;
    t = s[6]; s[6] = s[14]; s[14] = t;
    t = s[15]; s[15] = s[11]; s[11] = s[7]; s[7] = s[3]; s[3] = t;

    const lastOff = 14 * 16;
    for (int i = 0; i < 16; i++) {
      s[i] ^= rk[lastOff + i];
    }
    return s;
  }

  static Uint8List _inc32(Uint8List block) {
    final out = Uint8List.fromList(block);
    int c = 1;
    for (int i = 15; i >= 12 && c > 0; i--) {
      final v = out[i] + c;
      out[i] = v & 0xff;
      c = v >> 8;
    }
    return out;
  }

  static Uint8List _gctr(Uint8List rk, Uint8List icb, Uint8List data) {
    if (data.isEmpty) return Uint8List(0);
    final out = Uint8List(data.length);
    var cb = Uint8List.fromList(icb);
    for (int off = 0; off < data.length; off += 16) {
      final ks = _encryptBlock(cb, rk);
      final chunk = (data.length - off) < 16 ? (data.length - off) : 16;
      for (int i = 0; i < chunk; i++) {
        out[off + i] = data[off + i] ^ ks[i];
      }
      cb = _inc32(cb);
    }
    return out;
  }

  /// GF(2^128) multiplication per NIST SP 800-38D Algorithm 1.
  static Uint8List _gfMul(Uint8List x, Uint8List y) {
    final z = Uint8List(16);
    final v = Uint8List.fromList(y);

    for (int i = 0; i < 128; i++) {
      final xBit = (x[i >> 3] >> (7 - (i & 7))) & 1;
      if (xBit == 1) {
        for (int j = 0; j < 16; j++) {
          z[j] ^= v[j];
        }
      }
      final lsb = v[15] & 1;
      // Right-shift v by 1 bit
      for (int j = 15; j > 0; j--) {
        v[j] = ((v[j] >> 1) | ((v[j - 1] & 1) << 7)) & 0xff;
      }
      v[0] = (v[0] >> 1) & 0xff;
      if (lsb == 1) {
        v[0] ^= 0xe1;
      }
    }
    return z;
  }

  static Uint8List _ghash(Uint8List h, Uint8List aad, Uint8List ct) {
    var y = Uint8List(16);

    void feed(Uint8List bytes) {
      for (int off = 0; off < bytes.length; off += 16) {
        final chunk = (bytes.length - off) < 16 ? (bytes.length - off) : 16;
        for (int i = 0; i < chunk; i++) {
          y[i] ^= bytes[off + i];
        }
        y = _gfMul(y, h);
      }
    }

    feed(aad);
    feed(ct);

    // Final length block: 64-bit bit-length of AAD || 64-bit bit-length of CT
    final lenBlock = Uint8List(16);
    final bd = ByteData.sublistView(lenBlock);
    final aadBits = aad.length * 8;
    final ctBits = ct.length * 8;
    bd.setUint32(0, aadBits ~/ 0x100000000, Endian.big);
    bd.setUint32(4, aadBits & 0xffffffff, Endian.big);
    bd.setUint32(8, ctBits ~/ 0x100000000, Endian.big);
    bd.setUint32(12, ctBits & 0xffffffff, Endian.big);

    for (int i = 0; i < 16; i++) {
      y[i] ^= lenBlock[i];
    }
    return _gfMul(y, h);
  }
}
