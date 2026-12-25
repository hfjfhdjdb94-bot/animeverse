import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'store.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (cloud) await Supabase.initialize(url: supaUrl, anonKey: supaKey);
  await store.load();
  runApp(MaterialApp(
    title: 'AnimeVerse AI',
    debugShowCheckedModeBanner: false,
    theme: theme(Brightness.light),
    darkTheme: theme(Brightness.dark),
    home: const Home(),
  ));
}

ThemeData theme(Brightness b) => ThemeData(
    useMaterial3: true, brightness: b, colorSchemeSeed: const Color(0xFF5B45C9));
