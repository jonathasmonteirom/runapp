import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'database/database_helper.dart';
import 'models/models.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

final ValueNotifier<ThemeMode> temaGlobalNotifier = ValueNotifier(ThemeMode.light);

Future<void> alternarTemaGlobal() async {
  final novoTema = temaGlobalNotifier.value == ThemeMode.light
      ? ThemeMode.dark
      : ThemeMode.light;
  temaGlobalNotifier.value = novoTema;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool('tema_escuro', novoTema == ThemeMode.dark);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final prefs = await SharedPreferences.getInstance();

  final isEscuro = prefs.getBool('tema_escuro') ?? false;
  temaGlobalNotifier.value = isEscuro ? ThemeMode.dark : ThemeMode.light;

  Usuario? usuarioSalvo;
  final usuarioId = prefs.getInt('usuario_id');
  if (usuarioId != null) {
    usuarioSalvo = await DatabaseHelper.instance.buscarUsuarioPorId(usuarioId);
  }

  runApp(RunApp(usuarioInicial: usuarioSalvo));
}

class RunApp extends StatelessWidget {
  final Usuario? usuarioInicial;

  const RunApp({super.key, this.usuarioInicial});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: temaGlobalNotifier,
      builder: (_, mode, __) {
        return MaterialApp(
          title: 'RunApp',
          debugShowCheckedModeBanner: false,
          themeMode: mode,
          theme: ThemeData(
            brightness: Brightness.light,
            scaffoldBackgroundColor: const Color(0xFFF0F2F5),
            cardColor: Colors.white,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFFF4B4B),
              brightness: Brightness.light,
            ),
            textTheme: GoogleFonts.poppinsTextTheme(ThemeData.light().textTheme),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFFF0F2F5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            scaffoldBackgroundColor: Colors.black,
            cardColor: const Color(0xFF1C1C1E),
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFFF4B4B),
              brightness: Brightness.dark,
            ),
            textTheme: GoogleFonts.poppinsTextTheme(ThemeData.dark().textTheme),
            inputDecorationTheme: InputDecorationTheme(
              filled: true,
              fillColor: const Color(0xFF2C2C2E),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          home: usuarioInicial != null
              ? HomeScreen(usuario: usuarioInicial!)
              : const LoginScreen(),
        );
      },
    );
  }
}