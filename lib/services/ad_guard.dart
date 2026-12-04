import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'stream_server.dart';

/// Keeps ads, popups and redirects out of the embedded player.
///
/// Two layers:
/// 1. [decide] — the top-level page may only ever be the player site.
///    Popups and redirects to anything else are cancelled, so new ad
///    domains are blocked without needing to be listed.
/// 2. [script] — injected into the player page to stop `window.open`
///    popunders and external link hijacks before they fire.
class AdGuard {
  AdGuard._();

  /// Sites the player page itself is allowed to be on: every stream server.
  static final List<String> allowedHosts = [
    for (final server in StreamServer.values) server.host,
  ];

  static bool isAllowedHost(String host) =>
      allowedHosts.any((h) => host == h || host.endsWith('.$h'));

  /// Known ad / popup networks, blocked even inside embedded frames.
  static const List<String> _blockedHostParts = [
    'brightdata',
    'bright-data',
    'brightadnetwork',
    'bright-ad',
    'doubleclick.net',
    'googlesyndication',
    'googleadservices',
    'adservice',
    'adnxs.com',
    'adsrvr.org',
    'popads',
    'popcash',
    'popunder',
    'popmyads',
    'adskeeper',
    'adsterra',
    'propellerads',
    'monetag',
    'onclicka',
    'onclkds',
    'exoclick',
    'juicyads',
    'trafficjunky',
    'trafficstars',
    'tsyndicate',
    'hilltopads',
    'clickadu',
    'clickaine',
    'adcash',
    'admaven',
    'ad-maven',
    'galaksion',
    'zeropark',
    'richpush',
    'pushground',
    'a-ads.com',
    'bidvertiser',
    'mgid.com',
    'taboola',
    'outbrain',
    'revcontent',
  ];

  static bool _isAdHost(String host) =>
      _blockedHostParts.any((part) => host.contains(part));

  /// Navigation filter for the player WebView.
  static NavigationDecision decide(NavigationRequest request) {
    final uri = Uri.tryParse(request.url);
    final scheme = uri?.scheme.toLowerCase() ?? '';
    final host = uri?.host.toLowerCase() ?? '';
    final isWeb = scheme == 'http' || scheme == 'https';

    final bool allow;
    if (request.isMainFrame) {
      // The page itself (and anything a popup tries to load into it)
      // must stay on the player site.
      allow = isWeb && isAllowedHost(host);
    } else if (isWeb) {
      allow = !_isAdHost(host);
    } else {
      // Frames may use about:blank / blob: / data:. Anything else
      // (intent://, market://, ...) is an ad trying to open another app.
      allow = scheme == 'about' || scheme == 'blob' || scheme == 'data';
    }

    if (!allow) debugPrint('AdGuard blocked: ${request.url}');
    return allow ? NavigationDecision.navigate : NavigationDecision.prevent;
  }

  /// JS run inside the player page. Safe to run more than once.
  static final String script = _buildScript();

  static String _buildScript() {
    final hostsJson = allowedHosts.map((h) => "'$h'").join(',');
    return '''
(function () {
  if (window.__adGuard) return;
  window.__adGuard = true;

  var allowed = [$hostsJson];
  function isAllowed(host) {
    host = (host || '').toLowerCase();
    return allowed.some(function (h) {
      return host === h || host.slice(-(h.length + 1)) === '.' + h;
    });
  }

  // Popunders: hand back a dummy window so ad scripts think it worked
  // and don't fall back to redirecting the page.
  var fakeWindow = {
    closed: false,
    close: function () {}, focus: function () {}, blur: function () {},
    postMessage: function () {},
    document: { write: function () {}, writeln: function () {}, close: function () {} },
    location: { href: '', replace: function () {}, assign: function () {} }
  };
  function noOpen() { return fakeWindow; }
  try {
    Object.defineProperty(window, 'open', { value: noOpen, writable: false, configurable: false });
  } catch (e) {
    window.open = noOpen;
  }

  // Links that would leave the player site.
  document.addEventListener('click', function (e) {
    var el = e.target;
    var a = el && el.closest ? el.closest('a[href]') : null;
    if (!a) return;
    var url;
    try { url = new URL(a.href, location.href); } catch (_) { return; }
    var external = !/^https?:\$/.test(url.protocol) || !isAllowed(url.hostname);
    if (external || a.target === '_blank') {
      e.preventDefault();
      e.stopImmediatePropagation();
    }
  }, true);
})();
''';
  }
}
