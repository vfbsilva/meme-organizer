import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/meme_provider.dart';
import 'screens/feed_screen.dart';
import 'screens/folders_screen.dart';
import 'screens/trash_screen.dart';
import 'screens/duplicates_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MemeOrganizerApp());
}

class MemeOrganizerApp extends StatelessWidget {
  const MemeOrganizerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => MemeProvider()..init(),
      child: Builder(
        builder: (context) {
          final themeMode =
              context.select<MemeProvider, ThemeMode>((p) => p.themeMode);
          return MaterialApp(
            title: 'Meme Organizer',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.orange,
                brightness: Brightness.light,
              ),
            ),
            darkTheme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(
                seedColor: Colors.orange,
                brightness: Brightness.dark,
              ),
            ),
            themeMode: themeMode,
            home: const FeedScreen(),
            routes: {
              '/folders': (c) => const FoldersScreen(),
              '/trash': (c) => const TrashScreen(),
              '/duplicates': (c) => const DuplicatesScreen(),
            },
          );
        },
      ),
    );
  }
}
