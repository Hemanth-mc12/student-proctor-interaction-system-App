import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

export 'file_downloader_stub.dart'
    if (dart.library.html) 'file_downloader_web.dart';

Future<String> downloadPlatformFile({
  required Dio dio,
  required String url,
  required String fileName,
}) async {
  if (kIsWeb) {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, webOnlyWindowName: '_blank')) {
      throw Exception('Could not open download link in browser.');
    }
    return 'Opened in browser';
  }

  final dir = await getApplicationDocumentsDirectory();
  final savePath = '${dir.path}/$fileName';
  await dio.download(url, savePath);
  return savePath;
}