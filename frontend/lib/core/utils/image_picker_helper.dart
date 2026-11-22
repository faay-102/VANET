import 'dart:typed_data';

// Conditional export for cross-platform gallery image picking
export 'image_picker_stub.dart'
    if (dart.library.html) 'image_picker_web.dart'
    if (dart.library.io) 'image_picker_io.dart';
