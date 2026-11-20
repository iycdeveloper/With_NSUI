import 'dart:io';

import 'package:dio/dio.dart';

import 'package:iyc/app/core/utils/logger.dart';
import 'package:iyc/app/data/resources/services/local_storage_services.dart';
import 'package:iyc/utils/app_constants.dart';
import 'package:iyc/utils/utils.dart';

import 'election_crypto.dart';

/// Uploads nomination media through the backend presign API
/// (`MOBILE-ELECTION-SIGN-API.md`) instead of signing S3 on the device with
/// AWS keys. Flow: mint a Bearer token at `/election-auth`, ask
/// `/election-sign-upload` (encrypted body) for a presigned PUT URL, then PUT
/// the bytes straight to S3.
///
/// Ported 1:1 from the With IYC app's membership upload mechanism — same
/// shared presign backend and bucket, differentiated by the `ORG` header
/// (`AppConstants.orgName == "NSUI"`) and an NSUI-prefixed `folderPath`.
///
/// AWS region nomination media lives in (matches the old AwsUploadServices).
const String _s3Region = 'ap-south-1';
const String _electionBase = 'https://api-creators-club.iyc.in';

/// Bucket for nomination media under the presign flow. Same bucket the With
/// IYC app uses for membership — separate from the old login-provided
/// `s3_bucket` by design.
const String _nominationBucket = 'ycea-election';

/// A failed presign/upload, with a message fit to show the user.
class ElectionSignException implements Exception {
  ElectionSignException(this.message, {this.code, this.statusCode});
  final String message;
  final String? code;
  final int? statusCode;
  @override
  String toString() =>
      'ElectionSignException($statusCode $code: $message)';
}

class ElectionSignService {
  /// Shared across a batch so the Bearer token (and Dio connections) are
  /// reused instead of re-minted per file.
  static final ElectionSignService shared = ElectionSignService();

  ElectionSignService({Dio? api, Dio? s3})
      : _api = api ??
            Dio(BaseOptions(
              baseUrl: _electionBase,
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 30),
              headers: {'Accept': 'application/json'},
            )),
        _s3 = s3 ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              sendTimeout: const Duration(minutes: 3),
              receiveTimeout: const Duration(seconds: 60),
            ));

  final Dio _api;
  final Dio _s3;

  String? _token;
  DateTime? _tokenExpiry;
  Future<String>? _tokenInFlight;

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  /// Uploads [file] to `<bucket>/<folderPath>/<filename>` via a presigned PUT.
  /// Returns the final object URL on success (same shape AwsUploadServices
  /// returned), or `null` on any failure — callers treat non-null as success.
  Future<String?> uploadFile({
    required File file,
    required String folderPath,
    required String filename,
    String? contentType,
  }) async {
    try {
      const bucket = _nominationBucket;
      final ct = contentType ?? _contentTypeFor(filename);
      Log.printILog('ElectionSign upload START -> $bucket/$folderPath/$filename');
      final target = await _presignUpload(
          bucket: bucket, folderPath: folderPath, filename: filename, contentType: ct);

      final bytes = await file.readAsBytes();
      await _s3.put<void>(
        target.url,
        data: Stream.fromIterable([bytes]),
        options: Options(
          // Presigned PUT signs the Content-Type, so it must match exactly.
          contentType: ct,
          headers: {Headers.contentLengthHeader: bytes.length},
        ),
      );
      final objectUrl =
          'https://${target.bucket}.s3.$_s3Region.amazonaws.com/${target.key}';
      Log.printILog('ElectionSign upload OK -> ${target.bucket}/${target.key}');
      return objectUrl;
    } catch (e) {
      Log.printELog('ElectionSign upload failed ($folderPath/$filename): $e');
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Steps
  // ---------------------------------------------------------------------------

  Future<_PresignTarget> _presignUpload({
    required String bucket,
    required String folderPath,
    required String filename,
    required String contentType,
  }) async {
    final session = await LocalStorageServices().getSessionId();
    final payload = ElectionCrypto.buildPayload({
      'bucket': bucket,
      'folderpath': folderPath,
      'filename': filename,
      'contentType': contentType,
    }, session);
    final data = await _postSigned('/election-sign-upload', payload, session);
    return _PresignTarget(
      url: data['url'].toString(),
      bucket: data['bucket'].toString(),
      key: data['key'].toString(),
    );
  }

  /// POST an encrypted envelope, with one retry if the Bearer token expired.
  Future<Map<String, dynamic>> _postSigned(
      String path, String payload, String sessionHeader) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = await _authToken();
      try {
        final res = await _api.post<dynamic>(
          path,
          data: {'payload': payload},
          options: Options(headers: {
            'Authorization': 'Bearer $token',
            'SESSION_ID': sessionHeader,
            'Content-Type': 'application/json',
          }),
        );
        final body = res.data;
        return body is Map ? Map<String, dynamic>.from(body) : <String, dynamic>{};
      } on DioException catch (e) {
        final code = _errorCode(e);
        // Token aged out between mint and use: drop it and mint once more.
        if (attempt == 0 &&
            e.response?.statusCode == 401 &&
            code == 'token_expired') {
          _token = null;
          continue;
        }
        throw _toException(e);
      }
    }
    throw ElectionSignException('Upload could not be authorised. Please try again.');
  }

  Future<String> _authToken() async {
    final t = _token;
    final exp = _tokenExpiry;
    if (t != null &&
        exp != null &&
        DateTime.now().isBefore(exp.subtract(const Duration(seconds: 30)))) {
      return t;
    }
    // Collapse concurrent batch uploads onto a single mint.
    return _tokenInFlight ??= _mintToken()
      ..whenComplete(() => _tokenInFlight = null);
  }

  Future<String> _mintToken() async {
    try {
      final res = await _api.get<dynamic>('/election-auth',
          options: Options(headers: await _mobileHeaders()));
      final data = Map<String, dynamic>.from(res.data as Map);
      _token = data['token'].toString();
      final secs = (data['expiresIn'] as num?)?.toInt() ?? 600;
      _tokenExpiry = DateTime.now().add(Duration(seconds: secs));
      return _token!;
    } on DioException catch (e) {
      throw _toException(e);
    }
  }

  Future<Map<String, String>> _mobileHeaders() async => {
        'ORG': AppConstants.orgName,
        'SESSION_ID': await LocalStorageServices().getSessionId(),
        'USER_ID': await LocalStorageServices().getUserId(),
        'DEVICE_ID': await getDeviceIdentifier(),
        'V': AppConstants.nominationVersion,
      };

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String? _errorCode(DioException e) {
    final d = e.response?.data;
    return d is Map ? d['error']?.toString() : null;
  }

  ElectionSignException _toException(DioException e) {
    final res = e.response;
    if (res == null) {
      return ElectionSignException(
          'Could not reach the server. Please check your internet connection.');
    }
    final code = _errorCode(e);
    final status = res.statusCode;
    String message;
    if (status == 401 && (code == 'invalid_session' || code == 'invalid_session_header')) {
      message = 'Your session has expired. Please log in again.';
    } else if (status == 403 && code == 'forbidden_key') {
      message = 'You are not allowed to upload to this location.';
    } else if (status == 503) {
      message = 'Uploads are temporarily unavailable. Please try again shortly.';
    } else {
      message = 'Could not upload the file. Please try again.';
    }
    return ElectionSignException(message, code: code, statusCode: status);
  }

  static String _contentTypeFor(String filename) {
    final ext = filename.contains('.')
        ? filename.substring(filename.lastIndexOf('.')).toLowerCase()
        : '';
    switch (ext) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
      case '.heif':
        return 'image/heic';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.pdf':
        return 'application/pdf';
      default:
        return 'image/jpeg';
    }
  }
}

class _PresignTarget {
  _PresignTarget({required this.url, required this.bucket, required this.key});
  final String url;
  final String bucket;
  final String key;
}
