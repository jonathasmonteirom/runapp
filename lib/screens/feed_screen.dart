import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/models.dart';
import '../widgets/mini_mapa_card.dart';

class FeedScreen extends StatefulWidget {
  final Usuario usuario;

  const FeedScreen({super.key, required this.usuario});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  List<PostagemFeed> _postagens = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarFeed();
  }

  Future<void> _carregarFeed() async {
    final dados = await DatabaseHelper.instance.listarFeed(widget.usuario.id);
    if (mounted) {
      setState(() {
        _postagens = dados;
        _carregando = false;
      });
    }
  }

  String _formatarTempo(int segundos) {
    final min = (segundos ~/ 60).toString().padLeft(2, '0');
    final seg = (segundos % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  IconData _iconeModalidade(String tipo) {
    switch (tipo.toLowerCase()) {
      case 'ciclismo':
        return Icons.directions_bike;
      case 'caminhada':
        return Icons.directions_walk;
      default:
        return Icons.directions_run;
    }
  }

  String _labelModalidade(String tipo) {
    switch (tipo.toLowerCase()) {
      case 'ciclismo':
        return 'Ciclismo';
      case 'caminhada':
        return 'Caminhada';
      default:
        return 'Corrida';
    }
  }

  Future<void> _curtir(int postagemId) async {
    await DatabaseHelper.instance.alternarCurtida(postagemId, widget.usuario.id);
    await _carregarFeed();
  }

  Future<void> _removerDoFeed(int postagemId) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover do Feed'),
        content: const Text(
          'Remover esta publicação do Feed? (O treino continuará salvo no seu Perfil)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remover', style: TextStyle(color: Color(0xFFFF4B4B))),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await DatabaseHelper.instance.removerPostagemFeed(postagemId);
      await _carregarFeed();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFFF4B4B)));
    }

    return RefreshIndicator(
      color: const Color(0xFFFF4B4B),
      onRefresh: _carregarFeed,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          const Text(
            'Feed de Atividades',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          if (_postagens.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 40),
              child: Center(
                child: Text(
                  'Nenhuma atividade publicada no feed ainda.',
                  style: TextStyle(color: Theme.of(context).hintColor),
                ),
              ),
            )
          else
            ..._postagens.map((post) => _buildCardPostagem(post)),
        ],
      ),
    );
  }

  Widget _buildCardPostagem(PostagemFeed post) {
    final ehDono = post.usuarioId == widget.usuario.id;

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 21,
                backgroundColor: const Color(0xFFFF4B4B),
                child: ClipOval(
                  child: Image.network(
                    post.fotoUsuario,
                    width: 38,
                    height: 38,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                    const Icon(Icons.person, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.nomeUsuario,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(255, 75, 75, 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _iconeModalidade(post.tipoAtividade),
                            size: 13,
                            color: const Color(0xFFFF4B4B),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _labelModalidade(post.tipoAtividade),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFFF4B4B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (ehDono)
                IconButton(
                  onPressed: () => _removerDoFeed(post.postagemId),
                  icon: Icon(Icons.cancel_outlined, color: Theme.of(context).hintColor),
                  tooltip: 'Remover do Feed',
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (post.rota.isNotEmpty) MiniMapaCard(rota: post.rota),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _statItem(
                        'Distância',
                        '${post.distanciaTotalKm.toStringAsFixed(2)} km',
                      ),
                    ),
                    Expanded(
                      child: _statItem(
                        'Tempo',
                        _formatarTempo(post.tempoPercorridoSegundos),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _statItem(
                        'Ritmo',
                        '${post.velocidadeMedia.toStringAsFixed(1)} km/h',
                      ),
                    ),
                    Expanded(
                      child: _statItem(
                        'Calorias',
                        '${post.calorias.round()} kcal',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _curtir(post.postagemId),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    post.curtiu ? Icons.favorite : Icons.favorite_border,
                    color: post.curtiu
                        ? const Color(0xFFFF4B4B)
                        : Theme.of(context).hintColor,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${post.totalCurtidas} Curtidas',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: post.curtiu
                          ? const Color(0xFFFF4B4B)
                          : Theme.of(context).hintColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statItem(String titulo, String valor) {
    return Column(
      children: [
        Text(
          titulo,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).hintColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: Color(0xFFFF4B4B),
          ),
        ),
      ],
    );
  }
}