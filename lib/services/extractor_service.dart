import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import '../models/video_bookmark.dart';

class Found {
  Found(this.url, this.headers, [this.thumbnail]);
  final String url;
  final Map<String, String> headers;
  final String? thumbnail;
}

class ExtractorService {
  static const adHosts = [
    'doubleclick.net', 'googlesyndication.com', 'googleadservices.com', 'google-analytics.com',
    'adnxs.com', 'popads.net', 'popcash.net', 'propellerads.com', 'adsterra.com', 'exoclick.com',
    'taboola.com', 'outbrain.com', 'onclickads.net', 'juicyads.com', 'hilltopads.net',
  ];

  static bool isAd(Uri u) => adHosts.any((h) => u.host == h || u.host.endsWith('.$h'));
  static bool isMedia(String url) {
    final u = Uri.tryParse(url);
    return u != null && u.scheme.startsWith('http') &&
        RegExp(r'\.(m3u8|mp4|mkv|webm|mpd)$', caseSensitive: false).hasMatch(u.path);
  }

  static InAppWebViewSettings settings() => InAppWebViewSettings(
        useShouldOverrideUrlLoading: true,
        useShouldInterceptRequest: true,
        supportMultipleWindows: true,
        javaScriptCanOpenWindowsAutomatically: false,
        mediaPlaybackRequiresUserGesture: false,
        contentBlockers: [
          for (final h in adHosts)
            ContentBlocker(
              trigger: ContentBlockerTrigger(urlFilter: '.*${h.replaceAll('.', r'\.')}.*'),
              action: ContentBlockerAction(type: ContentBlockerActionType.BLOCK),
            ),
        ],
      );

  static UnmodifiableListView<UserScript> scripts() => UnmodifiableListView([
        UserScript(
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
          source: r'''
window.open = function(){ return null; };
setInterval(function(){
  document.querySelectorAll('video, video source').forEach(function(v){
    var s = v.currentSrc || v.src;
    var p = v.poster || (document.querySelector('meta[property="og:image"]') || {}).content || '';
    if (s && s.indexOf('http') === 0 && window.flutter_inappwebview)
      window.flutter_inappwebview.callHandler('media', s, location.href, navigator.userAgent, p);
  });
}, 1500);
''',
        ),
      ]);

  static void hook(InAppWebViewController c, void Function(Found) onFound) {
    c.addJavaScriptHandler(handlerName: 'media', callback: (a) {
      final url = a[0].toString();
      final poster = a[3].toString();
      if (isMedia(url) && !isAd(Uri.parse(url))) {
        onFound(Found(url, {'Referer': a[1].toString(), 'User-Agent': a[2].toString()},
            poster.startsWith('http') ? poster : null));
      }
    });
  }

  static Future<WebResourceResponse?> intercept(
      WebResourceRequest r, void Function(Found) onFound) async {
    if (isAd(r.url)) return WebResourceResponse(contentType: 'text/plain', data: Uint8List(0));
    final url = r.url.toString();
    if (isMedia(url)) {
      final h = Map<String, String>.from(r.headers ?? {})
        ..removeWhere((k, _) => !['referer', 'user-agent', 'origin'].contains(k.toLowerCase()));
      onFound(Found(url, h));
    }
    return null;
  }

  /// Blocks ads, app-intent links and script-driven cross-site redirects.
  static NavigationActionPolicy policy(NavigationAction a, Uri? current, bool loaded) {
    final u = a.request.url;
    if (u == null || !['http', 'https', 'about', 'blob', 'data'].contains(u.scheme) || isAd(u)) {
      return NavigationActionPolicy.CANCEL;
    }
    final redirect = loaded && a.isForMainFrame && a.hasGesture != true && u.host != current?.host;
    return redirect ? NavigationActionPolicy.CANCEL : NavigationActionPolicy.ALLOW;
  }

  static Found? best(List<Found> list) {
    if (list.isEmpty) return null;
    int score(Found f) => f.url.contains('master') ? 0 : f.url.contains('.m3u8') ? 1 : 2;
    return ([...list]..sort((a, b) => score(a) - score(b))).first;
  }

  /// Background scan of a source page.
  static Future<Found?> extract(String pageUrl) async {
    if (isMedia(pageUrl)) return Found(pageUrl, {});
    final found = <Found>[];
    final done = Completer<void>();
    var loaded = false;
    Uri? current;
    void add(Found f) {
      if (found.isEmpty) {
        Future.delayed(const Duration(seconds: 4), () {
          if (!done.isCompleted) done.complete();
        });
      }
      found.add(f);
    }

    final web = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(pageUrl)),
      initialSettings: settings(),
      initialUserScripts: scripts(),
      onWebViewCreated: (c) => hook(c, add),
      onCreateWindow: (c, a) async => false,
      shouldOverrideUrlLoading: (c, a) async => policy(a, current, loaded),
      shouldInterceptRequest: (c, r) => intercept(r, add),
      onLoadStop: (c, url) async {
        loaded = true;
        current = url;
        await c.evaluateJavascript(source: "document.querySelector('video')?.play()");
      },
    );
    try {
      await web.run();
      await done.future.timeout(const Duration(seconds: 25), onTimeout: () {});
    } finally {
      await web.dispose();
    }
    return best(found);
  }

  static Future<int> _code(String url, Map<String, String> headers) async {
    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url))..headers.addAll(headers);
      if (isMedia(url)) req.headers['Range'] = 'bytes=0-0';
      return (await client.send(req).timeout(const Duration(seconds: 12))).statusCode;
    } finally {
      client.close(); // body is never downloaded
    }
  }

  static Future<void> check(VideoBookmark b) async {
    try {
      if (b.streamUrl != null && await _code(b.streamUrl!, b.headers) < 400) {
        b.status = BookmarkStatus.active;
        return;
      }
    } catch (_) {}
    try {
      final page = await _code(b.pageUrl, {});
      b.status = page == 404 || page == 410 ? BookmarkStatus.needsRelink : BookmarkStatus.expired;
    } catch (_) {} // offline: keep previous status
  }
}
