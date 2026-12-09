import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:raqim/core/app_identity/mosque_app_icon.dart';

void main() {
  group('MosqueAppIcon.forMosque code resolution', () {
    test('resolves aby from code, case and separator variants', () {
      expect(MosqueAppIcon.forMosque(code: 'aby'), MosqueAppIcon.aby);
      expect(MosqueAppIcon.forMosque(code: 'ABY'), MosqueAppIcon.aby);
      expect(MosqueAppIcon.forMosque(code: 'aby-1'), MosqueAppIcon.aby);
    });

    test('resolves razi from code, case and separator variants', () {
      expect(MosqueAppIcon.forMosque(code: 'razi'), MosqueAppIcon.razi);
      expect(MosqueAppIcon.forMosque(code: 'RAZI'), MosqueAppIcon.razi);
      expect(MosqueAppIcon.forMosque(code: 'razi_2'), MosqueAppIcon.razi);
    });

    test('treats an unknown code as raqim', () {
      expect(MosqueAppIcon.forMosque(code: 'xyz'), MosqueAppIcon.raqim);
    });

    test('treats a null or empty code as raqim', () {
      expect(MosqueAppIcon.forMosque(code: null), MosqueAppIcon.raqim);
      expect(MosqueAppIcon.forMosque(code: ''), MosqueAppIcon.raqim);
      expect(MosqueAppIcon.forMosque(code: '   '), MosqueAppIcon.raqim);
    });
  });

  group('MosqueAppIcon.forMosque name fallback', () {
    test('detects aby from the mosque name when the code is missing', () {
      expect(
        MosqueAppIcon.forMosque(name: 'جامع سيدنا عمار بن ياسر'),
        MosqueAppIcon.aby,
      );
    });

    test('detects razi from the mosque name when the code is missing', () {
      expect(MosqueAppIcon.forMosque(name: 'جامع الرازي'), MosqueAppIcon.razi);
    });

    test('falls back to raqim for an unrecognised name', () {
      expect(
        MosqueAppIcon.forMosque(name: 'جامع الفرقان'),
        MosqueAppIcon.raqim,
      );
    });

    test('prefers the code over a conflicting name', () {
      expect(
        MosqueAppIcon.forMosque(code: 'aby', name: 'جامع الرازي'),
        MosqueAppIcon.aby,
      );
      expect(
        MosqueAppIcon.forMosque(code: 'razi', name: 'جامع سيدنا عمار بن ياسر'),
        MosqueAppIcon.razi,
      );
    });
  });

  group('MosqueAppIcon metadata', () {
    test('exposes the Arabic launcher labels', () {
      expect(MosqueAppIcon.aby.arabicLabel, 'جامع سيدنا عمار بن ياسر');
      expect(MosqueAppIcon.razi.arabicLabel, 'جامع الرازي');
      expect(MosqueAppIcon.raqim.arabicLabel, 'رقيم');
    });

    test('exposes the Android aliases', () {
      expect(MosqueAppIcon.aby.alias, 'aby');
      expect(MosqueAppIcon.razi.alias, 'razi');
      expect(MosqueAppIcon.raqim.alias, 'default');
    });

    test('exposes the iOS alternate icon names', () {
      expect(MosqueAppIcon.aby.iosIconName, 'AppIcon-ABY');
      expect(MosqueAppIcon.razi.iosIconName, 'AppIcon-RAZI');
      expect(MosqueAppIcon.raqim.iosIconName, isNull);
    });
  });

  group('MosqueAppIcon.fromAlias', () {
    test('maps aby spellings to aby', () {
      expect(MosqueAppIcon.fromAlias('aby'), MosqueAppIcon.aby);
      expect(MosqueAppIcon.fromAlias('AppIcon-ABY'), MosqueAppIcon.aby);
      expect(MosqueAppIcon.fromAlias('appicon-aby'), MosqueAppIcon.aby);
      expect(MosqueAppIcon.fromAlias(' ABY '), MosqueAppIcon.aby);
    });

    test('maps razi spellings to razi', () {
      expect(MosqueAppIcon.fromAlias('razi'), MosqueAppIcon.razi);
      expect(MosqueAppIcon.fromAlias('AppIcon-RAZI'), MosqueAppIcon.razi);
      expect(MosqueAppIcon.fromAlias('appicon-razi'), MosqueAppIcon.razi);
    });

    test('maps default and unknown values to raqim', () {
      expect(MosqueAppIcon.fromAlias('default'), MosqueAppIcon.raqim);
      expect(MosqueAppIcon.fromAlias(null), MosqueAppIcon.raqim);
      expect(MosqueAppIcon.fromAlias(''), MosqueAppIcon.raqim);
      expect(MosqueAppIcon.fromAlias('unexpected'), MosqueAppIcon.raqim);
    });
  });

  group('MosqueAppIcon assets', () {
    test('every asset file exists', () {
      for (final icon in MosqueAppIcon.values) {
        expect(
          File(icon.asset).existsSync(),
          isTrue,
          reason: 'missing ${icon.asset} for ${icon.name}',
        );
      }
    });

    test('every asset is a 1024x1024 PNG', () {
      for (final icon in MosqueAppIcon.values) {
        final bytes = File(icon.asset).readAsBytesSync();
        final decoded = img.decodeImage(bytes);
        expect(decoded, isNotNull, reason: 'could not decode ${icon.asset}');
        expect(decoded!.width, 1024, reason: '${icon.asset} width');
        expect(decoded.height, 1024, reason: '${icon.asset} height');
      }
    });
  });
}
