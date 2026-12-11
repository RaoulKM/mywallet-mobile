import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Browser: hands the bytes to the browser as a normal download.
Future<(bool, String)> saveAndOpen(Uint8List bytes, String name) async {
  final type = name.toLowerCase().endsWith('.pdf') ? 'application/pdf' : (name.toLowerCase().endsWith('.csv') ? 'text/csv' : 'application/octet-stream');
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = name
    ..style.display = 'none';
  web.document.body?.append(a);
  a.click();
  a.remove();
  Future.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return (true, name);
}

/// Browser: downloads are in the person's Downloads folder, nothing to reopen from here.
Future<bool> openSavedFile(String path) async => false;
