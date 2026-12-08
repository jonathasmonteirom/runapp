import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import '../main.dart';
import '../models/models.dart';
import 'feed_screen.dart';
import 'login_screen.dart';
import 'perfil_screen.dart';
import 'treino_screen.dart';

class HomeScreen extends StatefulWidget {
  final Usuario usuario;

  const HomeScreen({super.key, required this.usuario});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _abaAtual = 0;
  late Usuario _usuarioAtual;
  int _refreshKey = 0;

  @override
  void initState() {
    super.initState();
    _usuarioAtual = widget.usuario;
  }

  Future<void> _recarregarUsuario() async {
    final atualizado = await DatabaseHelper.instance.buscarUsuarioPorId(_usuarioAtual.id);
    if (atualizado != null && mounted) {
      setState(() {
        _usuarioAtual = atualizado;
        _refreshKey++;
      });
    }
  }

  void _mudarAba(int index) {
    setState(() {
      _abaAtual = index;
      _refreshKey++;
    });
  }

  Future<void> _sair() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('usuario_id');

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEscuro = Theme.of(context).brightness == Brightness.dark;

    final telas = [
      FeedScreen(
        key: ValueKey('feed_$_refreshKey'),
        usuario: _usuarioAtual,
      ),
      TreinoScreen(
        usuario: _usuarioAtual,
        onTreinoSalvo: (bool foiPostado) {
          _mudarAba(foiPostado ? 0 : 2);
        },
      ),
      PerfilScreen(
        key: ValueKey('perfil_$_refreshKey'),
        usuario: _usuarioAtual,
        onPerfilAtualizado: _recarregarUsuario,
        onPostadoNoFeed: () => _mudarAba(0),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        title: const Row(
          children: [
            Icon(Icons.directions_run, color: Color(0xFFFF4B4B), size: 28),
            SizedBox(width: 8),
            Text(
              'RunApp',
              style: TextStyle(
                color: Color(0xFFFF4B4B),
                fontWeight: FontWeight.w800,
                fontSize: 23,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: alternarTemaGlobal,
            tooltip: 'Alternar tema',
            icon: Icon(isEscuro ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            onPressed: _sair,
            tooltip: 'Sair da conta',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _abaAtual,
        children: telas,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _abaAtual,
        onDestinationSelected: _mudarAba,
        indicatorColor: const Color.fromRGBO(255, 75, 75, 0.15),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: Color(0xFFFF4B4B)),
            label: 'Feed',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_run_outlined),
            selectedIcon: Icon(Icons.directions_run, color: Color(0xFFFF4B4B)),
            label: 'Treinar',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: Color(0xFFFF4B4B)),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}