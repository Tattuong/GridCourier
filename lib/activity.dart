import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'coin_hud.dart';
import 'shop.dart';
import 'ui.dart';
import 'wallet.dart';
import 'play.dart';

const snow = Color(0xffeff6ff);
const solar = Color(0xffffd450);
Future<void> initialize(Wallet w) async {}

class District {
  final int level;
  late final int size, parcel, gate, par, fuel;
  final walls = <int>{};
  District(this.level) {
    size = 5 + level ~/ 12;
    final random = math.Random(327 + level * 37);
    gate = size * size - 1;
    parcel =
        (level.isEven ? size - 1 : gate - size + 1) +
        (level.isEven ? size : -size) * random.nextInt(size ~/ 2);
    final options = [
      for (int i = 1; i < gate; i++)
        if (i != parcel) i,
    ]..shuffle(random);
    for (final i in options) {
      walls.add(i);
      if (path(0, parcel).isEmpty || path(parcel, gate).isEmpty) {
        walls.remove(i);
      }
      if (walls.length >= 5 + level ~/ 3) break;
    }
    par = path(0, parcel).length + path(parcel, gate).length - 2;
    fuel = par + [6, 4, 2][level ~/ 12];
  }
  List<int> neighbors(int a) => [
    for (final b in [a - 1, a + 1, a - size, a + size])
      if (b >= 0 &&
          b < size * size &&
          !walls.contains(b) &&
          (a % size - b % size).abs() + (a ~/ size - b ~/ size).abs() == 1)
        b,
  ];
  List<int> path(int a, int b) {
    final seen = {a};
    final queue = [
      [a],
    ];
    for (int i = 0; i < queue.length; i++) {
      final route = queue[i];
      if (route.last == b) return route;
      for (final next in neighbors(route.last)) {
        if (seen.add(next)) queue.add([...route, next]);
      }
    }
    return [];
  }
}

final maps = List.generate(36, District.new);
int routeNumber(Wallet w) => w.value('level') ?? 0;
List<int> trail(Wallet w) => List<int>.from(w.value('trail') ?? [0]);
bool complete(District d, List<int> h) =>
    h.last == d.gate && h.contains(d.parcel);
Future<void> loadRoute(Wallet w, int index) => w.change((s, l) {
  s['app.level'] = index;
  s['app.trail'] = [0];
});
Future<bool> move(Wallet w, int tile) => w.change((s, l) {
  final d = maps[routeNumber(w)], h = trail(w);
  if (complete(d, h) ||
      h.length > d.fuel ||
      !d.neighbors(h.last).contains(tile)) {
    return false;
  }
  h.add(tile);
  s['app.trail'] = h;
  if (complete(d, h)) {
    final key = 'app.best${d.level}';
    if (s[key] == null) w.reward(s);
    s[key] = math.min<int>(s[key] ?? 999, h.length - 1);
  }
  return true;
});

class Home extends StatefulWidget {
  final Wallet w;
  final Play p;
  const Home(this.w, this.p, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Wallet get w => widget.w;
  District get d => maps[routeNumber(w)];
  Future<void> drive(int b) async {
    if (!d.neighbors(trail(w).last).contains(b)) {
      toast(context, 'Choose an adjacent street');
      return;
    }
    if (await move(w, b) &&
        w.active(Item.toolC) &&
        (b == d.parcel || complete(d, trail(w)))) {
      HapticFeedback.mediumImpact();
    }
  }

  Future<void> routes() => form<void>(
    context,
    'Dispatch map',
    (c, set) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Pick up the box, then drive to the flag. Each street costs one fuel. Undo restores fuel. Finish at par for a star.',
        ),
        for (int group = 0; group < 3; group++) ...[
          gap,
          Text(['Old town', 'River district', 'Uptown'][group], style: txt(18)),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (int i = group * 12; i < (group + 1) * 12; i++)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    Navigator.pop(c);
                    loadRoute(w, i);
                  },
                  child: Text(
                    '${i + 1}${w.value("best$i") == null
                        ? ""
                        : w.value("best$i") == maps[i].par
                        ? " ★"
                        : " ✓"}',
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final h = trail(w), level = d.level;
    final loaded = h.contains(d.parcel), done = complete(d, h);
    final fuel = d.fuel + 1 - h.length;
    final next = d.path(h.last, loaded ? d.gate : d.parcel);
    final hint = w.active(Item.toolA) && next.length > 1 ? next[1] : -1;
    final van = w.mark(const Color(0xffff762e)),
        road = w.surface(const Color(0xff2c488a));
    final best = w.value('best$level');
    Widget arrow(IconData icon, int delta, String label) => IconButton.filled(
      style: IconButton.styleFrom(
        backgroundColor: w.tone,
        disabledBackgroundColor: Colors.white10,
        disabledForegroundColor: Colors.white38,
      ),
      tooltip: label,
      onPressed:
          !done && fuel > 0 && d.neighbors(h.last).contains(h.last + delta)
          ? () => drive(h.last + delta)
          : null,
      icon: Icon(icon),
    );
    return Scaffold(
      backgroundColor: w.surface(const Color(0xff101e40)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 550),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Dispatch map',
                      onPressed: routes,
                      icon: const Icon(Icons.map_outlined, color: snow),
                    ),
                    Expanded(
                      child: Text(
                        'GRID COURIER',
                        style: txt(17, snow, 980).copyWith(
                          fontStyle: FontStyle.italic,
                          letterSpacing: .5,
                        ),
                      ),
                    ),
                    CoinButton(w, () => openShop(context, w, widget.p)),
                  ],
                ),
                gap,
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'ROUTE  ${(level + 1).toString().padLeft(2, "0")}',
                        style: txt(19, solar, 980),
                      ),
                    ),
                    const Icon(Icons.local_gas_station, color: solar),
                    Text(' $fuel / ${d.fuel}', style: txt(17, snow)),
                  ],
                ),
                const SizedBox(height: 8),
                progress(fuel / d.fuel, solar),
                gap,
                AspectRatio(
                  aspectRatio: 1,
                  child: GestureDetector(
                    onPanEnd: (details) {
                      final v = details.velocity.pixelsPerSecond;
                      if (v.distance > 100 && !done && fuel > 0) {
                        drive(
                          h.last +
                              (v.dx.abs() > v.dy.abs()
                                  ? v.dx.sign.toInt()
                                  : v.dy.sign.toInt() * d.size),
                        );
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: road,
                        border: Border.all(
                          color: const Color(0xff627fc4),
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Column(
                        children: [
                          for (int y = 0; y < d.size; y++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (int x = 0; x < d.size; x++)
                                    Expanded(
                                      child: cell(
                                        y * d.size + x,
                                        h,
                                        loaded,
                                        hint,
                                        van,
                                        done || fuel == 0,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                gap,
                Text(
                  done
                      ? (h.length - 1 == d.par
                            ? '★ Perfect delivery!'
                            : 'Delivered!')
                      : fuel == 0
                      ? 'Out of fuel • Undo a move'
                      : loaded
                      ? 'Take the parcel to the green flag'
                      : 'Drive to the yellow parcel',
                  style: txt(18, done ? solar : snow),
                  textAlign: TextAlign.center,
                ),
                Text(
                  'Moves ${h.length - 1}   •   Par ${d.par}   •   Best ${best ?? "–"}',
                  style: txt(14, const Color(0xffb5c9ee)),
                  textAlign: TextAlign.center,
                ),
                gap,
                if (done)
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: solar,
                      foregroundColor: ink,
                    ),
                    onPressed: () => loadRoute(w, (level + 1) % 36),
                    child: Text(level == 35 ? 'Back to route 1' : 'Next route'),
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      arrow(Icons.arrow_back, -1, 'Left'),
                      arrow(Icons.arrow_upward, -d.size, 'Up'),
                      arrow(Icons.arrow_downward, d.size, 'Down'),
                      arrow(Icons.arrow_forward, 1, 'Right'),
                    ],
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      onPressed: () => loadRoute(w, level),
                      icon: const Icon(Icons.replay, color: snow),
                      label: Text('Restart', style: txt(14, snow)),
                    ),
                    TextButton.icon(
                      onPressed: h.length <= 1 || done
                          ? null
                          : () => w.save('trail', h..removeLast()),
                      icon: Icon(
                        Icons.undo,
                        color: h.length <= 1 || done ? Colors.white30 : snow,
                      ),
                      label: Text(
                        'Undo',
                        style: txt(
                          14,
                          h.length <= 1 || done ? Colors.white30 : snow,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget cell(
    int i,
    List<int> h,
    bool loaded,
    int hint,
    Color van,
    bool locked,
  ) {
    final wall = d.walls.contains(i),
        here = h.last == i,
        target = d.gate == i,
        box = d.parcel == i && !loaded;
    final can = !locked && d.neighbors(h.last).contains(i);
    return Semantics(
      label: here
          ? 'Van'
          : box
          ? 'Parcel'
          : target
          ? 'Destination'
          : wall
          ? 'Building'
          : 'Street $i',
      button: can,
      child: GestureDetector(
        key: ValueKey('tile$i'),
        behavior: HitTestBehavior.opaque,
        onTap: locked || wall || here ? null : () => drive(i),
        child: Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: wall
                ? const Color(0xff16244b)
                : i == hint
                ? const Color(0xff387c70)
                : can
                ? Colors.white12
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: i == hint
                  ? solar
                  : can
                  ? Colors.white38
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Center(
            child: FittedBox(
              child: wall
                  ? Icon(
                      i.isEven ? Icons.apartment : Icons.park_rounded,
                      color: i.isEven
                          ? const Color(0xff748ccd)
                          : const Color(0xff51bfa7),
                      size: 38,
                    )
                  : here
                  ? Icon(Icons.local_shipping_rounded, color: van, size: 47)
                  : box
                  ? const Icon(Icons.inventory_2, color: solar, size: 37)
                  : target
                  ? const Icon(
                      Icons.flag_rounded,
                      color: Color(0xff63f4a6),
                      size: 44,
                    )
                  : Icon(
                      i == hint ? Icons.radio_button_checked : Icons.circle,
                      size: i == hint
                          ? 25
                          : w.active(Item.toolB) && h.contains(i)
                          ? 12
                          : 5,
                      color: w.active(Item.toolB) && h.contains(i)
                          ? van
                          : Colors.white38,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
