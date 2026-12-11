// Saves downloaded bytes (receipt, statement) and opens them.
// Mobile: writes a file and opens it. Browser: triggers a normal download.
export 'save_file_io.dart' if (dart.library.js_interop) 'save_file_web.dart';
