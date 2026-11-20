import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart';

/// AES-256-GCM envelope for the election-sign presign API
/// (`MOBILE-ELECTION-SIGN-API.md` §4).
///
/// The wire body of `/election-sign-upload` and `/election-sign-retrieve` is
/// always `{ "payload": "<base64>" }`, where the base64 decodes to
/// `iv(12) || ciphertext || authTag(16)`.
///
/// Key = `SHA-256(rawSessionIdHeader)` — the **exact encrypted `SESSION_ID`
/// header string** the app already stores (`session_id`) and sends on every
/// call. It is hashed as-is: never decrypted, never transformed. The same
/// string must be sent as the `SESSION_ID` header on the request.
class ElectionCrypto {
  /// Returns the base64 `payload` for [data] (the §5 JSON), keyed off
  /// [rawSessionIdHeader]. [ivOverride] is for tests only; production uses a
  /// fresh cryptographically-random 12-byte IV per call.
  static String buildPayload(
    Map<String, dynamic> data,
    String rawSessionIdHeader, {
    List<int>? ivOverride,
  }) {
    final key = _keyFor(rawSessionIdHeader);
    final ivBytes = ivOverride != null
        ? Uint8List.fromList(ivOverride)
        : _randomBytes(12);
    final encrypter = Encrypter(AES(key, mode: AESMode.gcm));
    // encrypt 5.x GCM: Encrypted.bytes == ciphertext || tag(16 bytes).
    final encrypted =
        encrypter.encryptBytes(utf8.encode(jsonEncode(data)), iv: IV(ivBytes));
    return base64.encode(
        Uint8List.fromList([...ivBytes, ...encrypted.bytes]));
  }

  /// Inverse of [buildPayload] — used only in tests to prove round-trips.
  static Map<String, dynamic> openPayload(
      String payloadB64, String rawSessionIdHeader) {
    final all = base64.decode(payloadB64);
    final ivBytes = all.sublist(0, 12);
    final body = all.sublist(12); // ciphertext || tag
    final encrypter = Encrypter(AES(_keyFor(rawSessionIdHeader), mode: AESMode.gcm));
    final clear = encrypter.decryptBytes(Encrypted(Uint8List.fromList(body)),
        iv: IV(Uint8List.fromList(ivBytes)));
    return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  }

  static Key _keyFor(String rawSessionIdHeader) =>
      Key(Uint8List.fromList(sha256.convert(utf8.encode(rawSessionIdHeader)).bytes));

  static Uint8List _randomBytes(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }
}
