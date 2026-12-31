import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../l10n/app_localizations.dart';

/// Tells the user that backups stopped, on the first page they can use.
class BackupStopNotice {
  BackupStopNotice({
    required GoRouter router,
    required GlobalKey<NavigatorState> navigator,
    required bool Function() take,
  })  : _router = router,
        _navigator = navigator,
        _take = take;

  /// The opening animation has to be over and the page after it in place.
  static const settle = Duration(seconds: 1);

  final GoRouter _router;
  final GlobalKey<NavigatorState> _navigator;

  /// Whether to tell the user now. Asking marks the problem as told.
  final bool Function() _take;

  Timer? _timer;
  bool _waiting = false;

  String get _page =>
      _router.routerDelegate.currentConfiguration.last.matchedLocation;

  void check() {
    final context = _navigator.currentContext;
    if (_timer != null || context == null) return;
    if (_page == '/splash') {
      if (_waiting) return;
      _waiting = true;
      _router.routerDelegate.addListener(_onPage);
      return;
    }
    if (!_take()) return;
    // The backup page itself already says what is wrong.
    if (_page == '/cloud-backup') return;
    final l10n = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.cloudStoppedNotice),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 10),
        // Flutter keeps a message with a button until it is tapped otherwise.
        persist: false,
        action: SnackBarAction(
          label: l10n.cloudStoppedOpen,
          onPressed: () => _router.push('/cloud-backup'),
        ),
      ),
    );
  }

  void _onPage() {
    if (_page == '/splash') return;
    _stopWaiting();
    _timer = Timer(settle, () {
      _timer = null;
      check();
    });
  }

  void _stopWaiting() {
    if (_waiting) _router.routerDelegate.removeListener(_onPage);
    _waiting = false;
  }

  void dispose() {
    _stopWaiting();
    _timer?.cancel();
  }
}
