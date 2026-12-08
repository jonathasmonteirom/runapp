import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import '../models/models.dart';
import '../widgets/mini_mapa_card.dart';

class PerfilScreen extends StatefulWidget {
  final Usuario usuario;
  final VoidCallback onPerfilAtualizado;
  final VoidCallback onPostadoNoFeed;

  const PerfilScreen({
    super.key,
    required this.usuario,
    required this.onPerfilAtualizado,
    required this.onPostadoNoFeed,
  });

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  double _semanalKm = 0.0;
  double _totalKm = 0.0;
  List<double> _dadosGrafico = List.filled(7, 0.0);
  List<Treino> _treinos = [];
  bool _carregando = true;

  @override
  void initState() {
    super.initState();
    _carregarTudo();
  }

  Future<void> _carregarTudo() async {
    final db = DatabaseHelper.instance;
    final stats = await db.obterEstatisticasPerfil(widget.usuario.id);
    final grafico = await db.obterGraficoSemanal(widget.usuario.id);
    final historico = await db.listarTreinosUsuario(widget.usuario.id);

    if (mounted) {
      setState(() {
        _semanalKm = stats['semanal'] ?? 0.0;
        _totalKm = stats['total'] ?? 0.0;
        _dadosGrafico = grafico;
        _treinos = historico;
        _carregando = false;
      });
    }
  }

  Future<void> _abrirEdicaoPerfil() async {
    final nomeCtrl = TextEditingController(text: widget.usuario.nome);
    final fotoCtrl = TextEditingController(text: widget.usuario.fotoUrl);

    final salvou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Editar Perfil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nomeCtrl,
              decoration: const InputDecoration(labelText: 'Seu Nome'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: fotoCtrl,
              decoration: const InputDecoration(labelText: 'URL da Foto (Link)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () async {
              await DatabaseHelper.instance.atualizarPerfil(
                usuarioId: widget.usuario.id,
                nome: nomeCtrl.text,
                fotoUrl: fotoCtrl.text,
              );
              if (!ctx.mounted) return;
              Navigator.pop(ctx, true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4B4B),
              foregroundColor: Colors.white,
            ),
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (salvou == true) {
      widget.onPerfilAtualizado();
    }
  }

  Future<void> _postarNoFeed(int treinoId) async {
    try {
      await DatabaseHelper.instance.postarTreinoNoFeed(treinoId, widget.usuario.id);
      widget.onPostadoNoFeed();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    }
  }

  Future<void> _apagarTreino(int treinoId) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Apagar Treino'),
        content: const Text('Apagar este treino permanentemente do seu histórico?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apagar', style: TextStyle(color: Color(0xFFFF4B4B))),
          ),
        ],
      ),
    );

    if (confirmar == true) {
      await DatabaseHelper.instance.apagarTreino(treinoId);
      await _carregarTudo();
    }
  }

  String _formatarTempo(int segundos) {
    final min = (segundos ~/ 60).toString().padLeft(2, '0');
    final seg = (segundos % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  @override
  Widget build(BuildContext context) {
    if (_carregando) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFFFF4B4B)));
    }

    const dias = ['Dom', 'Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        Column(
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: const Color(0xFFFF4B4B),
              child: ClipOval(
                child: Image.network(
                  widget.usuario.fotoUrl,
                  width: 82,
                  height: 82,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                  const Icon(Icons.person, color: Colors.white, size: 42),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.usuario.nome,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            Text(
              widget.usuario.email,
              style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
            ),
            TextButton(
              onPressed: _abrirEdicaoPerfil,
              child: const Text(
                'Editar Perfil',
                style: TextStyle(
                  color: Color(0xFFFF4B4B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _cardStat(
                Icons.calendar_today_outlined,
                'Nesta Semana',
                '${_semanalKm.toStringAsFixed(1)} km',
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _cardStat(
                Icons.trending_up,
                'Total Acumulado',
                '${_totalKm.toStringAsFixed(1)} km',
              ),
            ),
          ],
        ),
        const SizedBox(height: 26),
        const Text(
          'Desempenho por Dia',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Container(
          height: 200,
          padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: BarChart(
            BarChartData(
              borderData: FlBorderData(show: false),
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, _) {
                      final idx = value.toInt();
                      if (idx < 0 || idx > 6) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(dias[idx], style: const TextStyle(fontSize: 11)),
                      );
                    },
                  ),
                ),
              ),
              barGroups: List.generate(7, (i) {
                return BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: _dadosGrafico[i],
                      color: const Color(0xFFFF4B4B),
                      width: 16,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
        const SizedBox(height: 26),
        const Text(
          'Histórico',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        if (_treinos.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Center(
              child: Text(
                'Você ainda não registrou nenhuma atividade.',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            ),
          )
        else
          ..._treinos.map((t) => _buildCardHistorico(t)),
      ],
    );
  }

  Widget _cardStat(IconData icone, String label, String valor) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: const Color(0xFFFF4B4B), size: 24),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).hintColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            valor,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _buildCardHistorico(Treino treino) {
    final jaPostado = treino.postagemId != null;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color.fromRGBO(255, 75, 75, 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  treino.tipoAtividade.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFFF4B4B),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _apagarTreino(treino.id),
                icon: const Icon(Icons.delete_outline, color: Color(0xFFFF4B4B)),
                tooltip: 'Apagar treino',
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (treino.rota.isNotEmpty) MiniMapaCard(rota: treino.rota),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _miniStat('Distância', '${treino.distanciaTotalKm.toStringAsFixed(2)} km'),
                    _miniStat('Tempo', _formatarTempo(treino.tempoPercorridoSegundos)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _miniStat('Ritmo', '${treino.velocidadeMedia.toStringAsFixed(1)} km/h'),
                    _miniStat('Calorias', '${treino.calorias.round()} kcal'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (jaPostado)
            const Row(
              children: [
                Icon(Icons.check_circle, color: Color(0xFF2ECC71), size: 18),
                SizedBox(width: 6),
                Text(
                  'Publicado no Feed',
                  style: TextStyle(
                    color: Color(0xFF2ECC71),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            )
          else
            ElevatedButton.icon(
              onPressed: () => _postarNoFeed(treino.id),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4B4B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.share, size: 16),
              label: const Text('Postar no Feed', style: TextStyle(fontSize: 13)),
            ),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String valor) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor),
        ),
        Text(
          valor,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: Color(0xFFFF4B4B),
          ),
        ),
      ],
    );
  }
}