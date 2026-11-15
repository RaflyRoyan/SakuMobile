// ignore_for_file: avoid_print

// Demo build for recording the promo video (see D:\remotion\saku).
//
//   flutter build web -t test/demo/main_demo.dart --release
//   open index.html?scene=catat   (scenes: see `_scenes` below; `idle` = no script)
//
// Runs the real app against an in-memory server with demo data, and a
// "director" that taps and types through one flow per scene, drawing a mint
// circle on every tap. It prints `DEMO:READY` / `DEMO:MARK <name>` /
// `DEMO:DONE` to the console so the recorder can trim and sync.

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saku_mobile/app.dart';
import 'package:saku_mobile/services/app_prefs.dart';
import 'package:saku_mobile/services/app_services.dart';
import 'package:saku_mobile/services/media_services.dart';
import 'package:saku_mobile/services/platform_services.dart';

import 'demo_server.dart';

final _scene = Uri.base.queryParameters['scene'] ?? 'idle';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = true;
  final services = AppServices.memori(
    prefs: MemoryPrefStore({if (_scene == 'kunci') 'kunci_aktif': true}),
    auth: _DemoAuth(),
    media: _DemoMedia(),
  );
  runApp(_DemoRoot(child: SakuApp(api: DemoServer().api(), services: services)));
}

class _DemoAuth implements DeviceAuth {
  @override
  Future<bool> didukung() async => true;
  @override
  Future<bool> autentikasi(String alasan) async {
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    await _director.fingerprint();
    return true;
  }
}

class _DemoMedia implements MediaServices {
  @override
  Future<String?> ambilGambar({required bool kamera}) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return 'struk-bakmi-gm.jpg';
  }

  @override
  Future<String> bacaTeks(String path) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    return strukBakmiGm;
  }

  @override
  Future<String?> bacaQr(String path) async => qrisContohDemo;

  @override
  Future<void> bagikanGambar(Uint8List png, {required String namaFile, required String teks}) async {
    _director.sharedCard.value = png;
    print('DEMO:MARK share');
    await Future<void>.delayed(const Duration(seconds: 3));
    _director.sharedCard.value = null;
  }

  @override
  Future<void> bagikanTeks(String teks) async {}
}

// ---------------------------------------------------------------------------

final _director = _Director();

class _DemoRoot extends StatefulWidget {
  const _DemoRoot({required this.child});
  final Widget child;
  @override
  State<_DemoRoot> createState() => _DemoRootState();
}

class _DemoRootState extends State<_DemoRoot> {
  @override
  void initState() {
    super.initState();
    unawaited(_director.run(_scene));
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          // The web build has no status bar; pretend there is one (44 dp, like
          // a phone) so the video can overlay a clean 09.41 status bar there.
          Builder(builder: (context) {
            final mq = MediaQueryData.fromView(View.of(context));
            const pad = EdgeInsets.only(top: 44, bottom: 16);
            return MediaQuery(data: mq.copyWith(padding: pad, viewPadding: pad, viewInsets: EdgeInsets.zero), child: widget.child);
          }),
          IgnorePointer(
            child: ValueListenableBuilder<List<_Mark>>(
              valueListenable: _director.marks,
              builder: (_, marks, _) => Stack(children: [for (final m in marks) _TapRipple(key: ValueKey(m.id), at: m.at)]),
            ),
          ),
          IgnorePointer(
            child: ValueListenableBuilder<Uint8List?>(
              valueListenable: _director.sharedCard,
              builder: (_, png, _) => png == null ? const SizedBox.shrink() : _SharePreview(png: png),
            ),
          ),
          IgnorePointer(
            child: ValueListenableBuilder<int>(
              valueListenable: _director.biometric,
              builder: (_, v, _) => v == 0 ? const SizedBox.shrink() : _BiometricPrompt(ok: v == 2),
            ),
          ),
        ],
      ),
    );
  }
}

class _Mark {
  _Mark(this.id, this.at);
  final int id;
  final Offset at;
}

/// Mint (#9BE7BC) touch highlight, per docs/video-promosi.md.
class _TapRipple extends StatelessWidget {
  const _TapRipple({super.key, required this.at});
  final Offset at;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 550),
      builder: (_, t, _) {
        final size = 34 + 30 * Curves.easeOut.transform(t);
        return Positioned(
          left: at.dx - size / 2,
          top: at.dy - size / 2,
          child: Opacity(
            opacity: (1 - t).clamp(0, 1) * 0.95,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x669BE7BC),
                border: Border.all(color: const Color(0xFF9BE7BC), width: 3),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Stand-in for the Android biometric prompt (the web build has none).
class _BiometricPrompt extends StatelessWidget {
  const _BiometricPrompt({required this.ok});
  final bool ok;

  @override
  Widget build(BuildContext context) {
    const deep = Color(0xFF0B3B2A);
    const mint = Color(0xFF9BE7BC);
    return ColoredBox(
      color: const Color(0x730B1410),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Transform.translate(offset: Offset(0, 300 * t), child: child),
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 18),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 30),
            decoration: BoxDecoration(color: const Color(0xFFF7F8F6), borderRadius: BorderRadius.circular(28)),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Buka Saku', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Color(0xFF15201B), decoration: TextDecoration.none)),
              const SizedBox(height: 6),
              const Text('Gunakan sidik jari untuk melanjutkan', style: TextStyle(fontSize: 14, color: Color(0xFF5A6A62), fontWeight: FontWeight.w500, decoration: TextDecoration.none)),
              const SizedBox(height: 26),
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                width: 76,
                height: 76,
                decoration: BoxDecoration(shape: BoxShape.circle, color: ok ? mint : const Color(0xFFE6EAE5)),
                child: Icon(ok ? Icons.check_rounded : Icons.fingerprint_rounded, size: 46, color: ok ? deep : const Color(0xFF0E6B47)),
              ),
              const SizedBox(height: 14),
              Text(ok ? 'Sidik jari dikenali' : 'Sentuh sensor sidik jari', style: const TextStyle(fontSize: 13, color: Color(0xFF5A6A62), fontWeight: FontWeight.w600, decoration: TextDecoration.none)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Stand-in for the Android share sheet: shows the generated bill card.
class _SharePreview extends StatelessWidget {
  const _SharePreview({required this.png});
  final Uint8List png;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x990B1410),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.9, end: 1),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        builder: (_, s, child) => Transform.scale(scale: s, child: child),
        child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.memory(png)),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

typedef _Script = Future<void> Function(_Director d);

final Map<String, _Script> _scenes = {
  'idle': (d) async {},
  'intro': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.wait(5);
  },
  'catat': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.tapText('Riwayat');
    await d.wait(1.2);
    await d.mark('fab');
    await d.tapIcon(Icons.add_rounded);
    await d.waitFor('Transaksi baru');
    await d.wait(0.6);
    await d.type('28000');
    await d.wait(0.4);
    await d.tapText('Makan & Minum');
    await d.wait(0.5);
    await d.tapText('Kopi');
    await d.wait(0.6);
    await d.tapText('Simpan transaksi');
    await d.mark('saved');
    await d.wait(1.6);
    await d.tapText('Keluar');
    await d.wait(1.0);
    await d.tapText('Masuk');
    await d.wait(1.0);
    await d.tapText('Transfer');
    await d.wait(1.2);
  },
  'anggaran': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.tapText('Anggaran');
    await d.wait(3);
    await d.mark('statistik');
    await d.push('/statistik');
    await d.wait(3.5);
  },
  'split': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.push('/split/baru');
    await d.wait(1.0);
    await d.tapText('Foto struk');
    await d.mark('foto');
    await d.waitFor('Lanjut', timeout: 6);
    await d.wait(1.6);
    await d.dumpTexts();
    await d.tapText('Lanjut');
    await d.wait(0.8);
    await d.dumpTexts();
    await d.type('Raka', perChar: 0.09);
    await d.tapText('Tambah');
    await d.wait(0.5);
    await d.type('Nadia', perChar: 0.09);
    await d.tapText('Tambah');
    await d.wait(0.6);
    await d.mark('assign');
    await d.tapText('Bagi rata');
    await d.wait(0.6);
    // Bakmi Ayam: Saya + Raka; Bakmi Yamin: Nadia; the rest shared.
    await d.tapAt(const Offset(213, 368));
    await d.wait(0.35);
    await d.tapAt(const Offset(67, 463));
    await d.wait(0.35);
    await d.tapAt(const Offset(138, 463));
    await d.wait(0.6);
    await d.drag(const Offset(195, 600), -330);
    await d.wait(1.4);
    await d.dumpTexts();
    await d.tapText('Lanjut');
    await d.wait(0.8);
    await d.type('Makan malam Bakmi GM', perChar: 0.04);
    await d.wait(0.3);
    await d.tapText('Makan & Minum');
    await d.wait(0.4);
    await d.tapText('Makan');
    await d.wait(0.5);
    await d.tapText('Simpan');
    await d.mark('saved');
    await d.wait(1.8);
    await d.dumpTexts();
    await d.tapText('Bagikan', contains: true);
    await d.wait(1.2);
    await d.tapText('Bagikan');
    await d.wait(3.4);
  },
  'qris': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.push('/qris');
    await d.wait(1.0);
    await d.type('25000');
    await d.wait(0.3);
    await d.type('Kaos ukuran L', index: 1, perChar: 0.05);
    await d.tapText('BCA');
    await d.wait(0.3);
    await d.tapText('Jualan');
    await d.wait(0.5);
    await d.tapText('Buat QRIS');
    await d.mark('qr');
    await d.wait(3.0);
    await d.tapText('Sudah dibayar');
    await d.mark('paid');
    await d.wait(1.2);
    await d.dumpTexts(all: true);
    await d.tapText('Simpan pemasukan');
    await d.mark('recorded');
    await d.wait(2.2);
  },
  'langganan': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.push('/langganan');
    await d.wait(2.5);
  },
  'tabungan': (d) async {
    await d.waitFor('Total saldo semua akun');
    await d.tapText('Tabungan');
    await d.wait(2.5);
  },
  'kunci': (d) async {
    await d.waitFor('Saku terkunci');
    await d.wait(4);
  },
};

class _Director {
  final marks = ValueNotifier<List<_Mark>>([]);
  final sharedCard = ValueNotifier<Uint8List?>(null);

  /// 0 hidden, 1 waiting for finger, 2 recognised.
  final biometric = ValueNotifier<int>(0);
  int _id = 0;
  int _pointer = 1000;
  final _start = Stopwatch();

  Future<void> run(String scene) async {
    final script = _scenes[scene];
    if (script == null) {
      print('DEMO:ERROR unknown scene $scene');
      return;
    }
    // Let the first frame and fonts settle before the recorder starts
    // (except the intro, which shows the splash screen).
    await wait(scene == 'intro' || scene == 'kunci' ? 0.2 : 1.2);
    _start.start();
    print('DEMO:READY');
    try {
      await script(this);
    } catch (e) {
      print('DEMO:ERROR $e');
      await dumpTexts();
    }
    print('DEMO:DONE');
  }

  Future<void> wait(double s) => Future<void>.delayed(Duration(milliseconds: (s * 1000).round()));

  Future<void> mark(String name) async => print('DEMO:MARK $name ${_start.elapsedMilliseconds}');

  /// Fingerprint prompt for the app lock: a short pause, like a real sensor.
  Future<void> fingerprint() async {
    print('DEMO:MARK fingerprint');
    biometric.value = 1;
    await wait(1.3);
    biometric.value = 2;
    await wait(0.6);
    biometric.value = 0;
  }

  Iterable<Element> _all() sync* {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return;
    final stack = <Element>[root];
    while (stack.isNotEmpty) {
      final e = stack.removeLast();
      yield e;
      final children = <Element>[];
      e.visitChildren(children.add);
      stack.addAll(children.reversed);
    }
  }

  /// Center of [e] if a tap there would actually reach it (not offstage/covered).
  Offset? _hittableCenter(Element e) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.attached || !ro.hasSize) return null;
    final c = ro.localToGlobal(ro.size.center(Offset.zero));
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final size = view.physicalSize / view.devicePixelRatio;
    if (c.dx < 0 || c.dy < 0 || c.dx > size.width || c.dy > size.height) return null;
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, c, view.viewId);
    final hit = result.path.any((entry) => identical(entry.target, ro) || _isDescendant(entry.target, ro));
    return hit ? c : null;
  }

  bool _isDescendant(HitTestTarget t, RenderObject ancestor) {
    if (t is! RenderObject) return false;
    RenderObject? p = t;
    while (p != null) {
      if (identical(p, ancestor)) return true;
      p = p.parent;
    }
    return false;
  }

  String? _textOf(Widget w) => switch (w) {
        Text(data: final d?) => d,
        Text(textSpan: final s?) => s.toPlainText(),
        RichText(text: final s) => s.toPlainText(),
        _ => null,
      };

  Offset? _findText(String text, {bool contains = false, bool last = true}) {
    Offset? found;
    for (final e in _all()) {
      final t = _textOf(e.widget);
      if (t == null) continue;
      if (contains ? t.contains(text) : t.trim() == text) {
        final c = _hittableCenter(e);
        if (c != null) {
          found = c;
          if (!last) break;
        }
      }
    }
    return found;
  }

  Future<void> waitFor(String text, {double timeout = 8, bool contains = false}) async {
    final sw = Stopwatch()..start();
    while (sw.elapsedMilliseconds < timeout * 1000) {
      if (_findText(text, contains: contains) != null) return;
      await wait(0.1);
    }
    throw StateError('waitFor "$text" timed out');
  }

  Future<void> tapAt(Offset p) async {
    marks.value = [...marks.value, _Mark(++_id, p)];
    final id = _id;
    Timer(const Duration(milliseconds: 700), () => marks.value = marks.value.where((m) => m.id != id).toList());
    final ptr = ++_pointer;
    final b = GestureBinding.instance;
    b.handlePointerEvent(PointerAddedEvent(pointer: ptr, position: p, kind: PointerDeviceKind.touch));
    b.handlePointerEvent(PointerDownEvent(pointer: ptr, position: p, kind: PointerDeviceKind.touch));
    await wait(0.08);
    b.handlePointerEvent(PointerUpEvent(pointer: ptr, position: p, kind: PointerDeviceKind.touch));
    b.handlePointerEvent(PointerRemovedEvent(pointer: ptr, position: p, kind: PointerDeviceKind.touch));
  }

  Future<void> tapText(String text, {bool contains = false, double timeout = 5}) async {
    await waitFor(text, contains: contains, timeout: timeout);
    await tapAt(_findText(text, contains: contains)!);
    print('DEMO:TAP "$text" ${_start.elapsedMilliseconds}');
  }

  Future<void> tapIcon(IconData icon) async {
    Offset? found;
    for (final e in _all()) {
      final w = e.widget;
      if (w is Icon && w.icon == icon) found = _hittableCenter(e) ?? found;
    }
    if (found == null) throw StateError('icon $icon not found');
    await tapAt(found);
  }

  /// Types [text] one character at a time into the [index]-th visible field,
  /// through the field's input formatters like a keyboard would.
  Future<void> type(String text, {int index = 0, double perChar = 0.16}) async {
    final fields = <EditableTextState>[];
    for (final e in _all()) {
      if (e is StatefulElement && e.state is EditableTextState && _hittableCenter(e) != null) {
        fields.add(e.state as EditableTextState);
      }
    }
    if (fields.length <= index) throw StateError('field $index not found (${fields.length} visible)');
    final f = fields[index];
    final box = f.context.findRenderObject()! as RenderBox;
    await tapAt(box.localToGlobal(box.size.center(Offset.zero)));
    await wait(0.25);
    var value = f.textEditingValue.text;
    for (final ch in text.split('')) {
      value += ch;
      f.updateEditingValue(TextEditingValue(text: value, selection: TextSelection.collapsed(offset: value.length)));
      value = f.textEditingValue.text;
      await wait(perChar);
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  Future<void> push(String route, {Object? arguments}) async {
    NavigatorState? nav;
    for (final e in _all()) {
      if (e is StatefulElement && e.state is NavigatorState) {
        nav = e.state as NavigatorState;
        break;
      }
    }
    await mark('push $route');
    unawaited(nav!.pushNamed(route, arguments: arguments));
  }

  /// Drags the visible scrollable by [dy] logical pixels (negative = scroll down).
  Future<void> drag(Offset from, double dy, {double seconds = 0.5}) async {
    final ptr = ++_pointer;
    final b = GestureBinding.instance;
    b.handlePointerEvent(PointerAddedEvent(pointer: ptr, position: from, kind: PointerDeviceKind.touch));
    b.handlePointerEvent(PointerDownEvent(pointer: ptr, position: from, kind: PointerDeviceKind.touch));
    const steps = 20;
    for (var i = 1; i <= steps; i++) {
      await wait(seconds / steps);
      b.handlePointerEvent(PointerMoveEvent(
        pointer: ptr,
        position: from + Offset(0, dy * i / steps),
        delta: Offset(0, dy / steps),
        kind: PointerDeviceKind.touch,
      ));
    }
    b.handlePointerEvent(PointerUpEvent(pointer: ptr, position: from + Offset(0, dy), kind: PointerDeviceKind.touch));
  }

  Future<void> dumpTexts({bool all = false}) async {
    final seen = <String>[];
    for (final e in _all()) {
      final t = _textOf(e.widget);
      if (t == null || t.trim().isEmpty) continue;
      final ro = e.renderObject;
      final c = all && ro is RenderBox && ro.hasSize && ro.attached ? ro.localToGlobal(ro.size.center(Offset.zero)) : _hittableCenter(e);
      if (c != null) seen.add('"${t.replaceAll('\n', ' ')}"@${c.dx.round()},${c.dy.round()}');
    }
    print('DEMO:TEXTS ${seen.join(' | ')}');
  }
}
