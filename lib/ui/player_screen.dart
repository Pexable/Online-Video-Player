import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';
import '../data/bookmark_repository.dart';
import '../models/video_bookmark.dart';
import '../player/video_controller.dart';
import 'browser_view.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.bookmark});
  final VideoBookmark bookmark;
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final c = AppPlayerController(widget.bookmark);

  @override
  void initState() {
    super.initState();
    c.start();
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> redetect() async {
    await c.player.pause();
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      builder: (sheet) => Column(children: [
        const ListTile(title: Text('Re-detect Video'), trailing: CloseButton()),
        Expanded(
          child: BrowserView(
            url: c.bookmark.pageUrl,
            onPick: (f, _) {
              Navigator.pop(sheet);
              c.use(f);
            },
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controls = MaterialVideoControlsThemeData(
      volumeGesture: true,
      brightnessGesture: true,
      seekGesture: true,
      seekOnDoubleTap: true,
      topButtonBar: [
        const Spacer(),
        MaterialCustomButton(icon: const Icon(Icons.refresh), onPressed: c.refresh),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(c.bookmark.title)),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => ListView(children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: MaterialVideoControlsTheme(
              normal: controls,
              fullscreen: controls,
              child: Video(controller: c.video),
            ),
          ),
          if (c.busy) const LinearProgressIndicator(),
          if (c.message.isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(c.message)),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(
                icon: const Icon(Icons.bookmark_add),
                label: Text(BookmarkRepository.contains(c.bookmark.id) ? 'Saved' : 'Save for Later'),
                onPressed: () async {
                  await BookmarkRepository.save(c.bookmark);
                  if (mounted) setState(() {});
                },
              ),
              OutlinedButton.icon(
                  icon: const Icon(Icons.refresh), label: const Text('Refresh Stream'), onPressed: c.refresh),
              OutlinedButton.icon(
                  icon: const Icon(Icons.search), label: const Text('Re-detect Video'), onPressed: redetect),
            ]),
          ),
        ]),
      ),
    );
  }
}
