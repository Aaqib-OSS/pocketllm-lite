import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no markdown view loads pictures from the web', () {
    // MarkdownBody fetches every picture address by itself unless told not to.
    final bare = <String>[];
    final view = RegExp(r'\b(MarkdownBody|StreamingMarkdownBody|Markdown)\(');
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))) {
      final code = file.readAsStringSync();
      for (final match in view.allMatches(code)) {
        // Only calls with content; not constructors and type checks.
        final end = (match.end + 1500).clamp(0, code.length);
        final call = _arguments(code.substring(match.end, end));
        if (!call.contains('data:')) continue;
        if (!call.toLowerCase().contains('imagebuilder:')) bare.add(file.path);
      }
    }
    expect(bare, isEmpty);
  });
}

/// The text up to the bracket that closes the call.
String _arguments(String code) {
  var depth = 1;
  for (var i = 0; i < code.length; i++) {
    if (code[i] == '(') depth++;
    if (code[i] == ')' && --depth == 0) return code.substring(0, i);
  }
  return code;
}
