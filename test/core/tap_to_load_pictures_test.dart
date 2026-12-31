import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/core/widgets/tap_to_load_pictures.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';

void main() {
  testWidgets('pictures load only after a tap, and only from that host',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TapToLoadPictures(
            purpose: ConnectionPurpose.modelSearch,
            builder: (pictures) => MarkdownBody(
              data: '![a](https://one.example/a.png)\n\n'
                  '![b](https://one.example/b.png)\n\n'
                  '![c](https://two.example/c.png)\n\n'
                  '![d](http://plain.example/d.png)',
              sizedImageBuilder: pictures,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(find.text('Load pictures from one.example'), findsOneWidget);
    expect(find.text('Load pictures from two.example'), findsOneWidget);
    expect(find.textContaining('plain.example'), findsNothing);

    await tester.tap(find.text('Load pictures from one.example'));
    await tester.pump();
    final addresses = [
      for (final image in tester.widgetList<Image>(find.byType(Image)))
        (image.image as NetworkImage).url,
    ];
    expect(
      addresses,
      ['https://one.example/a.png', 'https://one.example/b.png'],
    );
    expect(find.text('Load pictures from two.example'), findsOneWidget);
  });
}
