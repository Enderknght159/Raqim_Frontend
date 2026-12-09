import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

class DeepLinkService {
  DeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks ?? AppLinks();

  static const String linkHost = 'links.raqim.app';
  static const String customScheme = 'raqim';
  static const String groupSegment = 'g';

  final AppLinks _appLinks;

  final ValueNotifier<Uri?> link = ValueNotifier<Uri?>(null);

  StreamSubscription<Uri>? _subscription;
  bool _initialized = false;

  bool get isInitialized => _initialized;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      _publish(await _appLinks.getInitialLink());
    } catch (_) {}

    _subscription = _appLinks.uriLinkStream.listen(
      _publish,
      onError: (Object _) {},
    );
  }

  void _publish(Uri? uri) {
    if (tokenFrom(uri) == null) return;
    link.value = uri;
  }

  static String? tokenFrom(Uri? uri) {
    if (uri == null) return null;

    final segments = <String>[
      // `raqim://g/<token>` parses the first segment as the host.
      if (uri.scheme.toLowerCase() == customScheme && uri.host.isNotEmpty)
        uri.host,
      ...uri.pathSegments,
    ];
    if (segments.length < 2) return null;
    if (segments.first != groupSegment) return null;

    final token = segments[1].trim();
    if (token.isEmpty || token.length > 200) return null;
    return token;
  }

  static String? locationFor(Uri? uri) {
    final token = tokenFrom(uri);
    if (token == null) return null;
    return '/g/${Uri.encodeComponent(token)}';
  }

  Future<void> dispose() async {
    final subscription = _subscription;
    _subscription = null;
    _initialized = false;
    await subscription?.cancel();
    link.dispose();
  }
}
