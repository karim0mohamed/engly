import 'dart:io';

/// Absolute path to the Material Icons font shipped with the Flutter SDK.
///
/// The screenshot tests load this font so icons render in the captured
/// images. The path is resolved from the running SDK instead of being
/// hard-coded, so the tests work on any machine: `FLUTTER_ROOT` first, then
/// the SDK layout around the running Dart executable.
String materialIconsPath() {
  const relative =
      'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null && root.isNotEmpty) {
    final candidate = File('$root/$relative');
    if (candidate.existsSync()) return candidate.path;
  }

  // .../flutter/bin/cache/dart-sdk/bin/dart -> walk up to the SDK root.
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 6; i++) {
    final candidate = File('${dir.path}/$relative');
    if (candidate.existsSync()) return candidate.path;
    if (dir.path == dir.parent.path) break;
    dir = dir.parent;
  }

  return relative;
}
