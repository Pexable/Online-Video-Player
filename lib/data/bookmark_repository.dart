import 'package:hive_flutter/hive_flutter.dart';
import '../models/video_bookmark.dart';

class BookmarkRepository {
  static late Box _box;
  static Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox('bookmarks');
  }

  static Stream<BoxEvent> watch() => _box.watch();
  static bool contains(String id) => _box.containsKey(id);
  static List<VideoBookmark> all() =>
      _box.values.map((e) => VideoBookmark.fromMap(e as Map)).toList().reversed.toList();
  static Future<void> save(VideoBookmark b) => _box.put(b.id, b.toMap());
  static Future<void> delete(String id) => _box.delete(id);
}
