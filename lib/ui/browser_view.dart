import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../services/extractor_service.dart';

/// Ad-blocked browser used by Extractor mode and the Re-detect sheet.
class BrowserView extends StatefulWidget {
  const BrowserView({super.key, required this.url, required this.onPick});
  final String url;
  final void Function(Found found, String title) onPick;
  @override
  State<BrowserView> createState() => _BrowserViewState();
}

class _BrowserViewState extends State<BrowserView> {
  final found = <String, Found>{};
  InAppWebViewController? web;
  Uri? current;
  bool loaded = false;

  void add(Found f) {
    if (mounted && (!found.containsKey(f.url) || f.thumbnail != null)) {
      setState(() => found[f.url] = f);
    }
  }

  Future<void> pick(Found f) async {
    final title = await web?.getTitle();
    if (mounted) widget.onPick(f, title ?? Uri.parse(widget.url).host);
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Expanded(
          child: InAppWebView(
            initialUrlRequest: URLRequest(url: WebUri(widget.url)),
            initialSettings: ExtractorService.settings(),
            initialUserScripts: ExtractorService.scripts(),
            onWebViewCreated: (c) {
              web = c;
              ExtractorService.hook(c, add);
            },
            onCreateWindow: (c, a) async => false,
            shouldOverrideUrlLoading: (c, a) async => ExtractorService.policy(a, current, loaded),
            shouldInterceptRequest: (c, r) => ExtractorService.intercept(r, add),
            onLoadStop: (c, u) {
              loaded = true;
              current = u;
            },
          ),
        ),
        if (found.isNotEmpty)
          SizedBox(
            height: 150,
            child: ListView(children: [
              for (final f in found.values)
                ListTile(
                  dense: true,
                  title: Text(f.url, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: TextButton(
                      onPressed: () => pick(f), child: const Text('Use This Link & Play')),
                ),
            ]),
          ),
        if (found.isNotEmpty)
          SafeArea(
            top: false,
            child: FilledButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Play in Native Player'),
              onPressed: () => pick(ExtractorService.best(found.values.toList())!),
            ),
          ),
      ]);
}
