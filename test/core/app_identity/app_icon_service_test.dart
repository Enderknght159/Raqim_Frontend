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

  test('Android sync(aby) sends one setIcon call with the full payload', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.android);

    expect(await service.apply(MosqueAppIcon.aby), isTrue);
    expect(calls, hasLength(1));
    expect(calls.single.method, 'setIcon');
    expect(calls.single.arguments, <String, Object?>{
      'alias': 'aby',
      'iosIcon': 'AppIcon-ABY',
      'label': 'جامع سيدنا عمار بن ياسر',
    });

    // The already-applied icon is not sent again.
    await service.sync(mosqueCode: 'aby');
    expect(calls, hasLength(1));
  });

  test('repeated same sync is deduped, switching sends one more', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.android);

    await service.sync(mosqueCode: 'aby');
    await service.sync(mosqueCode: 'aby');
    expect(calls, hasLength(1), reason: 'same icon must not re-send');

    await service.sync(mosqueCode: 'razi');
    expect(calls, hasLength(2));
    expect(calls.last.arguments, <String, Object?>{
      'alias': 'razi',
      'iosIcon': 'AppIcon-RAZI',
      'label': 'جامع الرازي',
    });

    await service.sync();
    expect(calls, hasLength(3));
    expect(calls.last.arguments, <String, Object?>{
      'alias': 'default',
      'iosIcon': null,
      'label': 'رقيم',
    });
  });

  test('iOS sends the same payload, including iosIcon', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.iOS);

    await service.sync(mosqueCode: 'aby');
    expect(calls, hasLength(1));
    expect(calls.single.arguments, <String, Object?>{
      'alias': 'aby',
      'iosIcon': 'AppIcon-ABY',
      'label': 'جامع سيدنا عمار بن ياسر',
    });

    await service.sync(mosqueCode: 'razi');
    expect(calls, hasLength(2));
    expect((calls.last.arguments as Map)['iosIcon'], 'AppIcon-RAZI');
  });

  test('Windows is a no-op: no channel calls, apply returns false', () async {
    final calls = <MethodCall>[];
    setHandler(recordingHandler(calls));
    final service = AppIconService(platform: () => TargetPlatform.windows);

    await service.sync(mosqueCode: 'aby');
    expect(await service.apply(MosqueAppIcon.razi), isFalse);
    expect(await service.current(), MosqueAppIcon.raqim);
    expect(calls, isEmpty);
  });

  test('missing plugin returns false and never throws', () async {
    final service = AppIconService(platform: () => TargetPlatform.android);

    expect(await service.apply(MosqueAppIcon.aby), isFalse);
    expect(await service.current(), MosqueAppIcon.raqim);
  });

  test('PlatformException returns false and the next call is attempted', () async {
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

    expect(await service.apply(MosqueAppIcon.aby), isFalse);
    expect(calls, hasLength(1));

    expect(await service.apply(MosqueAppIcon.aby), isFalse);
    expect(calls, hasLength(2), reason: 'each requested icon is attempted');

    expect(await service.apply(MosqueAppIcon.razi), isFalse);
    expect(calls, hasLength(3));
  });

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
    await service.sync(mosqueCode: 'razi');
    await service.sync();
    await service.current();

    expect(calls.map((call) => call.method), [
      'setIcon',
      'setIcon',
      'setIcon',
      'getIcon',
    ]);
  });
}
