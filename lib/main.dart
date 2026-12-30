import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/meme_provider.dart';
import 'screens/feed_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MemeOrganizerApp());
}

class MemeOrganizerApp extends StatefulWidget {
  const MemeOrganizerApp({super.key});
  @override
  State<MemeOrganizerApp> createState() => _MemeOrganizerAppState();
}

class _MemeOrganizerAppState extends State<MemeOrganizerApp> {
  bool _dark = false;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => MemeProvider()..init(),
      child: Consumer<MemeProvider>(
        builder: (context, provider, _) {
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
            themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
            home: const FeedScreen(),
          );
        },
      ),
    );
  }
}
