import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/settings/presentation/widgets/import_dialog.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';

class _Picker extends FilePicker {
  _Picker(this.path);

  final String path;
  FileType? asked;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    asked = type;
    return FilePickerResult([PlatformFile(name: 'f', size: 1, path: path)]);
  }
}

void main() {
  late Directory directory;
  setUp(() => directory = Directory.systemTemp.createTempSync('blorple-imp-'));
  tearDown(() => directory.deleteSync(recursive: true));

  Future<_Picker> pick(WidgetTester tester, List<int> bytes) async {
    final file = File('${directory.path}/picked')..writeAsBytesSync(bytes);
    final picker = _Picker(file.path);
    FilePicker.platform = picker;
    addTearDown(FilePickerIO.registerWith);
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ImportDialog()),
        ),
      ),
    );
    await tester.runAsync(() async {
      await tester.tap(find.text('Select File'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return picker;
  }

  testWidgets('Android can pick a .pllm file', (tester) async {
    final picker = await pick(tester, '{"chats": []}'.codeUnits);
    expect(picker.asked, FileType.any);
    expect(find.text('Backup file found:'), findsOneWidget);
  });

  testWidgets('any other file gets a plain answer', (tester) async {
    await pick(tester, [0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
    expect(find.text('Invalid backup format'), findsOneWidget);
    expect(find.text('Select File'), findsOneWidget);
  });
}
