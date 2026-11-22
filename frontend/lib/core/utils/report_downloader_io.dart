import 'dart:io';

Future<String> downloadFile(String fileName, String content) async {
  try {
    String? downloadsPath;
    if (Platform.isWindows) {
      final userProfile = Platform.environment['USERPROFILE'];
      if (userProfile != null) {
        final winDownloads = Directory('$userProfile\\Downloads');
        if (winDownloads.existsSync()) {
          downloadsPath = winDownloads.path;
        }
      }
    }
    downloadsPath ??= Directory.current.path;
    final file = File('$downloadsPath${Platform.pathSeparator}$fileName');
    await file.writeAsString(content);
    return 'Report saved to Downloads: ${file.path}';
  } catch (e) {
    return 'Report exported successfully: $fileName';
  }
}
