import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config.dart';

/// A photo picked on the device and not uploaded yet.
class PickedPhoto {
  const PickedPhoto(this.bytes, this.contentType);
  final Uint8List bytes;
  final String contentType;
}

class PhotoUploadException implements Exception {
  const PhotoUploadException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Uploads item photos to Cloudinary through an unsigned preset. The preset limits
/// uploads to images in the Shiriki folder; no secret key lives in the app.
class PhotoUploader {
  PhotoUploader({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const maxBytes = 5 * 1024 * 1024;
  static const uploadTimeout = Duration(seconds: 90);

  Future<String> upload(PickedPhoto photo) async {
    if (photo.bytes.length >= maxBytes) {
      throw const PhotoUploadException('Each photo must be under 5 MB.');
    }
    final uri = Uri.https('api.cloudinary.com', '/v1_1/${AppConfig.cloudinaryCloud}/image/upload');
    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = AppConfig.cloudinaryPreset
      ..files.add(http.MultipartFile.fromBytes('file', photo.bytes, filename: 'photo'));
    final http.Response response;
    try {
      // The limit covers sending the photo as well as waiting for the reply
      response = await (() async => http.Response.fromStream(await _client.send(request)))().timeout(uploadTimeout);
    } on TimeoutException {
      throw const PhotoUploadException(
          'Uploading the photo took too long. Check your connection, or try again with fewer photos.');
    } catch (_) {
      throw const PhotoUploadException('Couldn\'t upload the photo. Check your connection and try again.');
    }
    Object? body;
    try {
      body = jsonDecode(response.body);
    } on FormatException {
      body = null;
    }
    final url = body is Map<String, dynamic> ? body['secure_url'] : null;
    if (response.statusCode != 200 || url is! String) {
      throw PhotoUploadException(describeRejection(body));
    }
    return url;
  }
}

/// A readable message from Cloudinary's error response, e.g. for a format the preset doesn't allow.
String describeRejection(Object? body) {
  final error = body is Map<String, dynamic> ? body['error'] : null;
  final detail = error is Map<String, dynamic> ? error['message'] : null;
  if (detail is! String || detail.isEmpty) return 'The photo was not accepted. Try a different image.';
  if (detail.toLowerCase().contains('format')) {
    return 'That photo\'s format isn\'t supported yet. Try a JPG or PNG photo instead. ($detail)';
  }
  return 'The photo was not accepted: $detail';
}

/// A resized, compressed version of a Cloudinary photo for display.
/// Other URLs are returned unchanged.
String photoAtWidth(String url, int width) {
  const marker = '/image/upload/';
  final i = url.indexOf(marker);
  if (!url.startsWith('https://res.cloudinary.com/') || i < 0) return url;
  final cut = i + marker.length;
  return '${url.substring(0, cut)}c_limit,w_$width,f_auto,q_auto/${url.substring(cut)}';
}
