import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import '../data/bookmark_repository.dart';
import '../models/video_bookmark.dart';
import '../services/extractor_service.dart';

class AppPlayerController extends ChangeNotifier {
  AppPlayerController(this.bookmark) {
    video = VideoController(player);
    _errors = player.stream.error.listen((_) {
      if (!busy) _verify(const Duration(seconds: 4));
    });
  }

  final VideoBookmark bookmark;
  final player = Player();
  late final VideoController video;
  late final StreamSubscription _errors;
  Timer? _timer;
  String message = '';
  bool busy = false, _retried = false, _disposed = false;

  Future<void> start() => bookmark.streamUrl == null ? refresh() : _open();

  Future<void> _open() async {
    if (_disposed) return;
    await player.open(Media(bookmark.streamUrl!, httpHeaders: bookmark.headers));
    _verify(const Duration(seconds: 15));
  }

  /// Many mpv errors are harmless, so act only if playback is really stuck.
  void _verify(Duration wait) {
    _timer?.cancel();
    final before = player.state.position;
    _timer = Timer(wait, () async {
      final s = player.state;
      final ok = s.position != before || (s.duration > Duration.zero && !s.buffering);
      if (ok) {
        _retried = false;
      } else if (!_retried) {
        _retried = true;
        await refresh();
      } else {
        await _fail();
      }
    });
  }

  Future<void> refresh() async {
    if (busy || _disposed) return;
    busy = true;
    message = 'Finding a fresh stream…';
    notifyListeners();
    try {
      final f = await ExtractorService.extract(bookmark.pageUrl);
      if (_disposed) return;
      f == null ? await _fail() : await use(f);
    } catch (_) {
      await _fail();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> use(Found f) async {
    if (_disposed) return;
    bookmark
      ..streamUrl = f.url
      ..headers = f.headers
      ..thumbnailUrl = f.thumbnail ?? bookmark.thumbnailUrl
      ..lastFetchedAt = DateTime.now()
      ..status = BookmarkStatus.active;
    await persist();
    message = '';
    notifyListeners();
    await _open();
  }

  Future<void> _fail() async {
    if (_disposed) return;
    bookmark.status = BookmarkStatus.needsRelink;
    message = 'Could not play. Try "Re-detect Video".';
    await persist();
    notifyListeners();
  }

  Future<void> persist() async {
    if (BookmarkRepository.contains(bookmark.id)) await BookmarkRepository.save(bookmark);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _errors.cancel();
    player.dispose();
    super.dispose();
  }
}
