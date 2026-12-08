import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../../design_system/pocket_design_tokens.dart';
import 'ascii_math_noise.dart';

/// Second-order damped spring for fluid puppy squash/stretch and UI element recoil.
class PuppySpring {
  PuppySpring({this.k = 220.0, this.d = 16.0});

  double x = 0.0;
  double v = 0.0;
  double target = 0.0;
  final double k;
  final double d;

  double step(double dt) {
    final f = (target - x) * k - v * d;
    v += f * dt;
    x += v * dt;
    if ((target - x).abs() < 0.0005 && v.abs() < 0.002) {
      x = target;
      v = 0.0;
    }
    return x;
  }

  void reset() {
    x = 0.0;
    v = 0.0;
    target = 0.0;
  }
}

/// Live geometry snapshot of Code screen elements (in stage-local coordinates)
/// so the puppy can organically interact with real UI controls without hardcoding
/// screen dimensions.
@immutable
class CodeScreenAnchors {
  const CodeScreenAnchors({
    this.titleRect,
    this.searchRect,
    this.menuRect,
    this.pillRect,
    this.emptyPromptRect,
    this.cardRect,
    this.fabRect,
  });

  final Rect? titleRect;
  final Rect? searchRect;
  final Rect? menuRect;
  final Rect? pillRect;
  final Rect? emptyPromptRect;
  final Rect? cardRect;
  final Rect? fabRect;
}

enum _PuppyState {
  sitLook,
  roam,
  goCodeJump,
  crouchJump,
  jumping,
  perchCode,
  goFab,
  sniffFab,
  peeing,
  shaking,
  goPawPill,
  pawingPill,
  goBoopHeader,
  boopingHeader,
  chaseToy,
  carryingToy,
  playBow,
  sleeping,
  fleeing,
}

enum _PuppyVisualPose { sit, side, sleep }

enum _PuppyMood { curious, happy, startled, cheeky, sleepy }

enum _ParticleKind { dust, pee, treat, zzz }

class _PuppyParticle {
  _PuppyParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.glyph,
    required this.kind,
    required this.life,
  }) : maxLife = life;

  double x;
  double y;
  double vx;
  double vy;
  final String glyph;
  final _ParticleKind kind;
  double life;
  final double maxLife;
}

class _PawPrint {
  _PawPrint({required this.x, required this.y});

  final double x;
  final double y;
  double life = 1.0;
}

class _FabDroplet {
  _FabDroplet({required this.dx, required this.dy});

  final double dx;
  final double dy;
  double life = 1.0;
}

class _DelayedImpulse {
  _DelayedImpulse({required this.delay, required this.action});

  double delay;
  final VoidCallback action;
}

/// Autonomous physics & spring-recoil controller for the interactive ASCII /
/// woven-bar puppy on Blorple's Code screen.
class InteractivePuppyController extends ChangeNotifier {
  InteractivePuppyController({this.anchorResolver});

  /// Resolves live UI widget bounds in the puppy stage's local coordinate space.
  CodeScreenAnchors Function()? anchorResolver;

  final math.Random _rng = math.Random();
  bool _seeded = false;
  double timeSec = 0.0;

  // Puppy kinematics
  double x = 200.0;
  double y = 500.0;
  double vx = 0.0;
  double vy = 0.0;
  int facing = 1;

  // Secondary spring motion
  final PuppySpring scaleX = PuppySpring(k: 240, d: 16);
  final PuppySpring scaleY = PuppySpring(k: 240, d: 16);
  final PuppySpring tiltSpring = PuppySpring(k: 160, d: 14);

  // Real UI component recoil springs
  final List<PuppySpring> titleY =
      List.generate(4, (_) => PuppySpring(k: 260, d: 15));
  final List<PuppySpring> titleRot =
      List.generate(4, (_) => PuppySpring(k: 240, d: 14));
  final PuppySpring pillY = PuppySpring(k: 240, d: 14);
  final PuppySpring pillRot = PuppySpring(k: 220, d: 13);
  final List<PuppySpring> emptyWordY =
      List.generate(4, (_) => PuppySpring(k: 190, d: 13));
  final List<PuppySpring> emptyWordRot =
      List.generate(4, (_) => PuppySpring(k: 180, d: 12));
  final PuppySpring fabY = PuppySpring(k: 260, d: 14);
  final PuppySpring fabRot = PuppySpring(k: 240, d: 12);
  final PuppySpring fabScale = PuppySpring(k: 280, d: 15);
  final PuppySpring searchY = PuppySpring(k: 260, d: 15);
  final PuppySpring searchRot = PuppySpring(k: 240, d: 13);
  final PuppySpring menuY = PuppySpring(k: 260, d: 15);

  bool fabPeedOn = false;
  double pillGlowTimer = 0.0;
  double searchGlowTimer = 0.0;

  bool get pillGlowing => pillGlowTimer > 0.0;
  bool get searchGlowing => searchGlowTimer > 0.0;

  // Animation phases & secondary physics
  double walkPhase = 0.0;
  double wagPhase = 0.0;
  double breathPhase = 0.0;
  double earAngle = 0.0;
  double earVel = 0.0;
  double earTwitchTimer = 3.4;
  double tagAngle = 0.0;
  double tagVel = 0.0;
  double headTilt = 0.0;
  double headTiltTarget = 0.0;

  // Parabolic jump state
  double jumpOffset = 0.0;
  double _jumpStartX = 0.0;
  double _jumpStartY = 0.0;
  double _jumpEndX = 0.0;
  double _jumpEndY = 0.0;
  double _jumpT = 0.0;
  double _jumpDur = 0.52;
  double _jumpPeak = 62.0;
  _PuppyState _jumpAfterState = _PuppyState.perchCode;

  // Brain state
  _PuppyState _state = _PuppyState.sitLook;
  _PuppyVisualPose _visualPose = _PuppyVisualPose.sit;
  double _stateTimer = 3.2;
  double _targetX = 200.0;
  double _targetY = 500.0;
  double peeLift = 0.0;
  double pawReach = 0.0;
  double bowAmt = 0.0;
  double sleepCurl = 0.0;
  double shakeAmt = 0.0;
  double pantTimer = 0.0;
  double _blinkTimer = 2.2;
  bool isBlinking = false;
  _PuppyMood _mood = _PuppyMood.curious;
  String emote = '';
  double _emoteTimer = 0.0;

  // Eye gaze & pointer state
  double gazeX = 200.0;
  double gazeY = 400.0;
  double _ptrX = 200.0;
  double _ptrY = 400.0;
  bool _ptrActive = false;

  // Cooldowns
  double _peeCooldown = 6.5;
  double _codeCooldown = 4.5;
  double _pawCooldown = 3.5;
  double _toyCooldown = 5.0;
  double _pawPrintTimer = 0.0;
  double _emptyBumpCooldown = 0.0;

  // </> chew toy physics
  double toyX = 200.0;
  double toyY = 360.0;
  double toyVx = 0.0;
  double toyVy = 0.0;
  double toyRot = 0.0;
  double toyVRot = 0.0;
  bool toyCarried = false;
  double toyPulse = 0.0;

  // Effects
  final List<_PuppyParticle> _particles = <_PuppyParticle>[];
  final List<_PawPrint> _pawPrints = <_PawPrint>[];
  final List<_FabDroplet> _fabDroplets = <_FabDroplet>[];
  final List<_DelayedImpulse> _delayedImpulses = <_DelayedImpulse>[];

  // Cached latest anchors for painting
  CodeScreenAnchors _lastAnchors = const CodeScreenAnchors();
  Size _lastSize = Size.zero;
  Rect? _cachedDotCardRect;
  Float32List _cachedDotPoints = Float32List(0);

  Float32List _ensureCardDots(Rect card) {
    if (_cachedDotCardRect == card && _cachedDotPoints.isNotEmpty) {
      return _cachedDotPoints;
    }
    _cachedDotCardRect = card;
    const stepX = 8.4;
    const stepY = 12.0;
    final cols = math.max(0, ((card.width - 18.0) / stepX).ceil());
    final rows = math.max(0, ((card.height - 20.0) / stepY).ceil());
    final coords = Float32List(cols * rows * 2);
    var idx = 0;
    for (var py = card.top + 12.0; py < card.bottom - 8.0; py += stepY) {
      for (var px = card.left + 10.0; px < card.right - 8.0; px += stepX) {
        if (idx + 1 < coords.length) {
          coords[idx++] = px;
          coords[idx++] = py;
        }
      }
    }
    _cachedDotPoints = idx == coords.length ? coords : coords.sublist(0, idx);
    return _cachedDotPoints;
  }

  void ensureSeeded(Size size) {
    if (_seeded || size.isEmpty) return;
    _seeded = true;
    _lastSize = size;
    final a = _resolveAnchors(size);
    _lastAnchors = a;
    final card = a.cardRect ??
        Rect.fromLTWH(12, 120, size.width - 24, size.height - 140);
    x = size.width * 0.50;
    y = asciiClamp(card.top + card.height * 0.62, 240.0, size.height - 110.0);
    _targetX = x;
    _targetY = y;
    gazeX = x;
    gazeY = y - 100.0;
    _resetToy(a, size);
  }

  void _resetToy(CodeScreenAnchors a, Size size) {
    final empty = a.emptyPromptRect;
    final card = a.cardRect;
    if (empty != null) {
      toyX = empty.center.dx;
      toyY = asciiClamp(
          empty.bottom + 28.0, card?.top ?? 180.0, size.height - 80.0);
    } else {
      toyX = size.width * 0.50;
      toyY = size.height * 0.48;
    }
    toyVx = 0.0;
    toyVy = 0.0;
    toyRot = 0.0;
    toyVRot = 0.0;
    toyCarried = false;
  }

  void resetUiSprings() {
    for (final s in titleY) {
      s.reset();
    }
    for (final s in titleRot) {
      s.reset();
    }
    pillY.reset();
    pillRot.reset();
    for (final s in emptyWordY) {
      s.reset();
    }
    for (final s in emptyWordRot) {
      s.reset();
    }
    fabY.reset();
    fabRot.reset();
    fabScale.reset();
    searchY.reset();
    searchRot.reset();
    menuY.reset();
    fabPeedOn = false;
    pillGlowTimer = 0.0;
    searchGlowTimer = 0.0;
  }

  CodeScreenAnchors _resolveAnchors(Size size) {
    final raw = anchorResolver?.call() ?? const CodeScreenAnchors();
    final fallbackCard = Rect.fromLTWH(12, 116, math.max(120, size.width - 24),
        math.max(200, size.height - 130));
    final fallbackFab =
        Rect.fromLTWH(size.width - 74, size.height - 74, 58, 58);
    return CodeScreenAnchors(
      titleRect: raw.titleRect,
      searchRect: raw.searchRect,
      menuRect: raw.menuRect,
      pillRect: raw.pillRect,
      emptyPromptRect: raw.emptyPromptRect,
      cardRect: raw.cardRect ?? fallbackCard,
      fabRect: raw.fabRect ?? fallbackFab,
    );
  }

  void _squashDog(double sxImpulse, double syImpulse) {
    scaleX.v += sxImpulse;
    scaleY.v += syImpulse;
  }

  void _setVisualPose(_PuppyVisualPose nextPose) {
    if (_visualPose != nextPose) {
      _visualPose = nextPose;
      _squashDog(1.6, -1.6);
    }
  }

  void _spawnParticle(
    double px,
    double py,
    double pvx,
    double pvy,
    String glyph,
    _ParticleKind kind, {
    double life = 0.85,
  }) {
    if (_particles.length > 96) {
      _particles.removeAt(0);
    }
    _particles.add(
      _PuppyParticle(
        x: px,
        y: py,
        vx: pvx,
        vy: pvy,
        glyph: glyph,
        kind: kind,
        life: life,
      ),
    );
  }

  void _impulseTitleWave(double dir) {
    for (var i = 0; i < titleY.length; i++) {
      final idx = i;
      _delayedImpulses.add(
        _DelayedImpulse(
          delay: idx * 0.038,
          action: () {
            titleY[idx].v += dir * 92.0;
            titleRot[idx].v += (idx.isEven ? -1.0 : 1.0) * 85.0;
          },
        ),
      );
    }
  }

  void _impulseEmptyWords(double originX, Rect emptyRect) {
    final wCount = emptyWordY.length;
    for (var i = 0; i < wCount; i++) {
      final wx = emptyRect.left + emptyRect.width * ((i + 0.5) / wCount);
      final dist = (wx - originX).abs();
      final falloff = asciiClamp(1.0 - dist / 140.0, 0.2, 1.0);
      emptyWordY[i].v -= 85.0 * falloff;
      emptyWordRot[i].v += (wx >= originX ? 1.0 : -1.0) * 70.0 * falloff;
    }
  }

  void commandSitAndLook() {
    _state = _PuppyState.sitLook;
    _stateTimer = 4.6 + _rng.nextDouble() * 2.0;
    vx = 0.0;
    vy = 0.0;
    peeLift = 0.0;
    pawReach = 0.0;
    sleepCurl = 0.0;
    bowAmt = 0.0;
    _mood = _PuppyMood.curious;
    headTiltTarget = (_rng.nextBool() ? 1.0 : -1.0) * 0.15;
    _setVisualPose(_PuppyVisualPose.sit);
    emote = '?';
    _emoteTimer = 1.1;
  }

  void commandPeeOnFab(CodeScreenAnchors a, Size size) {
    final fab = a.fabRect;
    if (fab == null) {
      commandSitAndLook();
      return;
    }
    _state = _PuppyState.goFab;
    _targetX =
        asciiClamp(fab.left - 58.0, 74.0, math.max(74.0, size.width - 94.0));
    _targetY = asciiClamp(
        fab.center.dy - 10.0, 210.0, math.max(210.0, size.height - 74.0));
    sleepCurl = 0.0;
    bowAmt = 0.0;
    pawReach = 0.0;
    _mood = _PuppyMood.curious;
    _setVisualPose(_PuppyVisualPose.side);
    emote = '~';
    _emoteTimer = 1.0;
  }

  void commandJumpOnCode(CodeScreenAnchors a, Size size) {
    final title = a.titleRect;
    if (title == null) {
      commandSitAndLook();
      return;
    }
    _state = _PuppyState.goCodeJump;
    _targetX = asciiClamp(
        title.center.dx + 14.0, 82.0, math.max(82.0, size.width - 82.0));
    _targetY = asciiClamp(
        title.bottom + 106.0, 180.0, math.max(180.0, size.height - 120.0));
    sleepCurl = 0.0;
    peeLift = 0.0;
    bowAmt = 0.0;
    _mood = _PuppyMood.happy;
    _setVisualPose(_PuppyVisualPose.side);
    emote = '↑';
    _emoteTimer = 0.9;
  }

  void commandPawPill(CodeScreenAnchors a, Size size) {
    final pill = a.pillRect;
    if (pill == null) {
      commandSitAndLook();
      return;
    }
    _state = _PuppyState.goPawPill;
    _targetX = asciiClamp(
        pill.center.dx + 6.0, 82.0, math.max(82.0, size.width - 82.0));
    _targetY = asciiClamp(
        pill.bottom + 66.0, 200.0, math.max(200.0, size.height - 96.0));
    sleepCurl = 0.0;
    peeLift = 0.0;
    bowAmt = 0.0;
    _mood = _PuppyMood.curious;
    _setVisualPose(_PuppyVisualPose.side);
    emote = '?';
    _emoteTimer = 0.9;
  }

  void commandThrowAndChaseToy(double tx, double ty,
      {bool enableHaptics = true}) {
    if (_lastSize.isEmpty) return;
    final a = _resolveAnchors(_lastSize);
    final card = a.cardRect!;
    final destX = asciiClamp(tx, 52.0, math.max(52.0, _lastSize.width - 52.0));
    final destY = asciiClamp(
      ty,
      card.top + 86.0,
      math.max(card.top + 86.0, _lastSize.height - 86.0),
    );
    toyCarried = false;
    final dx = destX - toyX;
    final dy = destY - toyY;
    toyVx = asciiClamp(dx * 3.2, -350.0, 350.0);
    toyVy = asciiClamp(dy * 3.2 - 110.0, -390.0, 260.0);
    toyVRot = (_rng.nextBool() ? 1.0 : -1.0) * (7.0 + _rng.nextDouble() * 6.0);

    _state = _PuppyState.chaseToy;
    sleepCurl = 0.0;
    peeLift = 0.0;
    pawReach = 0.0;
    bowAmt = 0.0;
    _mood = _PuppyMood.happy;
    _setVisualPose(_PuppyVisualPose.side);
    _squashDog(-1.4, 1.4);
    emote = '!';
    _emoteTimer = 0.9;
    if (enableHaptics) HapticFeedback.selectionClick();
    notifyListeners();
  }

  void commandNap() {
    _state = _PuppyState.sleeping;
    _stateTimer = 11.0 + _rng.nextDouble() * 4.0;
    vx = 0.0;
    vy = 0.0;
    peeLift = 0.0;
    pawReach = 0.0;
    bowAmt = 0.0;
    _mood = _PuppyMood.sleepy;
    _setVisualPose(_PuppyVisualPose.sleep);
    emote = 'zZ';
    _emoteTimer = 1.4;
  }

  void _beginAnticipationJump(
    double endX,
    double endY,
    double peak,
    _PuppyState afterState,
  ) {
    _state = _PuppyState.crouchJump;
    _stateTimer = 0.16;
    _jumpEndX = endX;
    _jumpEndY = endY;
    _jumpPeak = peak;
    _jumpAfterState = afterState;
    facing = endX >= x ? 1 : -1;
    _squashDog(2.6, -2.8);
  }

  void _launchJump() {
    _state = _PuppyState.jumping;
    _jumpStartX = x;
    _jumpStartY = y;
    _jumpT = 0.0;
    _jumpDur = 0.52;
    earVel += 10.5;
    _squashDog(-2.4, 3.0);
    for (var i = 0; i < 7; i++) {
      _spawnParticle(
        x + (_rng.nextDouble() - 0.5) * 28.0,
        y + 56.0,
        (_rng.nextDouble() - 0.5) * 42.0,
        -16.0 - _rng.nextDouble() * 20.0,
        '·',
        _ParticleKind.dust,
        life: 0.58,
      );
    }
  }

  void triggerFlee(Offset touchPos, {bool enableHaptics = true}) {
    if (_lastSize.isEmpty) return;
    if (enableHaptics) HapticFeedback.lightImpact();

    final dx = x - touchPos.dx;
    final dy = y - touchPos.dy;
    final dist = math.max(1.0, math.sqrt(dx * dx + dy * dy));
    final awayX = dx / dist;
    final awayY = dy / dist;

    const fleeDist = 230.0;
    _targetX = asciiClamp(
      x + awayX * fleeDist + (_rng.nextDouble() - 0.5) * 65.0,
      74.0,
      math.max(74.0, _lastSize.width - 78.0),
    );
    _targetY = asciiClamp(
      y + awayY * fleeDist + (_rng.nextDouble() - 0.5) * 65.0,
      180.0,
      math.max(180.0, _lastSize.height - 84.0),
    );
    _state = _PuppyState.fleeing;
    _stateTimer = 1.45;
    peeLift = 0.0;
    pawReach = 0.0;
    bowAmt = 0.0;
    sleepCurl = 0.0;
    jumpOffset = 0.0;
    pantTimer = 4.5;
    _mood = _PuppyMood.startled;
    _setVisualPose(_PuppyVisualPose.side);
    _squashDog(-2.8, 3.2);
    emote = '!?';
    _emoteTimer = 1.3;
    earVel += 12.0;
    fabPeedOn = false;
    fabScale.target = 0.0;

    if (toyCarried) {
      toyCarried = false;
      toyVx = -awayX * 88.0;
      toyVy = -75.0;
    }

    for (var i = 0; i < 12; i++) {
      _spawnParticle(
        x + (_rng.nextDouble() - 0.5) * 32.0,
        y + 56.0,
        -awayX * (45.0 + _rng.nextDouble() * 60.0) +
            (_rng.nextDouble() - 0.5) * 36.0,
        -16.0 - _rng.nextDouble() * 30.0,
        i.isEven ? '·' : '*',
        _ParticleKind.dust,
        life: 0.78,
      );
    }
    notifyListeners();
  }

  /// Handles raw pointer-down from the Code screen without competing in the
  /// gesture arena (so scrolling, sidebar swipes, and buttons keep working).
  void handlePointerDown(
    Offset localPos, {
    bool interactive = true,
    bool enableHaptics = true,
  }) {
    _ptrX = localPos.dx;
    _ptrY = localPos.dy;
    _ptrActive = true;
    if (!interactive) return;

    final dogVisualY = y - jumpOffset;
    final dist = math.sqrt(
      (localPos.dx - x) * (localPos.dx - x) +
          (localPos.dy - dogVisualY) * (localPos.dy - dogVisualY),
    );
    if (dist < 88.0) {
      triggerFlee(localPos, enableHaptics: enableHaptics);
    }
  }

  void handlePointerMove(
    Offset localPos, {
    required bool isDown,
    bool interactive = true,
    bool enableHaptics = true,
  }) {
    _ptrX = localPos.dx;
    _ptrY = localPos.dy;
    _ptrActive = true;
    if (!interactive || !isDown) return;

    final dogVisualY = y - jumpOffset;
    final dist = math.sqrt(
      (localPos.dx - x) * (localPos.dx - x) +
          (localPos.dy - dogVisualY) * (localPos.dy - dogVisualY),
    );
    if (dist < 82.0 && _state != _PuppyState.fleeing) {
      triggerFlee(localPos, enableHaptics: enableHaptics);
    }
  }

  /// Called when a quick tap completes on open card space (not a drag and not
  /// hitting a button/interactive element).
  void handleOpenSpaceTap(Offset localPos, {bool enableHaptics = true}) {
    final dogVisualY = y - jumpOffset;
    final dist = math.sqrt(
      (localPos.dx - x) * (localPos.dx - x) +
          (localPos.dy - dogVisualY) * (localPos.dy - dogVisualY),
    );
    if (dist < 92.0) return; // already triggered flee on pointer down
    commandThrowAndChaseToy(
      localPos.dx,
      localPos.dy,
      enableHaptics: enableHaptics,
    );
  }

  void handlePointerExit() {
    _ptrActive = false;
  }

  /// Startles the puppy if it is right next to a UI control the user tapped.
  void notifyControlTapped(Offset center, {bool enableHaptics = true}) {
    final dist = math.sqrt(
        (x - center.dx) * (x - center.dx) + (y - center.dy) * (y - center.dy));
    if (dist < 125.0) {
      triggerFlee(center, enableHaptics: enableHaptics);
    }
  }

  void handleTitleTapped({bool enableHaptics = true}) {
    if (_lastSize.isEmpty) return;
    final a = _resolveAnchors(_lastSize);
    final title = a.titleRect;
    if (title == null) return;
    final dist = math.sqrt((x - title.center.dx) * (x - title.center.dx) +
        (y - title.center.dy) * (y - title.center.dy));
    if (_state == _PuppyState.perchCode || dist < 105.0) {
      triggerFlee(title.center, enableHaptics: enableHaptics);
    } else {
      commandJumpOnCode(a, _lastSize);
      notifyListeners();
    }
  }

  void step(double dt, Size size) {
    if (size.isEmpty) return;
    _lastSize = size;
    ensureSeeded(size);
    timeSec += dt;

    final fw = size.width;
    final fh = size.height;
    final a = _resolveAnchors(size);
    _lastAnchors = a;
    final card = a.cardRect!;
    final fab = a.fabRect!;

    // Process delayed spring impulses (title letter wave)
    for (var i = _delayedImpulses.length - 1; i >= 0; i--) {
      final item = _delayedImpulses[i];
      item.delay -= dt;
      if (item.delay <= 0.0) {
        item.action();
        _delayedImpulses.removeAt(i);
      }
    }

    pillGlowTimer = math.max(0.0, pillGlowTimer - dt);
    searchGlowTimer = math.max(0.0, searchGlowTimer - dt);

    // --- Step "</>" Chew Toy ---
    toyPulse += dt * 4.2;
    if (toyCarried) {
      final mouthX = x + facing * 54.0;
      final mouthY = y - 26.0 - jumpOffset;
      toyX = toyX + (mouthX - toyX) * 0.48;
      toyY = toyY + (mouthY - toyY) * 0.48;
      toyRot = toyRot + (facing * 0.14 - toyRot) * 0.30;
    } else {
      toyX += toyVx * dt;
      toyY += toyVy * dt;
      toyRot += toyVRot * dt;
      final drag = math.exp(-3.4 * dt);
      toyVx *= drag;
      toyVy *= drag;
      toyVRot *= math.exp(-3.6 * dt);

      final minX = card.left + 20.0;
      final maxX = math.max(minX + 10.0, card.right - 20.0);
      final minY = card.top + 80.0;
      final maxY = math.max(minY + 10.0, fh - 48.0);
      if (toyX < minX) {
        toyX = minX;
        toyVx = toyVx.abs() * 0.72;
      } else if (toyX > maxX) {
        toyX = maxX;
        toyVx = -toyVx.abs() * 0.72;
      }
      if (toyY < minY) {
        toyY = minY;
        toyVy = toyVy.abs() * 0.72;
      } else if (toyY > maxY) {
        toyY = maxY;
        toyVy = -toyVy.abs() * 0.72;
      }
    }

    // --- Timers & Micro-Life ---
    breathPhase += dt * 2.5;
    _peeCooldown = math.max(0.0, _peeCooldown - dt);
    _codeCooldown = math.max(0.0, _codeCooldown - dt);
    _pawCooldown = math.max(0.0, _pawCooldown - dt);
    _toyCooldown = math.max(0.0, _toyCooldown - dt);
    pantTimer = math.max(0.0, pantTimer - dt);
    _emptyBumpCooldown = math.max(0.0, _emptyBumpCooldown - dt);

    earTwitchTimer -= dt;
    if (earTwitchTimer <= 0.0) {
      earTwitchTimer = 2.8 + _rng.nextDouble() * 4.0;
      earVel += (_rng.nextBool() ? 1.0 : -1.0) * 4.5;
    }

    _blinkTimer -= dt;
    if (_blinkTimer <= 0.0) {
      isBlinking = !isBlinking;
      _blinkTimer = isBlinking ? 0.13 : (2.2 + _rng.nextDouble() * 2.8);
    }

    if (_emoteTimer > 0.0) {
      _emoteTimer -= dt;
      if (_emoteTimer <= 0.0) emote = '';
    }

    // Smooth eye gaze + head tilt tracking
    final desiredGazeX =
        _ptrActive ? _ptrX : (_state == _PuppyState.chaseToy ? toyX : _targetX);
    final desiredGazeY =
        _ptrActive ? _ptrY : (_state == _PuppyState.chaseToy ? toyY : _targetY);
    final gazeK = 1.0 - math.exp(-9.0 * dt);
    gazeX += (desiredGazeX - gazeX) * gazeK;
    gazeY += (desiredGazeY - gazeY) * gazeK;

    if (_state == _PuppyState.sitLook || _state == _PuppyState.perchCode) {
      if (_ptrActive) {
        headTiltTarget = asciiClamp(((_ptrX - x) / 180.0) * 0.17, -0.19, 0.19);
      } else {
        headTiltTarget = math.sin(timeSec * 0.85) * 0.11;
      }
    } else {
      headTiltTarget = 0.0;
    }
    headTilt += (headTiltTarget - headTilt) * (1.0 - math.exp(-6.5 * dt));

    // --- Autonomous Decision Maker ---
    if (_state == _PuppyState.roam) {
      _stateTimer -= dt;
      if (_stateTimer <= 0.0) {
        final r = _rng.nextDouble();
        if (_peeCooldown <= 0.0 && a.fabRect != null) {
          commandPeeOnFab(a, size);
        } else if (_pawCooldown <= 0.0 && a.pillRect != null && r < 0.25) {
          commandPawPill(a, size);
        } else if (_codeCooldown <= 0.0 && a.titleRect != null && r < 0.44) {
          commandJumpOnCode(a, size);
        } else if (_toyCooldown <= 0.0 && r < 0.62) {
          _state = _PuppyState.chaseToy;
          _mood = _PuppyMood.happy;
          _setVisualPose(_PuppyVisualPose.side);
        } else if (r < 0.78) {
          commandSitAndLook();
        } else if (r < 0.88 && a.searchRect != null) {
          _state = _PuppyState.goBoopHeader;
          _mood = _PuppyMood.curious;
          _setVisualPose(_PuppyVisualPose.side);
          _targetX = asciiClamp(
            a.searchRect!.center.dx - 22.0,
            74.0,
            math.max(74.0, fw - 80.0),
          );
          _targetY = asciiClamp(
            a.searchRect!.bottom + 64.0,
            150.0,
            math.max(150.0, fh - 120.0),
          );
        } else if (r < 0.94) {
          commandNap();
        } else {
          _targetX = 76.0 + _rng.nextDouble() * math.max(60.0, fw - 156.0);
          _targetY = asciiClamp(
            card.top +
                110.0 +
                _rng.nextDouble() * math.max(100.0, card.height - 210.0),
            210.0,
            math.max(210.0, fh - 96.0),
          );
          _stateTimer = 2.4 + _rng.nextDouble() * 1.4;
          _setVisualPose(_PuppyVisualPose.side);
        }
      }
    }

    // --- Anticipation Crouch -> Spring Leap ---
    if (_state == _PuppyState.crouchJump) {
      _stateTimer -= dt;
      if (_stateTimer <= 0.0) {
        _launchJump();
      }
    } else if (_state == _PuppyState.jumping) {
      _jumpT += dt / _jumpDur;
      final t = asciiClamp(_jumpT, 0.0, 1.0);
      final easeT = asciiSmoothstep(0.0, 1.0, t);
      x = _jumpStartX + (_jumpEndX - _jumpStartX) * easeT;
      y = _jumpStartY + (_jumpEndY - _jumpStartY) * easeT;
      jumpOffset = math.sin(t * math.pi) * _jumpPeak;
      tiltSpring.target = (t < 0.5 ? -0.14 : 0.12) * facing;

      if (t >= 1.0) {
        jumpOffset = 0.0;
        tiltSpring.target = 0.0;
        _squashDog(2.8, -2.8);
        _state = _jumpAfterState;
        _stateTimer = 3.0;
        if (_state == _PuppyState.perchCode) {
          _setVisualPose(_PuppyVisualPose.sit);
          _mood = _PuppyMood.happy;
          _impulseTitleWave(1.0);
          emote = '♪';
          _emoteTimer = 1.4;
        } else if (_state == _PuppyState.sitLook) {
          _setVisualPose(_PuppyVisualPose.sit);
          _mood = _PuppyMood.curious;
        }
      }
    } else {
      tiltSpring.target = 0.0;
    }

    // --- Smooth Ground Steering & Arrival Deceleration ---
    final isGroundMoving = _state == _PuppyState.roam ||
        _state == _PuppyState.goFab ||
        _state == _PuppyState.goPawPill ||
        _state == _PuppyState.goCodeJump ||
        _state == _PuppyState.goBoopHeader ||
        _state == _PuppyState.chaseToy ||
        _state == _PuppyState.carryingToy ||
        _state == _PuppyState.fleeing;

    var moveSpeed = 0.0;
    if (isGroundMoving) {
      _setVisualPose(_PuppyVisualPose.side);
      if (_state == _PuppyState.chaseToy) {
        _targetX = toyX;
        _targetY = toyY;
      }
      final dx = _targetX - x;
      final dy = _targetY - y;
      final dist = math.sqrt(dx * dx + dy * dy);
      final maxSpd = switch (_state) {
        _PuppyState.fleeing => 315.0,
        _PuppyState.chaseToy => 205.0,
        _PuppyState.goFab => 128.0,
        _ => 108.0,
      };

      if (dist > 8.0) {
        final arrivalFactor = _state == _PuppyState.fleeing
            ? 1.0
            : asciiClamp(dist / 42.0, 0.25, 1.0);
        final spd = maxSpd * arrivalFactor;
        final desiredVx = (dx / dist) * spd;
        final desiredVy = (dy / dist) * spd;
        final accel = _state == _PuppyState.fleeing ? 16.0 : 8.5;
        final blend = 1.0 - math.exp(-accel * dt);
        vx += (desiredVx - vx) * blend;
        vy += (desiredVy - vy) * blend;
        x = asciiClamp(x + vx * dt, 44.0, math.max(44.0, fw - 44.0));
        y = asciiClamp(y + vy * dt, 92.0, math.max(92.0, fh - 56.0));

        tiltSpring.target = asciiClamp(vx / 1400.0, -0.14, 0.14);

        if (vx.abs() > 6.0) {
          final nf = vx >= 0 ? 1 : -1;
          if (nf != facing) {
            facing = nf;
            earVel += 7.5;
            tagVel += nf * 10.0;
          }
        }

        // Organic spring bump on empty-state text when puppy passes
        final emptyRect = a.emptyPromptRect;
        if (emptyRect != null &&
            _emptyBumpCooldown <= 0.0 &&
            (Offset(x, y) - emptyRect.center).distance < 58.0) {
          _emptyBumpCooldown = 1.4;
          _impulseEmptyWords(x, emptyRect);
        }
      } else {
        vx *= 0.55;
        vy *= 0.55;

        if (_state == _PuppyState.goFab) {
          _state = _PuppyState.sniffFab;
          _stateTimer = 0.85;
          facing = 1;
          emote = '~';
          _emoteTimer = 0.85;
          fabRot.v += 95.0;
        } else if (_state == _PuppyState.goPawPill) {
          _state = _PuppyState.pawingPill;
          _stateTimer = 2.4;
          facing = 1;
          _mood = _PuppyMood.curious;
          emote = '?';
          _emoteTimer = 1.4;
        } else if (_state == _PuppyState.goCodeJump) {
          final title = a.titleRect;
          if (title != null) {
            _beginAnticipationJump(
              title.center.dx,
              math.max(76.0, title.top + 8.0),
              54.0,
              _PuppyState.perchCode,
            );
          } else {
            commandSitAndLook();
          }
        } else if (_state == _PuppyState.goBoopHeader) {
          _state = _PuppyState.boopingHeader;
          _stateTimer = 1.6;
          facing = 1;
          searchY.v -= 115.0;
          searchRot.v -= 170.0;
          searchGlowTimer = 0.55;
          emote = '?';
          _emoteTimer = 1.2;
        } else if (_state == _PuppyState.chaseToy) {
          toyCarried = true;
          _state = _PuppyState.carryingToy;
          _targetX = asciiClamp(
            fw * 0.48 + (_rng.nextDouble() - 0.5) * 90.0,
            78.0,
            math.max(78.0, fw - 84.0),
          );
          _targetY = asciiClamp(
            fh * 0.62 + (_rng.nextDouble() - 0.5) * 80.0,
            260.0,
            math.max(260.0, fh - 115.0),
          );
          pantTimer = 4.5;
          _mood = _PuppyMood.happy;
          _squashDog(1.5, -1.5);
          emote = '♥';
          _emoteTimer = 1.3;
          for (var i = 0; i < 6; i++) {
            _spawnParticle(
              toyX,
              toyY,
              (_rng.nextDouble() - 0.5) * 52.0,
              -26.0 - _rng.nextDouble() * 28.0,
              '✦',
              _ParticleKind.treat,
              life: 0.65,
            );
          }
        } else if (_state == _PuppyState.carryingToy) {
          toyCarried = false;
          toyVx = facing * 60.0;
          toyVy = -28.0;
          toyVRot = facing * 5.5;
          _toyCooldown = 12.0;
          _state = _PuppyState.playBow;
          _stateTimer = 1.8;
          _mood = _PuppyMood.happy;
        } else if (_state == _PuppyState.fleeing) {
          for (var i = 0; i < 5; i++) {
            _spawnParticle(
              x + (_rng.nextDouble() - 0.5) * 20.0,
              y + 56.0,
              vx * 0.2,
              -12.0 - _rng.nextDouble() * 14.0,
              '·',
              _ParticleKind.dust,
              life: 0.55,
            );
          }
          _state = _PuppyState.sitLook;
          _stateTimer = 2.4;
          _mood = _PuppyMood.curious;
          _setVisualPose(_PuppyVisualPose.sit);
          emote = '...';
          _emoteTimer = 1.1;
        }
      }
      moveSpeed = math.sqrt(vx * vx + vy * vy);
    } else {
      final damp = math.exp(-12.0 * dt);
      vx *= damp;
      vy *= damp;
    }

    // Leave ground paw prints while walking
    if (moveSpeed > 28.0 && jumpOffset < 2.0) {
      _pawPrintTimer += dt * (moveSpeed / 85.0);
      if (_pawPrintTimer > 0.28) {
        _pawPrintTimer = 0.0;
        if (_pawPrints.length > 20) _pawPrints.removeAt(0);
        _pawPrints.add(
          _PawPrint(
            x: x + (_rng.nextDouble() - 0.5) * 14.0,
            y: y + 62.0 + (_rng.nextDouble() - 0.5) * 4.0,
          ),
        );
      }
    }

    // --- Stationary Component-Interaction States ---
    if (_state == _PuppyState.sitLook) {
      _setVisualPose(_PuppyVisualPose.sit);
      _stateTimer -= dt;
      if (_stateTimer <= 0.0) {
        _state = _PuppyState.roam;
        _stateTimer = 0.5;
        _targetX = 80.0 + _rng.nextDouble() * math.max(60.0, fw - 164.0);
        _targetY = asciiClamp(
          card.top +
              120.0 +
              _rng.nextDouble() * math.max(100.0, card.height - 230.0),
          220.0,
          math.max(220.0, fh - 110.0),
        );
      }
    } else if (_state == _PuppyState.perchCode) {
      _setVisualPose(_PuppyVisualPose.sit);
      _stateTimer -= dt;
      if (_stateTimer <= 0.0) {
        _codeCooldown = 16.0;
        _impulseTitleWave(-1.0);
        _beginAnticipationJump(
          asciiClamp(fw * 0.50, 84.0, math.max(84.0, fw - 84.0)),
          asciiClamp(card.top + 225.0, 280.0, math.max(280.0, fh - 160.0)),
          48.0,
          _PuppyState.sitLook,
        );
      }
    } else if (_state == _PuppyState.pawingPill) {
      _stateTimer -= dt;
      final prevBat = math.sin((timeSec - dt) * 8.6);
      final bat = math.sin(timeSec * 8.6);
      pawReach = asciiClamp(0.60 + bat * 0.40, 0.0, 1.0);
      if (prevBat <= 0.85 && bat > 0.85) {
        pillY.v -= 110.0;
        pillRot.v -= 65.0;
        pillGlowTimer = 0.34;
        final pr = a.pillRect;
        if (pr != null) {
          _spawnParticle(
            pr.center.dx + 12.0,
            pr.center.dy,
            (_rng.nextDouble() - 0.5) * 35.0,
            -24.0,
            '✦',
            _ParticleKind.treat,
            life: 0.55,
          );
        }
      }
      if (_stateTimer <= 0.0) {
        pawReach = 0.0;
        _pawCooldown = 14.0;
        _state = _PuppyState.roam;
        _stateTimer = 0.8;
      }
    } else if (_state == _PuppyState.boopingHeader) {
      _stateTimer -= dt;
      pawReach = asciiClamp(0.55 + math.sin(timeSec * 7.5) * 0.35, 0.0, 1.0);
      if (_stateTimer <= 0.0) {
        pawReach = 0.0;
        _state = _PuppyState.roam;
        _stateTimer = 0.7;
        _targetX = fw * 0.50;
        _targetY = fh * 0.58;
      }
    } else if (_state == _PuppyState.sniffFab) {
      _stateTimer -= dt;
      if (_rng.nextDouble() < dt * 7.0) {
        _spawnParticle(x + 42.0, y - 12.0, 16.0, -14.0, '~', _ParticleKind.dust,
            life: 0.5);
      }
      if (_stateTimer <= 0.0) {
        _state = _PuppyState.peeing;
        _stateTimer = 2.7;
        facing = -1; // pivots left so lifted hind leg aims cleanly at "+" FAB
        _mood = _PuppyMood.cheeky;
        _squashDog(1.4, -1.4);
      }
    } else if (_state == _PuppyState.peeing) {
      _stateTimer -= dt;
      peeLift = asciiClamp(peeLift + dt * 4.5, 0.0, 1.0);
      if (peeLift > 0.60 && _rng.nextDouble() < dt * 32.0) {
        final hipX = x - facing * 24.0;
        final hipY = y + 20.0;
        final aimDx = fab.center.dx - hipX;
        final aimDy = fab.center.dy - hipY;
        _spawnParticle(
          hipX,
          hipY,
          aimDx * 2.15 + (_rng.nextDouble() - 0.5) * 16.0,
          aimDy * 1.4 - 44.0 + (_rng.nextDouble() - 0.5) * 12.0,
          _rng.nextBool() ? '·' : ':',
          _ParticleKind.pee,
          life: 0.50,
        );
        fabPeedOn = true;
        fabRot.v += math.sin(timeSec * 28.0) * 32.0;
        fabScale.target = 0.04;
        if (_fabDroplets.length < 10 && _rng.nextDouble() < 0.25) {
          final ang = _rng.nextDouble() * math.pi * 2.0;
          _fabDroplets.add(
            _FabDroplet(dx: math.cos(ang) * 26.0, dy: math.sin(ang) * 26.0),
          );
        }
      }
      if (_stateTimer <= 0.0) {
        _state = _PuppyState.shaking;
        _stateTimer = 0.88;
        _peeCooldown = 16.0;
        _mood = _PuppyMood.happy;
        fabPeedOn = false;
        fabScale.target = 0.0;
        fabRot.v += 280.0;
      }
    } else if (_state == _PuppyState.shaking) {
      _stateTimer -= dt;
      peeLift = asciiClamp(peeLift - dt * 5.2, 0.0, 1.0);
      shakeAmt = math.sin(timeSec * 48.0) * (_stateTimer / 0.88);
      earVel = math.sin(timeSec * 48.0) * 11.0;
      tagVel = math.sin(timeSec * 48.0) * 14.0;
      if (_rng.nextDouble() < dt * 20.0) {
        final ang = _rng.nextDouble() * math.pi * 2.0;
        _spawnParticle(
          x,
          y,
          math.cos(ang) * 78.0,
          math.sin(ang) * 58.0 - 22.0,
          '·',
          _ParticleKind.dust,
          life: 0.44,
        );
      }
      if (_stateTimer <= 0.0) {
        shakeAmt = 0.0;
        commandSitAndLook();
        _stateTimer = 2.4;
      }
    } else if (_state == _PuppyState.playBow) {
      _stateTimer -= dt;
      bowAmt = asciiClamp(bowAmt + dt * 5.5, 0.0, 1.0);
      if (_stateTimer <= 0.0) {
        _state = _PuppyState.roam;
        _stateTimer = 1.0;
      }
    } else if (_state == _PuppyState.sleeping) {
      _setVisualPose(_PuppyVisualPose.sleep);
      _stateTimer -= dt;
      sleepCurl = asciiClamp(sleepCurl + dt * 2.5, 0.0, 1.0);
      if (_rng.nextDouble() < dt * 1.8) {
        _spawnParticle(
          x + 22.0,
          y - 10.0,
          6.0 + _rng.nextDouble() * 6.0,
          -19.0,
          _rng.nextBool() ? 'z' : 'Z',
          _ParticleKind.zzz,
          life: 1.45,
        );
      }
      if (_stateTimer <= 0.0) {
        sleepCurl = 0.0;
        commandSitAndLook();
      }
    } else {
      peeLift = asciiClamp(peeLift - dt * 5.0, 0.0, 1.0);
      pawReach = asciiClamp(pawReach - dt * 5.0, 0.0, 1.0);
      bowAmt = asciiClamp(bowAmt - dt * 5.0, 0.0, 1.0);
      sleepCurl = asciiClamp(sleepCurl - dt * 4.0, 0.0, 1.0);
    }

    // Step secondary puppy springs
    final earTarget =
        moveSpeed > 12.0 ? math.sin(walkPhase).abs() * 0.20 : 0.02;
    earVel += ((earTarget - earAngle) * 90.0 - earVel * 9.5) * dt;
    earAngle += earVel * dt;

    final tagTarget = asciiClamp(-vx * 0.0022, -0.55, 0.55);
    tagVel += ((tagTarget - tagAngle) * 110.0 - tagVel * 8.0) * dt;
    tagAngle += tagVel * dt;

    scaleX.step(dt);
    scaleY.step(dt);
    tiltSpring.step(dt);

    walkPhase += dt * (moveSpeed > 8.0 ? (6.4 + moveSpeed * 0.068) : 0.0);
    final wagFreq = _state == _PuppyState.sleeping
        ? 1.0
        : ((_state == _PuppyState.playBow ||
                _state == _PuppyState.perchCode ||
                _state == _PuppyState.peeing ||
                _state == _PuppyState.sitLook ||
                toyCarried)
            ? 13.0
            : (moveSpeed > 12.0 ? 11.2 : 6.0));
    wagPhase += dt * wagFreq;

    for (var i = _particles.length - 1; i >= 0; i--) {
      final p = _particles[i];
      p.life -= dt;
      if (p.kind == _ParticleKind.pee) p.vy += 245.0 * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.life <= 0.0) _particles.removeAt(i);
    }
    for (var i = _pawPrints.length - 1; i >= 0; i--) {
      _pawPrints[i].life -= dt * 0.20;
      if (_pawPrints[i].life <= 0.0) _pawPrints.removeAt(i);
    }
    for (var i = _fabDroplets.length - 1; i >= 0; i--) {
      _fabDroplets[i].life -= dt * 0.26;
      if (_fabDroplets[i].life <= 0.0) _fabDroplets.removeAt(i);
    }

    // Step all UI recoil springs
    for (final s in titleY) {
      s.step(dt);
    }
    for (final s in titleRot) {
      s.step(dt);
    }
    pillY.step(dt);
    pillRot.step(dt);
    for (final s in emptyWordY) {
      s.step(dt);
    }
    for (final s in emptyWordRot) {
      s.step(dt);
    }
    fabY.step(dt);
    fabRot.step(dt);
    fabScale.step(dt);
    searchY.step(dt);
    searchRot.step(dt);
    menuY.step(dt);

    notifyListeners();
  }
}

/// Full-stage interactive woven-bar ASCII puppy canvas for the Code screen.
///
/// Automatically sleeps its ticker when off-route, backgrounded, or when
/// system `disableAnimations` is enabled. Renders non-blocking (`IgnorePointer`)
/// so Code screen controls, lists, and drawers never lose touch input.
class InteractivePuppyCanvas extends StatefulWidget {
  const InteractivePuppyCanvas({
    super.key,
    this.controller,
    this.dimmedForSessions = false,
    this.paintCardDots = true,
  });

  final InteractivePuppyController? controller;
  final bool dimmedForSessions;
  final bool paintCardDots;

  @override
  State<InteractivePuppyCanvas> createState() => _InteractivePuppyCanvasState();
}

class _InteractivePuppyCanvasState extends State<InteractivePuppyCanvas>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late InteractivePuppyController _internalController;
  late final Ticker _ticker;
  final _PuppySpriteBuffer _spriteBuffer = _PuppySpriteBuffer();

  Duration _lastElapsed = Duration.zero;
  double _pendingDt = 0.0;
  static const double _frameInterval = 1 / 30;
  Size _lastSize = Size.zero;
  bool _seedScheduled = false;
  bool _appResumed = true;
  bool _reduceMotion = false;
  bool _routeActive = true;

  InteractivePuppyController get _ctrl =>
      widget.controller ?? _internalController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _internalController = InteractivePuppyController();
    _ticker = createTicker(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _routeActive = ModalRoute.of(context)?.isCurrent ?? true;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant InteractivePuppyCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dimmedForSessions && !oldWidget.dimmedForSessions) {
      _ctrl.resetUiSprings();
    }
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = _appResumed &&
        !_reduceMotion &&
        _routeActive &&
        !widget.dimmedForSessions;
    if (shouldRun && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _pendingDt = 0.0;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    final routeCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (routeCurrent != _routeActive) {
      _routeActive = routeCurrent;
      if (!_routeActive) {
        _ticker.stop();
        return;
      }
    }

    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
            .clamp(0.001, 0.04);
    _lastElapsed = elapsed;
    _pendingDt += dt;
    if (_pendingDt < _frameInterval) return;
    final step = _pendingDt.clamp(0.001, 0.05);
    _pendingDt = 0.0;
    if (!_lastSize.isEmpty) {
      _ctrl.step(step, _lastSize);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _internalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final skyAccent =
        tokens.jacket(PocketToolJacketTone.contactsSky).jacketColor;

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: widget.dimmedForSessions ? 0.16 : 1.0,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final nextSize = Size(
              constraints.maxWidth.isFinite ? constraints.maxWidth : 404.0,
              constraints.maxHeight.isFinite ? constraints.maxHeight : 820.0,
            );
            _lastSize = nextSize;
            if (!_seedScheduled) {
              _seedScheduled = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _seedScheduled = false;
                if (!mounted) return;
                _ctrl.ensureSeeded(_lastSize);
              });
            }

            return RepaintBoundary(
              child: CustomPaint(
                size: nextSize,
                painter: _InteractivePuppyPainter(
                  controller: _ctrl,
                  buffer: _spriteBuffer,
                  colors: colors,
                  tokens: tokens,
                  skyAccent: skyAccent,
                  isDark: isDark,
                  paintCardDots: widget.paintCardDots,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

// =============================================================================
// ZERO-ALLOCATION SOFTWARE SHADED SPRITE BUFFER (64 x 36 -> 240 x 240 SPACE)
// =============================================================================

/// Evaluates the HTML's 240x240 vector puppy poses directly into the woven-bar
/// sampling grid with 3D radial luminance, material tags, and specular glints.
///
/// Channel encoding per cell `[lum, matTag, sparkle, alpha]`:
/// - `matTag = 0`: cream/white fur
/// - `matTag = 45`: dappled coat marking
/// - `matTag = 85`: velvety floppy hound ear
/// - `matTag = 130`: dark eye, eyebrow, or wet button nose
/// - `matTag = 175`: sky-blue collar
/// - `matTag = 210`: metallic gold collar tag
/// - `matTag = 245`: coral panting tongue
class _PuppySpriteBuffer {
  static const int cols = 62;
  static const int rows = 34;
  static const double spaceSize = 240.0;

  final Uint8List data = Uint8List(cols * rows * 4);
  bool mirrorX = false;

  // Reusable polygon scratch buffers (zero per-frame heap allocations)
  final List<double> _polyX = <double>[];
  final List<double> _polyY = <double>[];

  void clear() {
    data.fillRange(0, data.length, 0);
    mirrorX = false;
  }

  @pragma('vm:prefer-inline')
  double _mapX(double x) => mirrorX ? (spaceSize - x) : x;

  @pragma('vm:prefer-inline')
  void _writePixel(int c, int r, int lum, int matTag, int sparkle) {
    final idx = (r * cols + c) * 4;
    data[idx] = lum.clamp(0, 255);
    data[idx + 1] = matTag;
    data[idx + 2] = sparkle;
    data[idx + 3] = 255;
  }

  void fillShadedEllipse(
    double cx,
    double cy,
    double rx,
    double ry,
    int lumCenter,
    int lumEdge, {
    int matTag = 0,
    int sparkle = 0,
    double rotation = 0.0,
    double? gradR,
  }) {
    final mcx = _mapX(cx);
    final rot = mirrorX ? -rotation : rotation;
    final cosR = math.cos(-rot);
    final sinR = math.sin(-rot);
    final maxR = math.max(rx, ry);
    final rOuter = gradR ?? maxR;
    final gcx = mcx - rOuter * 0.24 * (mirrorX ? -1.0 : 1.0);
    final gcy = cy - rOuter * 0.28;

    final cMin = (((mcx - maxR) / spaceSize) * cols).floor().clamp(0, cols - 1);
    final cMax = (((mcx + maxR) / spaceSize) * cols).ceil().clamp(0, cols - 1);
    final rMin = (((cy - maxR) / spaceSize) * rows).floor().clamp(0, rows - 1);
    final rMax = (((cy + maxR) / spaceSize) * rows).ceil().clamp(0, rows - 1);

    final invRx = 1.0 / math.max(0.5, rx);
    final invRy = 1.0 / math.max(0.5, ry);

    for (var r = rMin; r <= rMax; r++) {
      final sy = ((r + 0.5) / rows) * spaceSize;
      final dy = sy - cy;
      for (var c = cMin; c <= cMax; c++) {
        final sx = ((c + 0.5) / cols) * spaceSize;
        final dx = sx - mcx;
        final lx = (dx * cosR - dy * sinR) * invRx;
        final ly = (dx * sinR + dy * cosR) * invRy;
        if (lx * lx + ly * ly <= 1.0) {
          final gd =
              math.sqrt((sx - gcx) * (sx - gcx) + (sy - gcy) * (sy - gcy));
          final t = ((gd - rOuter * 0.06) / math.max(1.0, rOuter * 0.94))
              .clamp(0.0, 1.0);
          final lum = (lumCenter + (lumEdge - lumCenter) * t).round();
          _writePixel(c, r, lum, matTag, sparkle);
        }
      }
    }
  }

  void fillShadedRoundRect(
    double x,
    double y,
    double w,
    double h,
    double radius,
    int lumTop,
    int lumBottom, {
    int matTag = 0,
    bool radial = false,
  }) {
    final mx = mirrorX ? (spaceSize - (x + w)) : x;
    final rad = math.min(radius, math.min(w * 0.5, h * 0.5));
    final halfW = w * 0.5;
    final halfH = h * 0.5;
    final cx = mx + halfW;
    final cy = y + halfH;
    final gcx = cx - halfW * 0.24;
    final gcy = cy - halfH * 0.28;
    final rOuter = math.max(halfW, halfH) * 1.2;

    final cMin = ((mx / spaceSize) * cols).floor().clamp(0, cols - 1);
    final cMax = (((mx + w) / spaceSize) * cols).ceil().clamp(0, cols - 1);
    final rMin = ((y / spaceSize) * rows).floor().clamp(0, rows - 1);
    final rMax = (((y + h) / spaceSize) * rows).ceil().clamp(0, rows - 1);

    for (var r = rMin; r <= rMax; r++) {
      final sy = ((r + 0.5) / rows) * spaceSize;
      for (var c = cMin; c <= cMax; c++) {
        final sx = ((c + 0.5) / cols) * spaceSize;
        final qx = (sx - cx).abs() - (halfW - rad);
        final qy = (sy - cy).abs() - (halfH - rad);
        final ox = math.max(qx, 0.0);
        final oy = math.max(qy, 0.0);
        if (ox * ox + oy * oy <= rad * rad) {
          final double t;
          if (radial) {
            final gd =
                math.sqrt((sx - gcx) * (sx - gcx) + (sy - gcy) * (sy - gcy));
            t = (gd / math.max(1.0, rOuter)).clamp(0.0, 1.0);
          } else {
            t = ((sy - y) / math.max(1.0, h)).clamp(0.0, 1.0);
          }
          final lum = (lumTop + (lumBottom - lumTop) * t).round();
          _writePixel(c, r, lum, matTag, 0);
        }
      }
    }
  }

  void _beginPoly() {
    _polyX.clear();
    _polyY.clear();
  }

  void _addCubicToPoly(
    double x0,
    double y0,
    double cx1,
    double cy1,
    double cx2,
    double cy2,
    double x1,
    double y1, {
    int steps = 10,
  }) {
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final mt = 1.0 - t;
      final px = mt * mt * mt * x0 +
          3 * mt * mt * t * cx1 +
          3 * mt * t * t * cx2 +
          t * t * t * x1;
      final py = mt * mt * mt * y0 +
          3 * mt * mt * t * cy1 +
          3 * mt * t * t * cy2 +
          t * t * t * y1;
      _polyX.add(_mapX(px));
      _polyY.add(py);
    }
  }

  void _fillCurrentPoly(
    double gradCx,
    double gradCy,
    double gradR,
    int lumCenter,
    int lumEdge, {
    int matTag = 0,
  }) {
    final n = _polyX.length;
    if (n < 3) return;
    var minX = _polyX[0], maxX = _polyX[0];
    var minY = _polyY[0], maxY = _polyY[0];
    for (var i = 1; i < n; i++) {
      final px = _polyX[i];
      final py = _polyY[i];
      if (px < minX) minX = px;
      if (px > maxX) maxX = px;
      if (py < minY) minY = py;
      if (py > maxY) maxY = py;
    }

    final gcx = _mapX(gradCx) - gradR * 0.24 * (mirrorX ? -1.0 : 1.0);
    final gcy = gradCy - gradR * 0.28;

    final cMin = ((minX / spaceSize) * cols).floor().clamp(0, cols - 1);
    final cMax = ((maxX / spaceSize) * cols).ceil().clamp(0, cols - 1);
    final rMin = ((minY / spaceSize) * rows).floor().clamp(0, rows - 1);
    final rMax = ((maxY / spaceSize) * rows).ceil().clamp(0, rows - 1);

    for (var r = rMin; r <= rMax; r++) {
      final sy = ((r + 0.5) / rows) * spaceSize;
      for (var c = cMin; c <= cMax; c++) {
        final sx = ((c + 0.5) / cols) * spaceSize;
        var inside = false;
        for (var i = 0, j = n - 1; i < n; j = i++) {
          final yi = _polyY[i], yj = _polyY[j];
          if ((yi > sy) != (yj > sy)) {
            final xi = _polyX[i], xj = _polyX[j];
            if (sx < (xj - xi) * (sy - yi) / (yj - yi) + xi) {
              inside = !inside;
            }
          }
        }
        if (inside) {
          final gd =
              math.sqrt((sx - gcx) * (sx - gcx) + (sy - gcy) * (sy - gcy));
          final t = ((gd - gradR * 0.06) / math.max(1.0, gradR * 0.94))
              .clamp(0.0, 1.0);
          final lum = (lumCenter + (lumEdge - lumCenter) * t).round();
          _writePixel(c, r, lum, matTag, 0);
        }
      }
    }
  }

  void _stampDisk(double cx, double cy, double rad, int lum, int matTag) {
    final cMin = (((cx - rad) / spaceSize) * cols).floor().clamp(0, cols - 1);
    final cMax = (((cx + rad) / spaceSize) * cols).ceil().clamp(0, cols - 1);
    final rMin = (((cy - rad) / spaceSize) * rows).floor().clamp(0, rows - 1);
    final rMax = (((cy + rad) / spaceSize) * rows).ceil().clamp(0, rows - 1);
    final r2 = rad * rad;
    for (var r = rMin; r <= rMax; r++) {
      final sy = ((r + 0.5) / rows) * spaceSize;
      final dy = sy - cy;
      for (var c = cMin; c <= cMax; c++) {
        final sx = ((c + 0.5) / cols) * spaceSize;
        final dx = sx - cx;
        if (dx * dx + dy * dy <= r2) {
          _writePixel(c, r, lum, matTag, 0);
        }
      }
    }
  }

  void strokeQuadBezier(
    double x0,
    double y0,
    double cx,
    double cy,
    double x1,
    double y1,
    double width,
    int lum, {
    int matTag = 0,
    int steps = 16,
  }) {
    final rad = math.max(2.0, width * 0.5);
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final mt = 1.0 - t;
      final px = mt * mt * x0 + 2 * mt * t * cx + t * t * x1;
      final py = mt * mt * y0 + 2 * mt * t * cy + t * t * y1;
      _stampDisk(_mapX(px), py, rad, lum, matTag);
    }
  }

  void strokeArc(
    double cx,
    double cy,
    double r,
    double startA,
    double endA,
    double width,
    int lum, {
    int matTag = 0,
    int steps = 16,
  }) {
    final rad = math.max(2.0, width * 0.5);
    for (var i = 0; i <= steps; i++) {
      final a = startA + (endA - startA) * (i / steps);
      final px = cx + math.cos(a) * r;
      final py = cy + math.sin(a) * r;
      _stampDisk(_mapX(px), py, rad, lum, matTag);
    }
  }

  void drawPawWithToes(double cx, double cy, double rx, double ry, int lum) {
    fillShadedEllipse(cx, cy, rx, ry, lum, math.max(60, lum - 28));
    final toeLum = math.max(40, lum - 75);
    final lx1 = cx - rx * 0.34;
    final lx2 = cx + rx * 0.34;
    strokeQuadBezier(
      lx1,
      cy + ry * 0.1,
      lx1,
      cy + ry * 0.5,
      lx1,
      cy + ry * 0.85,
      3.0,
      toeLum,
      steps: 4,
    );
    strokeQuadBezier(
      lx2,
      cy + ry * 0.1,
      lx2,
      cy + ry * 0.5,
      lx2,
      cy + ry * 0.85,
      3.0,
      toeLum,
      steps: 4,
    );
  }

  void drawLimbBezier(
    double x0,
    double y0,
    double cx,
    double cy,
    double x1,
    double y1,
    double w0,
    double w1,
    int lum,
    double facingSign,
  ) {
    strokeQuadBezier(x0, y0, cx, cy, x1, y1, (w0 + w1) * 0.5, lum, steps: 14);
    drawPawWithToes(
      x1 + 4.5 * facingSign,
      y1 + 2.0,
      w1 * 0.92,
      w1 * 0.56,
      math.min(255, lum + 18),
    );
  }

  // Transform helper for sitting head tilt
  Offset _rotPt(double ox, double oy, double lx, double ly, double cosT,
          double sinT) =>
      Offset(ox + lx * cosT - ly * sinT, oy + lx * sinT + ly * cosT);

  // =========================================================================
  // POSE 1: Front-3/4 Sitting Puppy Portrait
  // =========================================================================
  void drawSittingPuppy(
    InteractivePuppyController dog,
    double gazeNormX,
    double gazeNormY,
  ) {
    clear();
    final breath = math.sin(dog.breathPhase) * 1.8;
    final wag = math.sin(dog.wagPhase) * 14.0;
    final earBounce = math.sin(dog.timeSec * 2.4) * 3.0 + dog.earAngle * 32.0;

    // 1. Fluffy wagging tail peeking right
    strokeQuadBezier(154, 178, 190, 184 + wag * 0.4, 204, 156 + wag, 16, 190);

    // 2. Tucked back paws
    drawPawWithToes(102, 208, 15, 10, 158);
    drawPawWithToes(160, 208, 15, 10, 158);

    // 3. Pear-shaped seated body + dappled shoulder spot + fluffy chest ruff
    fillShadedEllipse(120, 158 + breath * 0.4, 51, 56, 246, 140, gradR: 64);
    fillShadedEllipse(148, 146 + breath * 0.4, 18, 22, 182, 166,
        matTag: 45, rotation: 0.35);
    fillShadedEllipse(120, 138 + breath * 0.4, 32, 34, 255, 198, gradR: 38);

    // 4. Tall front legs + articulated toes
    fillShadedRoundRect(81, 148, 21, 74, 10, 248, 202);
    fillShadedRoundRect(138, 148, 21, 74, 10, 248, 202);
    drawPawWithToes(87, 222, 17, 10, 254);
    drawPawWithToes(153, 222, 17, 10, 254);

    // 5. Sky-blue collar + swinging gold tag
    strokeArc(120, 101, 31, 0.55, math.pi - 0.55, 10, 225, matTag: 175);
    final tagX = 120.0 + math.sin(dog.tagAngle) * 12.0;
    final tagY = 136.0 + math.cos(dog.tagAngle) * 4.0;
    fillShadedEllipse(tagX, tagY, 6.2, 6.2, 245, 225, matTag: 210);

    // 6. Tilting expressive head + swept floppy hound ears
    final ox = 120.0;
    final oy = 88.0 + breath * 0.6;
    final cosT = math.cos(dog.headTilt);
    final sinT = math.sin(dog.headTilt);
    Offset pt(double lx, double ly) => _rotPt(ox, oy, lx, ly, cosT, sinT);

    // Left floppy ear
    {
      final p0 = pt(-28, -24);
      final c1 = pt(-64, -32 - earBounce * 0.5);
      final c2 = pt(-88, -6 - earBounce);
      final p1 = pt(-72, 18 - earBounce * 0.4);
      final c3 = pt(-58, 30);
      final c4 = pt(-36, 16);
      final p2 = pt(-32, -5);
      final gc = pt(-58, -8);
      _beginPoly();
      _polyX.add(p0.dx);
      _polyY.add(p0.dy);
      _addCubicToPoly(p0.dx, p0.dy, c1.dx, c1.dy, c2.dx, c2.dy, p1.dx, p1.dy);
      _addCubicToPoly(p1.dx, p1.dy, c3.dx, c3.dy, c4.dx, c4.dy, p2.dx, p2.dy);
      _fillCurrentPoly(gc.dx, gc.dy, 40, 214, 118, matTag: 85);
    }

    // Right floppy ear (swept long down-right)
    {
      final p0 = pt(28, -22);
      final c1 = pt(62, -16);
      final c2 = pt(92, 18 + earBounce);
      final p1 = pt(78, 46 + earBounce * 0.6);
      final c3 = pt(62, 58);
      final c4 = pt(40, 40);
      final p2 = pt(32, 8);
      final gc = pt(60, 16);
      _beginPoly();
      _polyX.add(p0.dx);
      _polyY.add(p0.dy);
      _addCubicToPoly(p0.dx, p0.dy, c1.dx, c1.dy, c2.dx, c2.dy, p1.dx, p1.dy);
      _addCubicToPoly(p1.dx, p1.dy, c3.dx, c3.dy, c4.dx, c4.dy, p2.dx, p2.dy);
      _fillCurrentPoly(gc.dx, gc.dy, 46, 214, 118, matTag: 85);
    }

    // Sculpted cranium + cute brow spot + fluffy cheeks
    final headC = pt(0, -6);
    fillShadedEllipse(headC.dx, headC.dy, 41, 37, 255, 174,
        rotation: dog.headTilt, gradR: 48);
    final spotC = pt(-18, -10);
    fillShadedEllipse(spotC.dx, spotC.dy, 14, 12, 190, 176,
        matTag: 45, rotation: dog.headTilt - 0.2);

    final lCheek = pt(-16, 14);
    final rCheek = pt(16, 14);
    final muzzle = pt(0, 10);
    fillShadedEllipse(lCheek.dx, lCheek.dy, 20, 17, 255, 202,
        rotation: dog.headTilt);
    fillShadedEllipse(rCheek.dx, rCheek.dy, 20, 17, 255, 202,
        rotation: dog.headTilt);
    fillShadedEllipse(muzzle.dx, muzzle.dy, 20, 16, 255, 202,
        rotation: dog.headTilt);

    // Panting coral tongue
    if (dog.pantTimer > 0.0) {
      final pb = math.sin(dog.timeSec * 13.0).abs() * 3.5;
      final tC = pt(0, 28 + pb);
      fillShadedEllipse(tC.dx, tC.dy, 7.8, 10.8, 245, 235,
          matTag: 245, rotation: dog.headTilt);
    }

    // Expressive mood eyebrows
    final exOff = asciiClamp(gazeNormX * 4.2, -4.5, 4.5);
    final eyOff = asciiClamp(gazeNormY * 3.2, -3.5, 3.5);
    final browLift = dog._mood == _PuppyMood.startled
        ? -5.0
        : (dog._mood == _PuppyMood.curious ? -2.0 : 0.0);
    final lb0 = pt(-24, -19 + browLift);
    final lbC = pt(-17, -24 + browLift);
    final lb1 = pt(-10, -20 + browLift);
    strokeQuadBezier(lb0.dx, lb0.dy, lbC.dx, lbC.dy, lb1.dx, lb1.dy, 3.6, 35,
        matTag: 130, steps: 6);
    final rb0 = pt(10, -20 + browLift);
    final rbC = pt(17, -24 + browLift);
    final rb1 = pt(24, -19 + browLift);
    strokeQuadBezier(rb0.dx, rb0.dy, rbC.dx, rbC.dy, rb1.dx, rb1.dy, 3.6, 35,
        matTag: 130, steps: 6);

    // Glossy expressive eyes with catchlights
    if (dog.isBlinking) {
      final le0 = pt(-23, -6), leC = pt(-17, -10), le1 = pt(-11, -6);
      final re0 = pt(11, -6), reC = pt(17, -10), re1 = pt(23, -6);
      strokeQuadBezier(le0.dx, le0.dy, leC.dx, leC.dy, le1.dx, le1.dy, 4.4, 18,
          matTag: 130, steps: 6);
      strokeQuadBezier(re0.dx, re0.dy, reC.dx, reC.dy, re1.dx, re1.dy, 4.4, 18,
          matTag: 130, steps: 6);
    } else {
      final le = pt(-17 + exOff * 0.45, -7 + eyOff * 0.45);
      final re = pt(17 + exOff * 0.45, -7 + eyOff * 0.45);
      fillShadedEllipse(le.dx, le.dy, 7.8, 8.8, 16, 16, matTag: 130);
      fillShadedEllipse(re.dx, re.dy, 7.8, 8.8, 16, 16, matTag: 130);
      final ls = pt(-19.2 + exOff * 0.65, -9.8 + eyOff * 0.65);
      final rs = pt(14.8 + exOff * 0.65, -9.8 + eyOff * 0.65);
      fillShadedEllipse(ls.dx, ls.dy, 3.4, 3.4, 255, 255, sparkle: 255);
      fillShadedEllipse(rs.dx, rs.dy, 3.4, 3.4, 255, 255, sparkle: 255);
    }

    // Shiny wet button nose + puppy W-smile
    final nose = pt(0, 9);
    fillShadedEllipse(nose.dx, nose.dy, 10.2, 7.2, 16, 16,
        matTag: 130, rotation: dog.headTilt);
    final noseGlint = pt(-2.8, 6.8);
    fillShadedEllipse(noseGlint.dx, noseGlint.dy, 3.4, 2.2, 255, 255,
        sparkle: 255);

    final smL0 = pt(-12, 16), smLC = pt(-6, 22), smM = pt(0, 16);
    final smRC = pt(6, 22), smR1 = pt(12, 16);
    strokeQuadBezier(
        smL0.dx, smL0.dy, smLC.dx, smLC.dy, smM.dx, smM.dy, 3.6, 32,
        matTag: 130, steps: 6);
    strokeQuadBezier(
        smM.dx, smM.dy, smRC.dx, smRC.dy, smR1.dx, smR1.dy, 3.6, 32,
        matTag: 130, steps: 6);
  }

  // =========================================================================
  // POSE 2: Side-Profile Puppy (Trotting, Sprinting, Peeing, Pawing, Play-Bow)
  // =========================================================================
  void drawSidePuppy(InteractivePuppyController dog) {
    clear();
    mirrorX = dog.facing < 0;

    final isMoving = math.sqrt(dog.vx * dog.vx + dog.vy * dog.vy) > 10.0;
    final fast =
        dog._state == _PuppyState.fleeing || dog._state == _PuppyState.chaseToy;
    final trot = isMoving ? math.sin(dog.walkPhase) : 0.0;
    final trotOpp = isMoving ? math.sin(dog.walkPhase + math.pi) : 0.0;
    final stride = isMoving ? (fast ? 32.0 : 22.0) : 0.0;
    final lift = isMoving ? (fast ? 18.0 : 11.0) : 0.0;
    final breath = math.sin(dog.breathPhase) * 1.8;
    final bow = dog.bowAmt * 30.0;
    final sniffDip = dog._state == _PuppyState.sniffFab ? 16.0 : 0.0;
    final wag = math.sin(dog.wagPhase) * 18.0;

    // 1. Fluffy curved wagging tail
    strokeQuadBezier(
      60,
      136 - bow * 0.4,
      34,
      114 - bow * 0.6 + wag * 0.4,
      32 + wag * 0.4,
      82 - bow * 0.5 + wag,
      16,
      208,
    );

    // 2. Far-side legs (darker for 3D depth)
    final blFootX = 68.0 + trotOpp * stride;
    final blFootY = 222.0 - math.max(0.0, trotOpp) * lift;
    drawLimbBezier(
      74,
      154 - bow * 0.3,
      (74 + blFootX) * 0.5 - 10,
      186,
      blFootX,
      blFootY,
      17,
      13,
      128,
      1,
    );

    final frFootX = bow > 5.0 ? 196.0 : (160.0 + trotOpp * stride);
    final frFootY = bow > 5.0 ? 222.0 : (222.0 - math.max(0.0, trotOpp) * lift);
    drawLimbBezier(
      154,
      152 + bow * 0.5,
      (154 + frFootX) * 0.5 + 5,
      186 + bow * 0.4,
      frFootX,
      frFootY,
      16,
      12.5,
      128,
      1,
    );

    // 3. Plump puppy torso + dappled saddle spot + chest ruff
    _beginPoly();
    _polyX.add(_mapX(58));
    _polyY.add(138 - bow * 0.35);
    _addCubicToPoly(58, 138 - bow * 0.35, 56, 108 - bow * 0.3, 114,
        108 + bow * 0.15, 166, 114 + bow * 0.45);
    _addCubicToPoly(166, 114 + bow * 0.45, 190, 122 + bow * 0.5, 184,
        170 + bow * 0.45, 154, 176 + bow * 0.35);
    _addCubicToPoly(154, 176 + bow * 0.35, 114, 178 + bow * 0.1, 60,
        176 - bow * 0.25, 58, 138 - bow * 0.35);
    _fillCurrentPoly(118, 134 + bow * 0.15, 70, 250, 146);

    fillShadedEllipse(104, 132 + bow * 0.05, 24, 18, 182, 168,
        matTag: 45, rotation: -0.15);
    fillShadedEllipse(162, 140 + bow * 0.45 + breath * 0.3, 25, 28, 255, 198,
        rotation: 0.2, gradR: 32);

    // 4. Near-side hind leg (or lifted pee leg!)
    if (dog.peeLift > 0.02) {
      final liftX = 64.0 - dog.peeLift * 32.0;
      final liftY = 170.0 - dog.peeLift * 18.0;
      drawLimbBezier(
        78,
        152,
        62,
        152 - dog.peeLift * 12.0,
        liftX,
        liftY,
        18.5,
        13.5,
        234,
        -1,
      );
    } else {
      final brFootX = 80.0 + trot * stride;
      final brFootY = 222.0 - math.max(0.0, trot) * lift;
      drawLimbBezier(
        82,
        152 - bow * 0.3,
        (82 + brFootX) * 0.5 - 9,
        186,
        brFootX,
        brFootY,
        18.5,
        14,
        230,
        1,
      );
    }

    // 5. Near-side front leg (or reaching playful bat paw!)
    if (dog.pawReach > 0.02) {
      final pawX = 162.0 + dog.pawReach * 38.0;
      final pawY = 152.0 - dog.pawReach * 56.0;
      drawLimbBezier(
        150,
        148,
        162,
        140 - dog.pawReach * 24.0,
        pawX,
        pawY,
        17.5,
        13,
        240,
        1,
      );
    } else {
      final flFootX = bow > 5.0 ? 208.0 : (148.0 + trot * stride);
      final flFootY = bow > 5.0 ? 222.0 : (222.0 - math.max(0.0, trot) * lift);
      drawLimbBezier(
        148,
        148 + bow * 0.5,
        (148 + flFootX) * 0.5 + 4,
        186 + bow * 0.4,
        flFootX,
        flFootY,
        18,
        13.5,
        238,
        1,
      );
    }

    // 6. Neck + sky-blue collar + swinging gold tag
    fillShadedEllipse(162, 114 + bow * 0.5 + sniffDip * 0.4, 23, 27, 248, 175,
        rotation: -0.25, gradR: 29);
    strokeQuadBezier(
      144,
      110 + bow * 0.5 + sniffDip * 0.4,
      166,
      126 + bow * 0.5 + sniffDip * 0.4,
      184,
      114 + bow * 0.5 + sniffDip * 0.4,
      10,
      225,
      matTag: 175,
    );
    final tAngle = dog.tagAngle * dog.facing;
    fillShadedEllipse(
      178 + math.sin(tAngle) * 10.0,
      128 + bow * 0.5 + sniffDip * 0.4,
      6.0,
      6.0,
      245,
      225,
      matTag: 210,
    );

    // 7. Big puppy head, snout, tongue, nose, eye & swinging velvety hound ear
    final hx = 176.0 + bow * 0.2 + sniffDip * 0.35;
    final hy = 82.0 + bow * 0.75 + sniffDip + breath * 0.5;

    fillShadedEllipse(hx, hy, 36, 33, 255, 178, gradR: 40);
    fillShadedRoundRect(hx + 10, hy - 3, 45, 31, 14, 252, 185, radial: true);

    if (dog.pantTimer > 0.0 || dog.bowAmt > 0.25) {
      final pb = math.sin(dog.timeSec * 14.0).abs() * 4.0;
      fillShadedEllipse(hx + 36, hy + 28 + pb, 7.2, 10.4, 245, 235,
          matTag: 245, rotation: 0.25);
    }

    // Wet button nose
    fillShadedEllipse(hx + 52, hy + 5, 9.4, 7.4, 16, 16, matTag: 130);
    fillShadedEllipse(hx + 50.5, hy + 3.0, 3.2, 3.2, 255, 255, sparkle: 255);

    // Eye
    if (dog.isBlinking || dog._state == _PuppyState.peeing) {
      strokeQuadBezier(
          hx + 13, hy - 7, hx + 19, hy - 12, hx + 24, hy - 7, 4.4, 16,
          matTag: 130, steps: 6);
    } else {
      final eyeScale = dog._mood == _PuppyMood.startled ? 1.18 : 1.0;
      fillShadedEllipse(hx + 19, hy - 7, 7.2 * eyeScale, 8.2 * eyeScale, 16, 16,
          matTag: 130);
      fillShadedEllipse(hx + 21, hy - 9.5, 3.2, 3.2, 255, 255, sparkle: 255);
    }

    // Swinging velvety floppy hound ear
    final earBack =
        (dog._state == _PuppyState.fleeing ? -24.0 : 0.0) - dog.earAngle * 48.0;
    _beginPoly();
    _polyX.add(_mapX(hx - 5));
    _polyY.add(hy - 18);
    _addCubicToPoly(hx - 5, hy - 18, hx - 29 + earBack, hy - 8,
        hx - 35 + earBack, hy + 32, hx - 16 + earBack * 0.6, hy + 46);
    _addCubicToPoly(hx - 16 + earBack * 0.6, hy + 46, hx + 3, hy + 48, hx + 11,
        hy + 22, hx + 5, hy - 8);
    _fillCurrentPoly(hx - 18 + earBack * 0.4, hy + 22, 38, 198, 114,
        matTag: 85);
  }

  // =========================================================================
  // POSE 3: Cozy Curled Sleeping Puppy Donut
  // =========================================================================
  void drawSleepingPuppy(InteractivePuppyController dog) {
    clear();
    final breath = math.sin(dog.breathPhase * 0.7) * 3.0;

    fillShadedEllipse(120, 176 - breath * 0.4, 70, 40 + breath * 0.5, 246, 142,
        gradR: 70);
    fillShadedEllipse(98, 166 - breath * 0.4, 24, 18, 182, 168,
        matTag: 45, rotation: -0.2);
    strokeArc(120, 180, 58, 0.35, 1.85, 15, 208);
    drawPawWithToes(155, 202, 18, 9, 238);
    fillShadedEllipse(152, 168, 32, 28, 255, 178, rotation: 0.15, gradR: 34);
    fillShadedEllipse(134, 176, 13, 21, 185, 112,
        matTag: 85, rotation: 0.3, gradR: 24);
    strokeArc(162, 165, 6.8, 0.2, math.pi - 0.2, 4.2, 16,
        matTag: 130, steps: 8);
    fillShadedEllipse(178, 173, 7.6, 5.8, 16, 16, matTag: 130);
  }
}

// =============================================================================
// WOVEN VERTICAL-BAR PAINTER
// =============================================================================

class _InteractivePuppyPainter extends CustomPainter {
  _InteractivePuppyPainter({
    required this.controller,
    required this.buffer,
    required this.colors,
    required this.tokens,
    required this.skyAccent,
    required this.isDark,
    required this.paintCardDots,
  }) : super(repaint: controller);

  final InteractivePuppyController controller;
  final _PuppySpriteBuffer buffer;
  final ColorScheme colors;
  final PocketDesignTokens tokens;
  final Color skyAccent;
  final bool isDark;
  final bool paintCardDots;

  static const List<List<int>> _bayer4 = <List<int>>[
    <int>[0, 8, 2, 10],
    <int>[12, 4, 14, 6],
    <int>[3, 11, 1, 9],
    <int>[15, 7, 13, 5],
  ];

  void _paintGlyph(
    Canvas canvas,
    String text,
    double x,
    double y,
    TextStyle style,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    tp.paint(canvas, Offset(x - tp.width * 0.5, y - tp.height * 0.5));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final a = controller._lastAnchors;
    final card = a.cardRect;
    final fab = a.fabRect;
    final paint = Paint()..isAntiAlias = false;

    // 1. Subtle architectural micro-dot grid inside the Code card
    if (paintCardDots && card != null && !card.isEmpty) {
      final dotCoords = controller._ensureCardDots(card);
      if (dotCoords.isNotEmpty) {
        canvas.save();
        canvas.clipRRect(
          RRect.fromRectAndRadius(card, const Radius.circular(28)),
        );
        canvas.drawRawPoints(
          ui.PointMode.points,
          dotCoords,
          Paint()
            ..color = colors.onSurface.withValues(alpha: isDark ? 0.13 : 0.09)
            ..strokeWidth = 1.25
            ..strokeCap = StrokeCap.square,
        );
        canvas.restore();
      }
    }

    // 2. Fading ground paw prints
    for (final fp in controller._pawPrints) {
      _paintGlyph(
        canvas,
        '⁘',
        fp.x,
        fp.y,
        TextStyle(
          fontFamily: 'monospace',
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          color: colors.onSurfaceVariant.withValues(
            alpha: (fp.life * (isDark ? 0.36 : 0.28)).clamp(0.0, 1.0),
          ),
        ),
      );
    }

    // 3. Glistening golden droplets clinging to the "+" FAB rim
    if (fab != null) {
      for (final dr in controller._fabDroplets) {
        paint.color = tokens.warning.withValues(
          alpha: (dr.life * 0.90).clamp(0.0, 1.0),
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(fab.center.dx + dr.dx, fab.center.dy + dr.dy),
            width: 2.4,
            height: 2.4,
          ),
          paint,
        );
      }
    }

    // 4. Interactive "</>" code chew toy
    canvas.save();
    canvas.translate(controller.toyX, controller.toyY);
    canvas.rotate(controller.toyRot);
    final ts = 1.0 + math.sin(controller.toyPulse) * 0.06;
    canvas.scale(ts, ts);
    _paintGlyph(
      canvas,
      '</>',
      0,
      0,
      TextStyle(
        fontFamily: 'monospace',
        fontSize: 16.5,
        fontWeight: FontWeight.w800,
        color: skyAccent,
      ),
    );
    canvas.restore();

    // 5. Evaluate active pose into the 62x34 shaded vector buffer
    final isMoving = math.sqrt(
            controller.vx * controller.vx + controller.vy * controller.vy) >
        10.0;
    final bobY = (isMoving && controller.jumpOffset < 1.0)
        ? math.sin(controller.walkPhase).abs() * -5.4
        : 0.0;
    final drawX = controller.x + controller.shakeAmt * 5.0;
    final drawY = controller.y + bobY - controller.jumpOffset;

    final gNormX = asciiClamp((controller.gazeX - drawX) / 140.0, -1.0, 1.0);
    final gNormY = asciiClamp((controller.gazeY - drawY) / 140.0, -1.0, 1.0);

    switch (controller._visualPose) {
      case _PuppyVisualPose.sleep:
        buffer.drawSleepingPuppy(controller);
      case _PuppyVisualPose.sit:
        buffer.drawSittingPuppy(controller, gNormX, gNormY);
      case _PuppyVisualPose.side:
        buffer.drawSidePuppy(controller);
    }

    // 6. Soft dotted ground contact shadow
    final renderSize = asciiClamp(size.width * 0.44, 158.0, 184.0);
    final shadowShrink =
        asciiClamp(1.0 - controller.jumpOffset / 120.0, 0.32, 1.0);
    paint.color = colors.onSurface.withValues(alpha: 0.18 * shadowShrink);
    final shadowY = controller.y + renderSize * 0.44;
    for (var sx = -40.0 * shadowShrink; sx <= 40.0 * shadowShrink; sx += 5.2) {
      canvas.drawRect(
        Rect.fromLTWH(controller.x + sx - 0.8, shadowY, 1.6, 1.6),
        paint,
      );
    }

    // 7. Apply smooth squash/stretch & tilt around puppy's paws
    final sqX = asciiClamp(1.0 + controller.scaleX.x * 0.08, 0.78, 1.24);
    final sqY = asciiClamp(1.0 + controller.scaleY.x * 0.08, 0.76, 1.24);

    canvas.save();
    canvas.translate(drawX, drawY + renderSize * 0.40);
    canvas.rotate(controller.tiltSpring.x);
    canvas.scale(sqX, sqY);
    canvas.translate(-drawX, -(drawY + renderSize * 0.40));

    final originX = drawX - renderSize * 0.5;
    final originY = drawY - renderSize * 0.5;
    const cols = _PuppySpriteBuffer.cols;
    const rows = _PuppySpriteBuffer.rows;
    final cellW = renderSize / cols;
    final cellH = renderSize / rows;
    final spriteData = buffer.data;

    // Semantic theme-driven palette (no hardcoded Color(0xFF...) hexes)
    final catchlightCol = isDark ? colors.onSurface : colors.surface;
    final eyeDarkCol = colors.scrim;
    final tongueCol = tokens.danger;
    final tagCol = tokens.warning;
    final collarCol = skyAccent;
    final earCol = colors.onSurface.withValues(alpha: 0.90);
    final spotCol = colors.onSurfaceVariant.withValues(alpha: 0.82);
    final furHiCol = colors.onSurface;
    final furLoCol = colors.onSurface.withValues(alpha: 0.82);

    for (var r = 0; r < rows; r++) {
      final py = originY + (r + 0.5) * cellH;
      final bayerRow = _bayer4[r & 3];
      for (var c = 0; c < cols; c++) {
        final idx = (r * cols + c) * 4;
        if (spriteData[idx + 3] < 45) continue;

        final lum = spriteData[idx] / 255.0;
        final matTag = spriteData[idx + 1];
        final sparkle = spriteData[idx + 2];
        final px = originX + (c + 0.5) * cellW;

        if (sparkle > 180) {
          paint.color = catchlightCol;
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 2.1, height: 2.5),
            paint,
          );
          continue;
        }

        if (matTag > 110 && matTag < 155) {
          paint.color = eyeDarkCol;
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 2.6, height: 4.6),
            paint,
          );
          continue;
        }

        final bayer = ((bayerRow[c & 3] + 0.5) / 16.0 - 0.5) * 0.16;
        final shade = asciiClamp(lum + bayer, 0.05, 1.0);

        if (matTag > 230) {
          paint.color = tongueCol;
        } else if (matTag > 195) {
          paint.color = tagCol;
        } else if (matTag > 160) {
          paint.color = collarCol;
        } else if (matTag > 65) {
          paint.color = earCol;
        } else if (matTag > 25) {
          paint.color = spotCol;
        } else {
          paint.color = shade > 0.60 ? furHiCol : furLoCol;
        }

        // Ultra-crisp woven vertical bars matching pocketllm-code-ascii-dog-v6
        if (shade < 0.24) {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 1.2, height: 1.2),
            paint,
          );
        } else if (shade < 0.42) {
          canvas.drawRect(
            Rect.fromLTWH(px - 0.6, py - 1.65, 1.2, 1.2),
            paint,
          );
          canvas.drawRect(
            Rect.fromLTWH(px - 0.6, py + 0.5, 1.2, 1.2),
            paint,
          );
        } else if (shade < 0.62) {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 1.1, height: 4.0),
            paint,
          );
        } else if (shade < 0.82) {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 1.64, height: 4.4),
            paint,
          );
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: Offset(px, py), width: 2.04, height: 4.7),
            paint,
          );
        }
      }
    }

    canvas.restore();

    // 8. Interactive particles (golden pee stream, sniff wisps, dust, zzz)
    for (final p in controller._particles) {
      final alpha = asciiClamp(p.life / p.maxLife, 0.0, 1.0);
      final Color col;
      switch (p.kind) {
        case _ParticleKind.pee:
          col = tokens.warning.withValues(alpha: alpha * 0.96);
        case _ParticleKind.treat:
        case _ParticleKind.zzz:
          col = skyAccent.withValues(alpha: alpha * 0.92);
        case _ParticleKind.dust:
          col = colors.onSurfaceVariant.withValues(alpha: alpha * 0.80);
      }
      _paintGlyph(
        canvas,
        p.glyph,
        p.x,
        p.y,
        TextStyle(
          fontFamily: 'monospace',
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
          color: col,
        ),
      );
    }

    // 9. Emote indicator
    if (controller.emote.isNotEmpty) {
      final isAlert = controller.emote.contains('!');
      _paintGlyph(
        canvas,
        '[${controller.emote}]',
        drawX +
            (controller._visualPose == _PuppyVisualPose.sit
                ? 38.0
                : controller.facing * 44.0),
        drawY - renderSize * 0.45,
        TextStyle(
          fontFamily: 'monospace',
          fontSize: 12.0,
          fontWeight: FontWeight.w800,
          color: isAlert ? tokens.danger : skyAccent,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _InteractivePuppyPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.tokens != tokens ||
      oldDelegate.skyAccent != skyAccent ||
      oldDelegate.isDark != isDark ||
      oldDelegate.paintCardDots != paintCardDots ||
      oldDelegate.controller != controller;
}
