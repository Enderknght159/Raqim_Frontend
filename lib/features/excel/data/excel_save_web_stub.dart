import 'dart:typed_data';

Future<void> saveBytesOnWeb({
  required String fileName,
  required Uint8List bytes,
}) async {
  throw UnsupportedError('Browser download is only available on the web');
}
