import 'dart:typed_data';

Future<void> saveBytesOnNative({
  required String fileName,
  required Uint8List bytes,
}) async {
  throw UnsupportedError('Native file saving is not available on this platform');
}
