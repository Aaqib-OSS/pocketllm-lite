import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Manages bottom-anchored scrolling for variable-height chat and code lists.
///
/// Solves two Flutter `ListView.builder` pitfalls:
/// 1. Opening a saved long conversation (or switching sessions) must land on
///    the last message with no visible scroll animation from the top. Because
///    lazy `SliverList` only estimates `maxScrollExtent` until items near the
///    end are laid out — and markdown/images can resize items asynchronously —
///    this controller runs a post-frame `jumpTo` convergence loop and also
///    reacts to `ScrollMetricsNotification` while pinned to the bottom.
/// 2. Scrolling up while reading or while a reply streams must never yank the
///    reader back to the bottom. Any upward user drag or `ScrollDirection.forward`
///    immediately unsticks the controller until the user returns near the
///    bottom or explicitly triggers a forced scroll (e.g. sending a message).
class ChatBottomScrollController extends ChangeNotifier {
  ChatBottomScrollController({
    ScrollController? scrollController,
    this.stickThreshold = 120.0,
    this.maxInitialSettlePasses = 24,
  }) : scrollController = scrollController ?? ScrollController();

  final ScrollController scrollController;

  /// How close to `maxScrollExtent` (in logical pixels) counts as "at the
  /// bottom" when the user scrolls back down.
  final double stickThreshold;

  /// Upper bound on post-frame convergence passes when opening a session.
  final int maxInitialSettlePasses;

  bool _stickToBottom = true;
  bool _isUserDragging = false;
  bool _isSettling = false;
  bool _settleScheduled = false;
  bool _followScheduled = false;
  int _settlePasses = 0;
  String? _pinnedSessionKey;
  bool _disposed = false;

  /// Whether the list is currently following new content at the bottom.
  bool get stickToBottom => _stickToBottom;

  /// True during the 1-4 frames while an opened session is converging to its
  /// true `maxScrollExtent` so the UI can avoid flashing message #1.
  bool get isSettling => _isSettling;

  /// Ensures the list jumps cleanly to the bottom whenever a non-empty
  /// conversation is opened or switched to.
  ///
  /// Safe to call from `build()` — mutates settling state without notifying
  /// synchronously and schedules convergence in a post-frame callback.
  void syncSession(String? sessionKey, {required bool hasContent}) {
    if (_disposed) return;
    if (!hasContent) {
      _pinnedSessionKey = null;
      _stickToBottom = true;
      _isSettling = false;
      _settlePasses = 0;
      return;
    }
    final normalizedKey = sessionKey ?? '__active_unsaved__';
    if (_pinnedSessionKey == normalizedKey) return;

    _pinnedSessionKey = normalizedKey;
    _stickToBottom = true;
    _isUserDragging = false;
    _isSettling = true;
    _settlePasses = 0;
    _scheduleSettlePass();
  }

  /// Forces an immediate convergence to the bottom (no scroll animation).
  void jumpToBottomImmediately() {
    if (_disposed) return;
    _stickToBottom = true;
    _isUserDragging = false;
    _isSettling = true;
    _settlePasses = 0;
    _scheduleSettlePass();
  }

  /// Keeps the newest content in view, at most once per frame.
  ///
  /// When [force] is true (e.g. user sent a message or keyboard opened while
  /// stuck), re-enables sticking and scrolls to the bottom.
  void follow({bool force = false, bool animate = false}) {
    if (_disposed) return;
    if (force) {
      _stickToBottom = true;
    }
    if (!_stickToBottom || _isUserDragging || _followScheduled) return;
    if (_isSettling) {
      _scheduleSettlePass();
      return;
    }
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _followScheduled = false;
      if (_disposed || !_stickToBottom || _isUserDragging) return;
      final position = _activePosition;
      if (position == null) return;
      final target = position.maxScrollExtent;
      final distance = target - position.pixels;
      if (distance <= 0.5) return;
      if (animate && distance > 24) {
        position.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      } else {
        position.jumpTo(target);
      }
    });
  }

  /// Handles `ScrollNotification` from a `NotificationListener<ScrollNotification>`.
  bool handleScrollNotification(ScrollNotification notification) {
    if (_disposed || notification.depth != 0) return false;
    final metrics = notification.metrics;
    final distance = metrics.maxScrollExtent - metrics.pixels;

    if (notification is ScrollStartNotification) {
      if (notification.dragDetails != null) {
        _isUserDragging = true;
      }
    } else if (notification is UserScrollNotification) {
      if (notification.direction == ScrollDirection.forward) {
        // User is scrolling UP toward older messages.
        _stickToBottom = false;
        _finishSettling();
      } else if (notification.direction == ScrollDirection.reverse &&
          distance <= stickThreshold) {
        _stickToBottom = true;
      }
    } else if (notification is ScrollUpdateNotification) {
      if (notification.dragDetails != null) {
        _isUserDragging = true;
        final delta = notification.scrollDelta ?? 0.0;
        if (delta < 0) {
          // Actively dragging upward -> unstick immediately.
          _stickToBottom = false;
          _finishSettling();
        } else if (delta > 0 && distance <= stickThreshold) {
          _stickToBottom = true;
        }
      }
    } else if (notification is ScrollEndNotification) {
      _isUserDragging = false;
      if (!_isSettling && distance <= stickThreshold) {
        _stickToBottom = true;
      }
    }
    return false;
  }

  /// Handles `ScrollMetricsNotification` from a
  /// `NotificationListener<ScrollMetricsNotification>` so async-loading images
  /// or variable-height markdown expansions keep the list pinned when the user
  /// is at the bottom.
  bool handleScrollMetricsNotification(ScrollMetricsNotification notification) {
    if (_disposed || notification.depth != 0) return false;
    if (!_stickToBottom || _isUserDragging) return false;
    final metrics = notification.metrics;
    if (metrics.maxScrollExtent - metrics.pixels > 0.5) {
      if (_isSettling) {
        _scheduleSettlePass();
      } else {
        follow();
      }
    }
    return false;
  }

  ScrollPosition? get _activePosition =>
      scrollController.hasClients ? scrollController.positions.last : null;

  void _scheduleSettlePass() {
    if (_disposed || _settleScheduled) return;
    _settleScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _runSettlePass());
    WidgetsBinding.instance.scheduleFrame();
  }

  void _runSettlePass() {
    _settleScheduled = false;
    if (_disposed || !_isSettling || !_stickToBottom || _isUserDragging) {
      _finishSettling();
      return;
    }

    final position = _activePosition;
    if (position == null) {
      if (_settlePasses < maxInitialSettlePasses) {
        _settlePasses++;
        _scheduleSettlePass();
      } else {
        _finishSettling();
      }
      return;
    }

    final target = position.maxScrollExtent;
    final distance = target - position.pixels;
    if (distance > 0.5 && _settlePasses < maxInitialSettlePasses) {
      _settlePasses++;
      position.jumpTo(target);
      // Jumping can cause lazy SliverList children near the tail to lay out
      // and revise maxScrollExtent, so check again on the next frame.
      _scheduleSettlePass();
      return;
    }

    _finishSettling();
  }

  void _finishSettling() {
    if (!_isSettling) return;
    _isSettling = false;
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    scrollController.dispose();
    super.dispose();
  }
}
