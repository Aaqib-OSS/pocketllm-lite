import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketllm_lite/features/cloud_backup/presentation/backup_stop_notice.dart';
import 'package:pocketllm_lite/l10n/app_localizations.dart';

void main() {
  late GoRouter router;
  late BackupStopNotice notice;
  late bool untold;

  Future<void> open(WidgetTester tester, String first) async {
    final navigator = GlobalKey<NavigatorState>();
    untold = true;
    router = GoRouter(
      navigatorKey: navigator,
      initialLocation: first,
      routes: [
        for (final path in ['/splash', '/chat', '/cloud-backup'])
          GoRoute(
            path: path,
            builder: (_, __) => Scaffold(body: Text('page $path')),
          ),
      ],
    );
    notice = BackupStopNotice(
      router: router,
      navigator: navigator,
      take: () {
        final tell = untold;
        untold = false;
        return tell;
      },
    );
    addTearDown(router.dispose);
    addTearDown(notice.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('waits until the opening animation is over', (tester) async {
    await open(tester, '/splash');
    notice
      ..check()
      ..check();
    await tester.pump(const Duration(seconds: 5));
    expect(find.byType(SnackBar), findsNothing);
    expect(untold, isTrue, reason: 'not told yet, so not marked as told');

    router.go('/chat');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(BackupStopNotice.settle);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);

    await tester.tap(find.byType(SnackBarAction));
    await tester.pumpAndSettle();
    expect(find.text('page /cloud-backup'), findsOneWidget);
  });

  testWidgets('shows at once on a page that is already open', (tester) async {
    await open(tester, '/chat');
    notice.check();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
  });

  testWidgets('stays quiet on the backup page', (tester) async {
    await open(tester, '/cloud-backup');
    notice.check();
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });
}
