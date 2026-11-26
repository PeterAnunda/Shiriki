import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shiriki/data/photo_uploader.dart';

void main() {
  final photo = PickedPhoto(Uint8List.fromList([1, 2, 3]), 'image/jpeg');

  test('returns the secure URL from Cloudinary', () async {
    late http.BaseRequest sent;
    final client = MockClient.streaming((request, _) async {
      sent = request;
      final body = jsonEncode({'secure_url': 'https://res.cloudinary.com/emik9dsy/image/upload/v1/shiriki/a.jpg'});
      return http.StreamedResponse(Stream.value(utf8.encode(body)), 200);
    });
    final url = await PhotoUploader(client: client).upload(photo);
    expect(url, 'https://res.cloudinary.com/emik9dsy/image/upload/v1/shiriki/a.jpg');
    expect(sent.url.toString(), 'https://api.cloudinary.com/v1_1/emik9dsy/image/upload');
    expect((sent as http.MultipartRequest).fields['upload_preset'], 'shiriki_items');
  });

  test('a rejected upload becomes a readable error', () async {
    final client = MockClient((_) async => http.Response('{"error":{"message":"Invalid image"}}', 400));
    expect(() => PhotoUploader(client: client).upload(photo), throwsA(isA<PhotoUploadException>()));
  });

  test('files of 5 MB or more are refused before uploading', () async {
    final big = PickedPhoto(Uint8List(5 * 1024 * 1024), 'image/jpeg');
    final client = MockClient((_) async => fail('should not upload'));
    expect(() => PhotoUploader(client: client).upload(big), throwsA(isA<PhotoUploadException>()));
  });

  test('photoAtWidth adds a resize step to Cloudinary URLs only', () {
    expect(
      photoAtWidth('https://res.cloudinary.com/emik9dsy/image/upload/v1/shiriki/a.jpg', 600),
      'https://res.cloudinary.com/emik9dsy/image/upload/c_limit,w_600,f_auto,q_auto/v1/shiriki/a.jpg',
    );
    expect(photoAtWidth('https://example.com/a.jpg', 600), 'https://example.com/a.jpg');
  });

  test('rejections explain why', () {
    expect(describeRejection({'error': {'message': 'Image file format heic not allowed'}}), contains('format'));
    expect(describeRejection({'error': {'message': 'File size too large'}}), contains('File size too large'));
    expect(describeRejection(null), 'The photo was not accepted. Try a different image.');
  });
}
