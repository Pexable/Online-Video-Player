import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import '../data/bookmark_repository.dart';
import '../models/video_bookmark.dart';
import '../services/extractor_service.dart';
import 'browser_view.dart';
import 'player_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final input = TextEditingController();
  String query = '';
  bool checking = false;
  final subs = <StreamSubscription>[];

  @override
  void initState() {
    super.initState();
    subs.add(BookmarkRepository.watch().listen((_) => setState(() {})));
    final share = ReceiveSharingIntent.instance;
    subs.add(share.getMediaStream().listen(shared));
    share.getInitialMedia().then((m) {
      shared(m);
      share.reset();
    });
  }

  @override
  void dispose() {
    for (final s in subs) {
      s.cancel();
    }
    input.dispose();
    super.dispose();
  }

  void shared(List<SharedMediaFile> files) {
    if (!mounted || files.isEmpty) return;
    input.text = files.first.path;
    WidgetsBinding.instance.addPostFrameCallback((_) => extract());
    WidgetsBinding.instance.scheduleFrame();
  }

  String? urlIn(String text) => RegExp(r'https?://\S+').firstMatch(text)?.group(0);

  void play(VideoBookmark b) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => PlayerScreen(bookmark: b)));

  VideoBookmark create(String page, String title, Found f) => VideoBookmark(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title, pageUrl: page, streamUrl: f.url, headers: f.headers,
      thumbnailUrl: f.thumbnail, lastFetchedAt: DateTime.now());

  void extract() {
    final url = urlIn(input.text);
    if (url == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Enter a valid http(s) link')));
      return;
    }
    if (ExtractorService.isMedia(url)) {
      play(create(url, Uri.parse(url).pathSegments.last, Found(url, {})));
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (screen) => Scaffold(
          appBar: AppBar(title: const Text('Extractor')),
          body: BrowserView(
            url: url,
            onPick: (f, title) => Navigator.pushReplacement(screen,
                MaterialPageRoute(builder: (_) => PlayerScreen(bookmark: create(url, title, f)))),
          ),
        ),
      ),
    );
  }

  Future<void> checkLinks() async {
    setState(() => checking = true);
    for (final b in BookmarkRepository.all()) {
      await ExtractorService.check(b);
      if (BookmarkRepository.contains(b.id)) await BookmarkRepository.save(b);
    }
    if (mounted) setState(() => checking = false);
  }

  Future<void> updateSource(VideoBookmark b) async {
    var value = b.pageUrl;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Update Source URL'),
        content: TextFormField(initialValue: value, maxLines: 3, onChanged: (v) => value = v),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
        ],
      ),
    );
    final url = urlIn(value);
    if (ok != true || url == null || url == b.pageUrl) return;
    b
      ..pageUrl = url
      ..streamUrl = null // rescanned on next play
      ..headers = {}
      ..status = BookmarkStatus.expired;
    await BookmarkRepository.save(b);
  }

  @override
  Widget build(BuildContext context) {
    final list = BookmarkRepository.all()
        .where((b) => '${b.title} ${b.pageUrl}'.toLowerCase().contains(query.toLowerCase()))
        .toList();
    const colors = [Colors.green, Colors.orange, Colors.red];
    const labels = ['Active', 'Expired', 'Needs Relink'];
    return Scaffold(
      appBar: AppBar(title: const Text('Video Vault'), actions: [
        TextButton.icon(
            onPressed: checking ? null : checkLinks,
            icon: const Icon(Icons.health_and_safety),
            label: const Text('Check Links')),
      ]),
      body: Column(children: [
        if (checking) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            TextField(
                controller: input,
                decoration: const InputDecoration(labelText: 'Video or page URL', border: OutlineInputBorder())),
            const SizedBox(height: 8),
            Row(children: [
              OutlinedButton(
                  onPressed: () async =>
                      input.text = (await Clipboard.getData('text/plain'))?.text ?? '',
                  child: const Text('Paste')),
              const SizedBox(width: 8),
              FilledButton(onPressed: extract, child: const Text('Extract')),
            ]),
            TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search saved')),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final b = list[i];
              return Card(
                child: ListTile(
                  leading: b.thumbnailUrl == null
                      ? const Icon(Icons.movie)
                      : Image.network(b.thumbnailUrl!, width: 64, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.movie)),
                  title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text(labels[b.status.index], style: TextStyle(color: colors[b.status.index])),
                  onTap: () => play(b),
                  trailing: PopupMenuButton<int>(
                    onSelected: (v) => v == 0 ? updateSource(b) : BookmarkRepository.delete(b.id),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 0, child: Text('Update Source URL')),
                      PopupMenuItem(value: 1, child: Text('Delete')),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
