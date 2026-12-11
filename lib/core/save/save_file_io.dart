import 'dart:io';
import 'dart:typed_data';

import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Returns (opened, where the file was saved).
Future<(bool, String)> saveAndOpen(Uint8List bytes, String name) async {
  Directory dir;
  try {
    dir = Platform.isAndroid ? (await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory()) : await getApplicationDocumentsDirectory();
  } catch (_) {
    dir = await getTemporaryDirectory();
  }
  final file = File('${dir.path}/$name');
  await file.writeAsBytes(bytes, flush: true);
  final res = await OpenFilex.open(file.path);
  return (res.type == ResultType.done, file.path);
}

/// Opens a file saved earlier (receipt kept for offline use). False if it is gone.
Future<bool> openSavedFile(String path) async {
  if (!File(path).existsSync()) return false;
  final res = await OpenFilex.open(path);
  return res.type == ResultType.done;
}
