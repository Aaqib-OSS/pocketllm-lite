import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pocketllm_lite/core/recent_closes.dart';

void main() {
  testWidgets('an error report names what closed last, without ids', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 31);
    final closes = RecentCloses(clock: () => now);
    expect(closes.addTo('boom'), 'boom');

    late BuildContext page;
    Widget screen(BuildContext context, GoRouterState state) {
      page = context;
      return const Scaffold();
    }

    final router = GoRouter(
      observers: [closes],
      routes: [
        GoRoute(path: '/', builder: screen),
        GoRoute(path: '/project/:id', builder: screen),
      ],
    );
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/project/secret-42');
    await tester.pumpAndSettle();
    showModalBottomSheet<void>(
      context: page,
      builder: (_) => const Text('private words'),
    );
    await tester.pumpAndSettle();
    Navigator.pop(page);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();

    expect(
      closes.addTo('boom'),
      'boom\nClosed before this: page /project/:id (0 ms ago), '
      'sheet over /project/:id (0 ms ago)',
    );
  });
}
