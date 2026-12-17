import 'dart:math';

import 'package:flutter/material.dart';

import '../ads/ads.dart';
import '../l10n/strings.dart';

import '../data/store.dart';
import '../models/models.dart';
import '../theme/palette.dart';
import '../widgets/common.dart';

/// Live draw. The result is decided in the store first (a secure random
/// draw saved to Firestore), and the wheel only reveals it. Members watching
/// on their own phones see the same spin replayed when the result arrives.
///
/// Until the wheel stops, the new name stays hidden in the draw order.
class LiveDrawScreen extends StatefulWidget {
  const LiveDrawScreen({super.key, required this.committeeId});

  final String committeeId;

  @override
  State<LiveDrawScreen> createState() => _LiveDrawScreenState();
}

class _LiveDrawScreenState extends State<LiveDrawScreen>
    with TickerProviderStateMixin {
  final Random _rng = Random();

  late final AnimationController _spin = AnimationController(vsync: this);
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  /// Wheel angle in radians before and after the current spin.
  double _from = 0;
  double _to = 0;

  /// Members on the wheel (those not drawn yet when the spin started).
  List<int> _pool = [];

  /// Cycles below this index are visible in the draw order. Null: all.
  int? _visibleUpTo;

  /// Winner shown in the reveal card after the wheel stops.
  int? _lastWinner;
  int? _lastCycle;

  bool get _busy => _calling || _spin.isAnimating || _queue.isNotEmpty;

  /// Waiting for the draw to be saved.
  bool _calling = false;

  /// The last draw (Committee.lastDrawSeq) already shown on this screen.
  int _seenSeq = 0;

  /// Draws started here whose result has not come back from Firestore yet;
  /// they are animated already and must not be replayed.
  int _ownDraws = 0;

  /// Pending (cycle, winner) reveals for "draw all".
  final List<(int, int)> _queue = [];

  @override
  void initState() {
    super.initState();
    Ads.drawOpened();
    final c = AppStore.instance.findById(widget.committeeId);
    if (c != null) {
      _pool = _remaining(c);
      _seenSeq = c.lastDrawSeq;
    }
    _spin.addListener(() => setState(() {}));
    AppStore.instance.setWatching(widget.committeeId, true);
  }

  @override
  void dispose() {
    Ads.drawClosed();
    AppStore.instance.setWatching(widget.committeeId, false);
    _spin.dispose();
    _burst.dispose();
    super.dispose();
  }

  List<int> _remaining(Committee c) {
    final taken = c.payoutOrder.toSet();
    return [
      for (var i = 0; i < c.members.length; i++)
        if (!taken.contains(i)) i,
    ];
  }

  double get _angle {
    final t = Curves.easeOutQuart.transform(_spin.value);
    return _from + (_to - _from) * t;
  }

  /// Spins so that [winner]'s segment stops under the pointer at the top.
  Future<void> _spinTo(int winner, Duration duration, int turns) async {
    final i = _pool.indexOf(winner);
    final seg = 2 * pi / _pool.length;
    // Segment i is centred at angle i*seg + seg/2 measured from the top;
    // rotating the wheel by -that puts it under the pointer.
    final jitter = (_rng.nextDouble() - 0.5) * seg * 0.6;
    final targetMod = -(i * seg + seg / 2) + jitter;
    final current = _angle;
    // Largest angle equal to targetMod (mod 2pi) that is at least `turns`
    // full turns behind the current angle: the wheel turns anticlockwise.
    final k = ((current - 2 * pi * turns - targetMod) / (2 * pi)).floor();
    final target = targetMod + 2 * pi * k;
    _from = current;
    _to = target;
    _spin.duration = duration;
    await _spin.forward(from: 0);
  }

  Future<void> _reveal(Committee c, int cycle, int winner) async {
    setState(() {
      _lastWinner = winner;
      _lastCycle = cycle;
      _visibleUpTo = cycle + 1;
    });
    _burst.forward(from: 0);
  }

  Future<void> _spinNext(Committee c) async {
    if (_busy) return;
    final pool = _remaining(c);
    final cycle = c.payoutOrder.length;
    setState(() {
      _calling = true;
      _pool = pool;
      _visibleUpTo = cycle;
      _lastWinner = null;
    });
    _ownDraws++;
    final winner = await AppStore.instance.spinNextCycle(c.id);
    if (!mounted) return;
    setState(() => _calling = false);
    if (winner < 0) {
      _ownDraws--;
      setState(() => _visibleUpTo = null);
      return;
    }
    await _playSpin(c, cycle, winner, pool);
  }

  Future<void> _playSpin(Committee c, int cycle, int winner, List<int> pool) async {
    setState(() {
      _pool = pool;
      _visibleUpTo = cycle;
      _lastWinner = null;
    });
    if (pool.length > 1) {
      await _spinTo(winner, const Duration(milliseconds: 5200), 6);
    }
    if (!mounted) return;
    // Keep the winner on the wheel (in gold) until the next spin.
    await _reveal(c, cycle, winner);
  }

  Future<void> _drawAll(Committee c) async {
    if (_busy) return;
    final start = c.payoutOrder.isEmpty ? 0 : 1;
    setState(() {
      _calling = true;
      _visibleUpTo = start;
      _lastWinner = null;
    });
    _ownDraws++;
    final ok = await AppStore.instance.drawAll(c.id);
    if (!mounted) return;
    if (!ok) {
      _ownDraws--;
      setState(() {
        _calling = false;
        _visibleUpTo = null;
      });
      return;
    }
    // The saved order arrives from Firestore a moment later.
    final drawn = await _waitFor((x) => x.fullyDrawn);
    if (!mounted) return;
    setState(() => _calling = false);
    if (drawn != null) await _playAll(drawn, start);
  }

  Future<Committee?> _waitFor(bool Function(Committee) ready) async {
    for (var i = 0; i < 100; i++) {
      final c = AppStore.instance.findById(widget.committeeId);
      if (c != null && ready(c)) return c;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }

  Future<void> _playAll(Committee c, int start) async {
    setState(() {
      _visibleUpTo = start;
      _lastWinner = null;
    });
    for (var k = start; k < c.payoutOrder.length; k++) {
      _queue.add((k, c.payoutOrder[k]));
    }
    // Rebuild the pool as it was before the draw: everyone after `start`.
    var pool = [for (var k = start; k < c.payoutOrder.length; k++) c.payoutOrder[k]]
      ..sort();
    while (_queue.isNotEmpty && mounted) {
      final (cycle, winner) = _queue.first;
      setState(() => _pool = pool);
      if (pool.length > 1) {
        await _spinTo(winner, const Duration(milliseconds: 1700), 2);
      }
      if (!mounted) return;
      _queue.removeAt(0);
      await _reveal(c, cycle, winner);
      pool = [...pool]..remove(winner);
      await Future<void>.delayed(const Duration(milliseconds: 650));
    }
    if (mounted) setState(() => _visibleUpTo = null);
  }

  /// A draw made on another phone (the admin's): replay it here.
  void _checkForNewDraw(Committee c) {
    if (c.lastDrawSeq <= _seenSeq) return;
    _seenSeq = c.lastDrawSeq;
    if (_ownDraws > 0) {
      _ownDraws--;
      return;
    }
    if (_busy) return;
    final start = c.lastDrawStart;
    if (start < 0 || start >= c.payoutOrder.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (c.lastDrawKind == 'all') {
        _playAll(c, start);
      } else {
        final before = c.payoutOrder.take(start).toSet();
        final pool = [
          for (var i = 0; i < c.members.length; i++)
            if (!before.contains(i)) i,
        ];
        _playSpin(c, start, c.payoutOrder[start], pool);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppStore.instance;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Live draw'))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final c = store.findById(widget.committeeId);
          if (c == null) return const SizedBox.shrink();
          _checkForNewDraw(c);

          final shown = _visibleUpTo ?? c.payoutOrder.length;
          final canDraw = c.isAdmin && !c.ended && !c.fullyDrawn;
          final wheelPool = _pool.isEmpty ? _remaining(c) : _pool;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              Row(
                children: [
                  const _LiveBadge(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.name,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              PresenceStrip(committee: c, label: tr('watching'), watching: true),
              const SizedBox(height: 12),
              _WheelStage(
                committee: c,
                pool: wheelPool,
                angle: _angle,
                spinning: _spin.isAnimating,
                burst: _burst,
                winner: _spin.isAnimating ? null : _lastWinner,
                winnerCycle: _lastCycle,
              ),
              const SizedBox(height: 16),
              if (canDraw)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy ? null : () => _spinNext(c),
                        icon: const Icon(Icons.rotate_right_rounded),
                        label: Text(tr('Spin next')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy || c.payoutOrder.length > 1
                            ? null
                            : () => _drawAll(c),
                        icon: const Icon(Icons.auto_awesome_rounded),
                        label: Text(tr('Draw all')),
                      ),
                    ),
                  ],
                )
              else if (!c.isAdmin)
                Text(
                  tr('Only the admin can start a draw. Everyone can watch live.'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
                ),
              const SizedBox(height: 24),
              Text(tr('Draw order'), style: theme.textTheme.titleLarge),
              const SizedBox(height: 10),
              for (var k = 0; k < c.cycles; k++)
                _OrderRow(committee: c, cycle: k, revealed: k < shown),
            ],
          );
        },
      ),
    );
  }
}

class _LiveBadge extends StatefulWidget {
  const _LiveBadge();

  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE5243B),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _c,
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            tr('LIVE'),
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

/// The wheel on a gradient stage, with the winner card under it.
class _WheelStage extends StatelessWidget {
  const _WheelStage({
    required this.committee,
    required this.pool,
    required this.angle,
    required this.spinning,
    required this.burst,
    required this.winner,
    required this.winnerCycle,
  });

  final Committee committee;
  final List<int> pool;
  final double angle;
  final bool spinning;
  final Animation<double> burst;
  final int? winner;
  final int? winnerCycle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = committee;

    String headline;
    String sub;
    if (spinning) {
      headline = tr('Spinning…');
      sub = tr('Everyone is watching');
    } else if (winner != null && winnerCycle != null) {
      headline = c.members[winner!].name;
      sub = tr('Cycle {n} · {label} payout', {'n': winnerCycle! + 1, 'label': c.cycleLabels[winnerCycle!]});
    } else if (pool.isEmpty) {
      headline = tr('Draw complete');
      sub = tr('Every turn has been decided');
    } else {
      headline = tr('Who\'s next?');
      sub = tr('{n} members on the wheel', {'n': pool.length});
    }

    return Container(
      decoration: BoxDecoration(
        gradient: kBrandGradient,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3511DF).withValues(alpha: 0.3),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: LayoutBuilder(
              builder: (context, box) {
                final size = box.maxWidth;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    // Wheel.
                    Transform.rotate(
                      angle: angle,
                      child: CustomPaint(
                        size: Size.square(size * 0.92),
                        painter: _WheelPainter(
                          names: [for (final m in pool) c.members[m].name],
                          winnerIndex: !spinning && winner != null
                              ? pool.indexOf(winner!)
                              : -1,
                        ),
                      ),
                    ),
                    // Hub.
                    Container(
                      width: size * 0.2,
                      height: size * 0.2,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      padding: EdgeInsets.all(size * 0.025),
                      child: ClipOval(child: Image.asset('assets/logo.png')),
                    ),
                    // Pointer.
                    Positioned(
                      top: 0,
                      child: CustomPaint(
                        size: Size(size * 0.11, size * 0.12),
                        painter: _PointerPainter(),
                      ),
                    ),
                    // Confetti.
                    IgnorePointer(
                      child: AnimatedBuilder(
                        animation: burst,
                        builder: (context, _) => CustomPaint(
                          size: Size.square(size),
                          painter: _ConfettiPainter(burst.value),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, a) => ScaleTransition(
              scale: Tween(begin: 0.85, end: 1.0).animate(
                CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              ),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: Column(
              key: ValueKey('$headline$sub'),
              children: [
                if (winner != null && !spinning)
                  const Icon(Icons.emoji_events_rounded, color: kGold, size: 30),
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({required this.names, required this.winnerIndex});

  final List<String> names;
  final int winnerIndex;

  static const List<Color> _fills = [
    Color(0xFFFFFFFF),
    Color(0xFFE7E2FF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;

    // Outer rim with bulbs.
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF1A0A80));
    final inner = r * 0.9;
    final bulbs = 24;
    for (var i = 0; i < bulbs; i++) {
      final a = 2 * pi * i / bulbs;
      final p = c + Offset(cos(a), sin(a)) * (r * 0.95);
      canvas.drawCircle(
        p,
        r * 0.022,
        Paint()..color = i.isEven ? kGold : Colors.white.withValues(alpha: 0.85),
      );
    }

    final n = names.length;
    if (n == 0) {
      canvas.drawCircle(c, inner, Paint()..color = const Color(0xFFE7E2FF));
      return;
    }
    final seg = 2 * pi / n;
    final innerRect = Rect.fromCircle(center: c, radius: inner);
    for (var i = 0; i < n; i++) {
      // Segment i spans from the top (-pi/2) clockwise.
      final start = -pi / 2 + i * seg;
      final paint = Paint()
        ..color = i == winnerIndex ? kGold : _fills[i % 2];
      if (n == 1) {
        canvas.drawCircle(c, inner, paint);
      } else {
        canvas.drawArc(innerRect, start, seg, true, paint);
        canvas.drawLine(
          c,
          c + Offset(cos(start), sin(start)) * inner,
          Paint()
            ..color = const Color(0xFF5B3BF6).withValues(alpha: 0.25)
            ..strokeWidth = 1.2,
        );
      }

      // Label along the radius.
      final mid = start + seg / 2;
      final name = names[i].split(' ').first;
      final fontSize = (r * (n > 10 ? 0.075 : 0.09)).clamp(9.0, 16.0);
      final tp = TextPainter(
        text: TextSpan(
          text: name.length > 9 ? '${name.substring(0, 8)}…' : name,
          style: TextStyle(
            color: const Color(0xFF1A0A80),
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(mid);
      tp.paint(canvas, Offset(inner * 0.92 - tp.width, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(
      c,
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = kGold,
    );
  }

  @override
  bool shouldRepaint(_WheelPainter old) =>
      old.names != names || old.winnerIndex != winnerIndex;
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, false);
    canvas.drawPath(path, Paint()..color = kGold);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  static final List<(double, double, double, Color)> _bits = () {
    final rng = Random(7);
    const colors = [kGold, Colors.white, Color(0xFF50DCFF), Color(0xFFFF7AB6), Color(0xFF7FFC97)];
    return [
      for (var i = 0; i < 60; i++)
        (
          rng.nextDouble() * 2 * pi,
          0.35 + rng.nextDouble() * 0.65,
          rng.nextDouble() * 2 * pi,
          colors[i % colors.length],
        ),
    ];
  }();

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ease = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    for (final (dir, speed, spin, color) in _bits) {
      final d = r * speed * ease * 1.1;
      final p = c + Offset(cos(dir), sin(dir)) * d + Offset(0, r * 0.4 * t * t);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(spin + t * 6);
      canvas.drawRect(
        const Rect.fromLTWH(-4, -2, 8, 4),
        Paint()..color = color.withValues(alpha: fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.committee,
    required this.cycle,
    required this.revealed,
  });

  final Committee committee;
  final int cycle;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final c = committee;
    final winner = revealed ? c.winnerOf(cycle) : null;

    String status;
    Color tone;
    if (cycle < c.currentCycle) {
      status = tr('Paid out');
      tone = cs.onSurfaceVariant;
    } else if (cycle == c.currentCycle) {
      status = tr('Current');
      tone = cs.primary;
    } else {
      status = tr('Upcoming');
      tone = cs.onSurfaceVariant;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: KametiCard(
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: winner == null ? cs.surfaceContainerHigh : cs.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${cycle + 1}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: winner == null ? cs.onSurfaceVariant : cs.onPrimary,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, if (current != null) current],
                ),
                child: Text(
                  winner == null ? '• • • • •' : c.members[winner].name,
                  key: ValueKey(winner),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: winner == null ? cs.outline : cs.onSurface,
                    letterSpacing: winner == null ? 2 : null,
                  ),
                ),
              ),
            ),
            Text(
              winner != null ? '${c.cycleLabels[cycle]} · $status' : c.cycleLabels[cycle],
              style: theme.textTheme.bodySmall?.copyWith(color: tone),
            ),
          ],
        ),
      ),
    );
  }
}
