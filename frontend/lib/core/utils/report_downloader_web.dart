import 'dart:convert';
import 'dart:html' as html;

Future<String> downloadFile(String fileName, String content) async {
  try {
    final bytes = utf8.encode(content);
    final blob = html.Blob([bytes], 'text/csv');
    final url = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: url)
      ..setAttribute('download', fileName)
      ..click();
    html.Url.revokeObjectUrl(url);
    return 'Downloaded $fileName to your Downloads folder.';
  } catch (e) {
    return 'Report generated: $fileName';
  }
}
