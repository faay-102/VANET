import 'dart:io';
import 'dart:typed_data';

Future<Uint8List?> pickImageFromGallery() async {
  try {
    if (Platform.isWindows) {
      final result = await Process.run('powershell', [
        '-NoProfile',
        '-Command',
        r'''Add-Type -AssemblyName System.Windows.Forms; $f = New-Object System.Windows.Forms.OpenFileDialog; $f.Title = "Select Profile Picture"; $f.Filter = "Image Files (*.jpg;*.jpeg;*.png;*.webp)|*.jpg;*.jpeg;*.png;*.webp"; if ($f.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { $f.FileName }'''
      ]);
      final path = result.stdout.toString().trim();
      if (path.isNotEmpty && File(path).existsSync()) {
        return await File(path).readAsBytes();
      }
    }
  } catch (_) {}
  return null;
}
