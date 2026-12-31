import 'package:flutter/material.dart';

/// Remembers which screens closed last, so that an error report can say what
/// was going on. It keeps the kind of screen and its address pattern, never a
/// title or an id.
class RecentCloses extends NavigatorObserver {
  RecentCloses({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const _keep = 5;

  final DateTime Function() _clock;
  final _closes = <({String what, DateTime at})>[];

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route, previousRoute);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _add(route, previousRoute);

  void _add(Route<dynamic> route, Route<dynamic>? below) {
    final kind = switch (route) {
      ModalBottomSheetRoute() => 'sheet',
      RawDialogRoute() => 'dialog',
      PopupRoute() => 'menu',
      _ => 'page',
    };
    final where = _pattern(route) ?? 'over ${_pattern(below) ?? 'unknown'}';
    _closes.add((what: '$kind $where', at: _clock()));
    if (_closes.length > _keep) _closes.removeAt(0);
  }

  /// The address as it is written in the router, such as `/project/:id`.
  static String? _pattern(Route<dynamic>? route) {
    final name = route?.settings.name;
    return name != null &&
            RegExp(r'^/[a-z:/_-]*$', caseSensitive: false).hasMatch(name)
        ? name
        : null;
  }

  /// [details] with the last closes below it, newest first.
  String addTo(String? details) {
    final now = _clock();
    return [
      if (details != null && details.isNotEmpty) details,
      if (_closes.isNotEmpty)
        'Closed before this: ${[
          for (final close in _closes.reversed)
            '${close.what} (${now.difference(close.at).inMilliseconds} ms ago)'
        ].join(', ')}',
    ].join('\n');
  }
}

final recentCloses = RecentCloses();
