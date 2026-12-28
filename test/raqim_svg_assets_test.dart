import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scans `dir` recursively for `.svg` files.
List<File> _svgsIn(String dir) {
  final directory = Directory(dir);
  expect(directory.existsSync(), isTrue, reason: 'missing $dir');
  final files = directory
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.toLowerCase().endsWith('.svg'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return files;
}

String _read(File file) => file.readAsStringSync();

/// Rasterizes a bundled SVG asset and returns its straight (unpremultiplied)
/// RGBA pixels.
Future<Uint8List> _rasterize(
  WidgetTester tester,
  String asset, {
  required int width,
  required int height,
}) async {
  late Uint8List pixels;
  await tester.runAsync(() async {
    final info = await vg.loadPicture(SvgAssetLoader(asset), null);
    // Scale the picture into the requested bitmap bounds; Picture.toImage does
    // not rescale on its own.
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final scale = math.min(
      width / info.size.width,
      height / info.size.height,
    );
    canvas.scale(scale);
    canvas.drawPicture(info.picture);
    final scaled = recorder.endRecording();
    final image = await scaled.toImage(width, height);
    final data = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    pixels = data!.buffer.asUint8List();
    image.dispose();
    scaled.dispose();
    info.picture.dispose();
  });
  return pixels;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('bundled SVG assets are self-contained for flutter_svg', () {
    const directories = <String, int>{
      'assets/character': 16,
      'assets/logo': 3,
      'assets/icons': 1,
    };

    for (final entry in directories.entries) {
      test('${entry.key} has no <style> blocks or class attributes', () {
        final files = _svgsIn(entry.key);
        expect(
          files.length,
          greaterThanOrEqualTo(entry.value),
          reason: 'unexpectedly few SVGs in ${entry.key}',
        );
        final style = RegExp(r'<style', caseSensitive: false);
        final classAttr = RegExp(r'''\bclass\s*=\s*["']''');
        final clsClass = RegExp(r'\.cls-');
        for (final file in files) {
          final text = _read(file);
          final name = file.path;
          expect(
            text.startsWith('<svg'),
            isTrue,
            reason: '$name should start with <svg>',
          );
          expect(
            style.hasMatch(text),
            isFalse,
            reason: '$name still contains a <style> block',
          );
          expect(
            classAttr.hasMatch(text),
            isFalse,
            reason: '$name still references a class attribute',
          );
          expect(
            clsClass.hasMatch(text),
            isFalse,
            reason: '$name still references a .cls-* selector',
          );
        }
      });
    }

    test('character edits keep distinct inlined fill colors', () {
      final waveHi = _read(File('assets/character/wave-hi.svg'));
      // Colors that originally lived in the .cls-* stylesheet.
      expect(waveHi, contains('fill="#11a86a"'));
      expect(waveHi, contains('fill="#e6eff8"'));
      expect(waveHi, contains('fill="#024e6e"'));
      expect(waveHi, contains('fill="#fdc6a8"'));
      expect(waveHi, isNot(contains('<style')));
      expect(RegExp('fill="').allMatches(waveHi).length, greaterThan(50));

      for (final file in _svgsIn('assets/character')) {
        final text = _read(file);
        final fills = RegExp(r'fill="([^"]+)"')
            .allMatches(text)
            .map((m) => m.group(1)!)
            .toSet();
        expect(
          fills.length,
          greaterThan(5),
          reason: '${file.path} should keep a multi-color palette',
        );
        expect(
          fills,
          isNot(contains('black')),
          reason: '${file.path} should not fall back to black fills',
        );
      }
    });

    test('white character logo inlines white and amber fills', () {
      final white = _read(File('assets/logo/Raqim_Character_White.svg'));
      expect(white, contains('fill="#fff"'));
      expect(white, contains('fill="#f59e0b"'));
      expect(white, isNot(contains('<style')));
      expect(white, isNot(contains('<defs')));
    });

    test('colored logos keep their inline fills untouched', () {
      final dark = _read(File('assets/logo/Raqim_Logo_DTBG.svg'));
      expect(dark, contains('fill="#38bdf8"'));
      expect(dark, contains('fill="#10b981"'));
      expect(dark, contains('fill="#f59e0b"'));

      final light = _read(File('assets/logo/Raqim_Logo_LTBG.svg'));
      expect(light, contains('fill="#004c69"'));
      expect(light, contains('fill="#00a572"'));
      expect(light, contains('fill="#f59e0b"'));
    });
  });

  group('character SVG rendering', () {
    testWidgets('SvgPicture pumps wave-hi.svg inside RTL MediaQuery', (
      tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.rtl,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: Center(
              child: SvgPicture.asset(
                'assets/character/wave-hi.svg',
                width: 100,
                height: 100,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SvgPicture), findsOneWidget);
    });

    testWidgets('wave-hi.svg rasterizes its palette instead of opaque black', (
      tester,
    ) async {
      final bytes = await _rasterize(
        tester,
        'assets/character/wave-hi.svg',
        width: 123,
        height: 197,
      );
      var colored = 0;
      var blackOpaque = 0;
      var greenish = 0;
      for (var i = 0; i + 3 < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];
        if (a < 200) continue;
        if (r + g + b > 60) colored++;
        if (r + g + b <= 24) blackOpaque++;
        if (g > 120 && g > r + 60 && g > b + 20) greenish++;
      }
      expect(colored, greaterThan(2000), reason: 'expected painted colors');
      expect(blackOpaque, 0, reason: 'opaque black fill means CSS was ignored');
      expect(greenish, greaterThan(0), reason: 'green #11a86a accent missing');
    });

    testWidgets('Raqim_Character_White.svg rasterizes white and amber', (
      tester,
    ) async {
      final bytes = await _rasterize(
        tester,
        'assets/logo/Raqim_Character_White.svg',
        width: 200,
        height: 200,
      );
      var white = 0;
      var amber = 0;
      for (var i = 0; i + 3 < bytes.length; i += 4) {
        final r = bytes[i];
        final g = bytes[i + 1];
        final b = bytes[i + 2];
        final a = bytes[i + 3];
        if (a < 200) continue;
        if (r > 235 && g > 235 && b > 235) white++;
        if (r > 200 && g > 120 && g < 190 && b < 60) amber++;
      }
      expect(white, greaterThan(1000), reason: 'white logo body missing');
      expect(amber, greaterThan(100), reason: 'amber dot (#f59e0b) missing');
    });
  });
}
