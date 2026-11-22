import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

Future<Uint8List?> pickImageFromGallery() async {
  final completer = Completer<Uint8List?>();
  final uploadInput = html.FileUploadInputElement()
    ..accept = 'image/*'
    ..multiple = false;
  uploadInput.click();

  uploadInput.onChange.listen((event) {
    final files = uploadInput.files;
    if (files != null && files.isNotEmpty) {
      final file = files[0];
      final reader = html.FileReader();
      reader.readAsArrayBuffer(file);
      reader.onLoadEnd.listen((e) {
        final res = reader.result;
        if (res is Uint8List) {
          completer.complete(res);
        } else if (res is ByteBuffer) {
          completer.complete(res.asUint8List());
        } else if (res is List<int>) {
          completer.complete(Uint8List.fromList(res));
        } else {
          completer.complete(null);
        }
      });
      reader.onError.listen((e) {
        if (!completer.isCompleted) completer.complete(null);
      });
    } else {
      if (!completer.isCompleted) completer.complete(null);
    }
  });

  return completer.future;
}
