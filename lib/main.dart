import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'data/bookmark_repository.dart';
import 'ui/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await BookmarkRepository.init();
  runApp(MaterialApp(
    title: 'Video Vault',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
    home: const HomeScreen(),
  ));
}
