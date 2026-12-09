import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raqim/core/app_identity/app_icon_service.dart';
import 'package:raqim/core/app_identity/mosque_app_icon.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AppIconService.channelName);

  void setHandler(Future<Object?> Function(MethodCall call) handler) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, handler);
  }

  List<MethodCall> setIconCalls(List<MethodCall> calls) =>
      calls.where((call) => call.method == 'setIcon').toList();

  /// Handles only the two documented methods and fails on anything else.
  Future<Object?> Function(MethodCall call) recordingHandler(
    List<MethodCall> calls, {
    bool setIconResult = true,
    String? currentAlias,
    Object? Function(MethodCall call)? errorFor,
  }) {
    return (call) async {
      calls.add(call);
      if (errorFor != null) {
        final error = errorFor(call);
        if (error != null) throw error;
      }
      switch (call.method) {
        case 'setIcon':
          return setIconResult;
        case 'getIcon':
          return currentAlias;
        default:
          fail('Unexpected method "${call.method}"');
      }
    };
  }

  setUp(() {
    AppIconService.instance.resetForTest();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('Android queues the icon and applies it only on flushPending', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.android);

    await service.sync(mosqueCode: 'aby');
    expect(
      setIconCalls(calls),
      isEmpty,
      reason: 'account switching must not touch the icon',
    );

    expect(await service.flushPending(), isTrue);
    final sets = setIconCalls(calls);
    expect(sets, hasLength(1));
    expect(sets.single.arguments, <String, Object?>{
      'alias': 'aby',
      'iosIcon': 'AppIcon-ABY',
      'label': 'جامع سيدنا عمار بن ياسر',
    });

    // Already applied: a second background transition does nothing.
    expect(await service.flushPending(), isFalse);
    expect(setIconCalls(calls), hasLength(1));
  });

  test(
    'hydration skips the switch when the OS already shows the icon',
    () async {
      final calls = <MethodCall>[];
      setHandler(recordingHandler(calls, currentAlias: 'aby'));
      final service = AppIconService(platform: () => TargetPlatform.android);

      await service.sync(mosqueCode: 'aby');
      expect(await service.flushPending(), isFalse);
      expect(setIconCalls(calls), isEmpty);
      expect(calls.where((call) => call.method == 'getIcon'), hasLength(1));
    },
  );

  test(
    'repeated account changes before exit collapse into one flush',
    () async {
      final calls = <MethodCall>[];
      setHandler(recordingHandler(calls));
      final service = AppIconService(platform: () => TargetPlatform.android);

      await service.sync(mosqueCode: 'aby');
      await service.sync(mosqueCode: 'razi');
      expect(setIconCalls(calls), isEmpty);

      expect(await service.flushPending(), isTrue);
      expect(setIconCalls(calls), hasLength(1));
      expect((setIconCalls(calls).single.arguments as Map)['alias'], 'razi');

      await service.sync();
      expect(setIconCalls(calls), hasLength(1), reason: 'still queued');
      expect(await service.flushPending(), isTrue);
      expect(setIconCalls(calls), hasLength(2));
      expect(setIconCalls(calls).last.arguments, <String, Object?>{
        'alias': 'default',
        'iosIcon': null,
        'label': 'رقيم',
      });
    },
  );

  test('switching to an already applied icon needs no platform call', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.android);

    await service.sync(mosqueCode: 'aby');
    await service.flushPending();
    await service.sync(mosqueCode: 'razi');
    await service.flushPending();
    expect(setIconCalls(calls), hasLength(2));

    await service.sync(mosqueCode: 'razi');
    expect(await service.flushPending(), isFalse);
    expect(setIconCalls(calls), hasLength(2));
  });

  test(
    'iOS applies immediately because the system alert needs an active app',
    () async {
      final calls = <MethodCall>[];
      setHandler(recordingHandler(calls));
      final service = AppIconService(platform: () => TargetPlatform.iOS);

      await service.sync(mosqueCode: 'aby');
      expect(setIconCalls(calls), hasLength(1));
      expect(setIconCalls(calls).single.arguments, <String, Object?>{
        'alias': 'aby',
        'iosIcon': 'AppIcon-ABY',
        'label': 'جامع سيدنا عمار بن ياسر',
      });

      await service.sync(mosqueCode: 'razi');
      expect(setIconCalls(calls), hasLength(2));
      expect(
        (setIconCalls(calls).last.arguments as Map)['iosIcon'],
        'AppIcon-RAZI',
      );

      await service.sync();
      expect(setIconCalls(calls), hasLength(3));
      expect((setIconCalls(calls).last.arguments as Map)['alias'], 'default');
    },
  );

  test('iOS hydration avoids a redundant confirmation alert', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls, currentAlias: 'AppIcon-ABY'));
    final service = AppIconService(platform: () => TargetPlatform.iOS);

    await service.sync(mosqueCode: 'aby');
    expect(setIconCalls(calls), isEmpty);
    expect(calls.where((call) => call.method == 'getIcon'), hasLength(1));
  });

  test('Windows is a no-op: no channel calls, apply returns false', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.windows);

    await service.sync(mosqueCode: 'aby');
    expect(await service.flushPending(), isFalse);
    expect(await service.apply(MosqueAppIcon.razi), isFalse);
    expect(await service.current(), MosqueAppIcon.raqim);
    expect(calls, isEmpty);
  });

  test(
    'missing plugin returns false, keeps the request, and never throws',
    () async {
      final calls = <MethodCall>[];
      setHandler(
        recordingHandler(
          calls,
          errorFor: (call) =>
              call.method == 'setIcon' ? MissingPluginException() : null,
        ),
      );
      final service = AppIconService(platform: () => TargetPlatform.android);

      await service.sync(mosqueCode: 'aby');
      expect(await service.flushPending(), isFalse);
      expect(await service.flushPending(), isFalse);
      expect(
        setIconCalls(calls),
        hasLength(2),
        reason: 'a failed flush stays pending',
      );
    },
  );

  test(
    'PlatformException keeps the request so the next exit retries',
    () async {
      final calls = <MethodCall>[];
      setHandler(
        recordingHandler(
          calls,
          errorFor: (call) => call.method == 'setIcon'
              ? PlatformException(code: 'boom', message: 'nope')
              : null,
        ),
      );
      final service = AppIconService(platform: () => TargetPlatform.android);

      await service.sync(mosqueCode: 'aby');
      expect(await service.flushPending(), isFalse);
      expect(setIconCalls(calls), hasLength(1));

      expect(await service.flushPending(), isFalse);
      expect(
        setIconCalls(calls),
        hasLength(2),
        reason: 'not cleared on failure',
      );

      expect(await service.flushPending(), isFalse);
      expect(setIconCalls(calls), hasLength(3));
    },
  );

  test(
    'apply is the immediate low-level path and marks the icon applied',
    () async {
      final calls = <MethodCall>[];
      setHandler(recordingHandler(calls));
      final service = AppIconService(platform: () => TargetPlatform.android);

      expect(await service.apply(MosqueAppIcon.aby), isTrue);
      expect(setIconCalls(calls), hasLength(1));

      await service.sync(mosqueCode: 'aby');
      expect(await service.flushPending(), isFalse);
      expect(setIconCalls(calls), hasLength(1));
    },
  );

  test('current() maps native aliases back to the enum', () async {
    final calls = <MethodCall>[];
    String? alias = 'aby';
    setHandler((call) async {
      calls.add(call);
      if (call.method != 'getIcon') fail('Unexpected method "${call.method}"');
      return alias;
    });
    final service = AppIconService(platform: () => TargetPlatform.android);

    expect(await service.current(), MosqueAppIcon.aby);

    alias = 'AppIcon-RAZI';
    expect(await service.current(), MosqueAppIcon.razi);

    alias = 'default';
    expect(await service.current(), MosqueAppIcon.raqim);

    expect(calls.every((call) => call.method == 'getIcon'), isTrue);
  });

  test('current() falls back to raqim when the channel throws', () async {
    final calls = <MethodCall>[];
    setHandler(
      recordingHandler(
        calls,
        errorFor: (call) => PlatformException(code: 'unavailable'),
      ),
    );
    final service = AppIconService(platform: () => TargetPlatform.android);

    expect(await service.current(), MosqueAppIcon.raqim);
    expect(calls, hasLength(1));
  });

  test('only setIcon/getIcon ever reach the channel', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls, currentAlias: 'razi'));
    final service = AppIconService(platform: () => TargetPlatform.android);

    await service.sync(mosqueCode: 'aby');
    await service.flushPending();
    await service.sync(mosqueCode: 'razi');
    await service.flushPending();
    await service.sync();
    await service.flushPending();
    await service.current();

    expect(calls.map((call) => call.method), [
      'getIcon', // hydration on the first sync
      'setIcon',
      'setIcon',
      'setIcon',
      'getIcon',
    ]);
  });
}
