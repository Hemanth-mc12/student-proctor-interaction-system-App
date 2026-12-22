import 'dart:typed_data';

Future<void> downloadBytes(
  Uint8List bytes,
  String fileName, {
  String mimeType = 'application/octet-stream',
}) async {
  // No-op on Android/iOS.
}