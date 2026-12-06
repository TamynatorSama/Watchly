import 'package:flutter_test/flutter_test.dart';
import 'package:movie_streaming_app/services/ad_guard.dart';
import 'package:movie_streaming_app/services/stream_server.dart';
import 'package:webview_flutter/webview_flutter.dart';

NavigationDecision decide(String url, {bool mainFrame = true}) =>
    AdGuard.decide(NavigationRequest(url: url, isMainFrame: mainFrame));

void main() {
  group('AdGuard page navigation', () {
    test('allows every stream server, including subdomains', () {
      for (final server in StreamServer.values) {
        final url = server.url(tmdbId: 1, isMovie: true);
        expect(decide(url), NavigationDecision.navigate, reason: url);
      }
      expect(
        decide('https://www.vidy.st/tv/1/1/2'),
        NavigationDecision.navigate,
      );
    });

    test('blocks popups and redirects to any other site', () {
      expect(
        decide('https://unknown-ads.example/x'),
        NavigationDecision.prevent,
      );
      expect(
        decide('https://vidlink.pro.evil.com/'),
        NavigationDecision.prevent,
      );
      expect(decide('about:blank'), NavigationDecision.prevent);
      expect(decide('intent://x#Intent;end'), NavigationDecision.prevent);
    });
  });

  group('AdGuard embedded frames', () {
    test('allows normal frames', () {
      expect(
        decide('https://cdn.example/player', mainFrame: false),
        NavigationDecision.navigate,
      );
      expect(
        decide('about:blank', mainFrame: false),
        NavigationDecision.navigate,
      );
    });

    test('blocks ad networks and app redirects', () {
      expect(
        decide('https://a.adsterra.com/x', mainFrame: false),
        NavigationDecision.prevent,
      );
      expect(
        decide('market://details?id=x', mainFrame: false),
        NavigationDecision.prevent,
      );
    });
  });

  group('StreamServer.url', () {
    test('VidLink', () {
      expect(
        StreamServer.vidLink.url(tmdbId: 550, isMovie: true),
        startsWith('https://vidlink.pro/movie/550?'),
      );
      final tv = StreamServer.vidLink.url(
        tmdbId: 1399,
        isMovie: false,
        season: 2,
        episode: 3,
      );
      expect(tv, startsWith('https://vidlink.pro/tv/1399/2/3?'));
      expect(tv, contains('nextbutton=true'));
    });

    test('Vidy', () {
      final movie = StreamServer.vidy.url(tmdbId: 550, isMovie: true);
      expect(movie, startsWith('https://www.vidy.st/movie/550?'));
      expect(movie, isNot(contains('nextEpisode')));
      final tv = StreamServer.vidy.url(
        tmdbId: 1399,
        isMovie: false,
        season: 2,
        episode: 3,
      );
      expect(tv, startsWith('https://www.vidy.st/tv/1399/2/3?'));
      expect(tv, contains('nextEpisode=true'));
    });
  });
}
