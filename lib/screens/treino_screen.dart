import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../database/database_helper.dart';
import '../models/models.dart';

class TreinoScreen extends StatefulWidget {
  final Usuario usuario;
  final void Function(bool foiPostado) onTreinoSalvo;

  const TreinoScreen({
    super.key,
    required this.usuario,
    required this.onTreinoSalvo,
  });

  @override
  State<TreinoScreen> createState() => _TreinoScreenState();
}

class _TreinoScreenState extends State<TreinoScreen> {
  String _modalidade = 'corrida';
  bool _treinoAtivo = false;
  int _tempoSegundos = 0;
  double _distanciaKm = 0.0;
  List<LatLng> _coordenadas = [];

  Timer? _cronometro;
  StreamSubscription<Position>? _gpsSubscription;
  final MapController _mapController = MapController();

  @override
  void dispose() {
    _cronometro?.cancel();
    _gpsSubscription?.cancel();
    super.dispose();
  }

  String _formatarTempo(int segundos) {
    final min = (segundos ~/ 60).toString().padLeft(2, '0');
    final seg = (segundos % 60).toString().padLeft(2, '0');
    return '$min:$seg';
  }

  void _adicionarPonto(LatLng novoPonto) {
    if (_coordenadas.isNotEmpty) {
      final ultimo = _coordenadas.last;
      final metros = Geolocator.distanceBetween(
        ultimo.latitude,
        ultimo.longitude,
        novoPonto.latitude,
        novoPonto.longitude,
      );
      _distanciaKm += metros / 1000.0;
    }
    setState(() {
      _coordenadas.add(novoPonto);
    });
    _mapController.move(novoPonto, 16);
  }

  Future<void> _iniciarTreino() async {
    setState(() {
      _treinoAtivo = true;
      _tempoSegundos = 0;
      _distanciaKm = 0.0;
      _coordenadas = [const LatLng(-7.2195, -39.8821)];
    });

    _cronometro = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _tempoSegundos++);
    });

    LocationPermission permissao = await Geolocator.checkPermission();
    if (permissao == LocationPermission.denied) {
      permissao = await Geolocator.requestPermission();
    }

    if (permissao == LocationPermission.whileInUse ||
        permissao == LocationPermission.always) {
      _gpsSubscription = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 5,
        ),
      ).listen((Position pos) {
        if (_treinoAtivo) {
          _adicionarPonto(LatLng(pos.latitude, pos.longitude));
        }
      });
    }
  }

  void _simularPassoEmulador() {
    if (!_treinoAtivo || _coordenadas.isEmpty) return;
    final atual = _coordenadas.last;
    final rand = Random();
    final deltaLat = (rand.nextDouble() * 0.0012) + 0.0004;
    final deltaLng = (rand.nextDouble() - 0.3) * 0.0012;
    _adicionarPonto(LatLng(atual.latitude + deltaLat, atual.longitude + deltaLng));
  }

  Future<void> _encerrarTreino() async {
    _cronometro?.cancel();
    await _gpsSubscription?.cancel();

    final tempoHoras = _tempoSegundos / 3600.0;
    final velocidadeMedia = tempoHoras > 0 ? (_distanciaKm / tempoHoras) : 0.0;
    final fatorCaloria = _modalidade == 'ciclismo'
        ? 30
        : (_modalidade == 'caminhada' ? 50 : 65);
    final caloriasEstimadas = (_distanciaKm * fatorCaloria).round();

    setState(() => _treinoAtivo = false);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Treino Concluído!',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Escolha o que deseja fazer com esta atividade:',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Theme.of(context).hintColor),
            ),
            const SizedBox(height: 16),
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
                      _resumoItem('Distância', '${_distanciaKm.toStringAsFixed(2)} km'),
                      _resumoItem('Tempo', _formatarTempo(_tempoSegundos)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _resumoItem('Ritmo', '${velocidadeMedia.toStringAsFixed(1)} km/h'),
                      _resumoItem('Calorias', '$caloriasEstimadas kcal'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await DatabaseHelper.instance.salvarTreino(
                    usuarioId: widget.usuario.id,
                    tipoAtividade: _modalidade,
                    distanciaKm: _distanciaKm,
                    tempoSegundos: _tempoSegundos,
                    velocidadeMedia: velocidadeMedia,
                    coordenadas: _coordenadas,
                    postarFeed: true,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  widget.onTreinoSalvo(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4B4B),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                icon: const Icon(Icons.share),
                label: const Text('Salvar e Postar no Feed'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () async {
                  await DatabaseHelper.instance.salvarTreino(
                    usuarioId: widget.usuario.id,
                    tipoAtividade: _modalidade,
                    distanciaKm: _distanciaKm,
                    tempoSegundos: _tempoSegundos,
                    velocidadeMedia: velocidadeMedia,
                    coordenadas: _coordenadas,
                    postarFeed: false,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  widget.onTreinoSalvo(false);
                },
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                icon: const Icon(Icons.bookmark_border),
                label: const Text('Salvar só no Histórico'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Descartar treino',
                style: TextStyle(color: Theme.of(context).hintColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resumoItem(String label, String valor) {
    return Column(
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).hintColor)),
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

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        children: [
          Row(
            children: [
              _botaoModalidade('corrida', 'Corrida', Icons.directions_run),
              const SizedBox(width: 10),
              _botaoModalidade('ciclismo', 'Ciclismo', Icons.directions_bike),
              const SizedBox(width: 10),
              _botaoModalidade('caminhada', 'Caminhada', Icons.directions_walk),
            ],
          ),
          const SizedBox(height: 28),
          Container(
            width: 230,
            height: 230,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFFF4B4B), width: 8),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _distanciaKm.toStringAsFixed(2),
                      style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'km',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.timer_outlined, size: 18, color: Theme.of(context).hintColor),
                    const SizedBox(width: 6),
                    Text(
                      _formatarTempo(_tempoSegundos),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _treinoAtivo ? _encerrarTreino : _iniciarTreino,
              style: ElevatedButton.styleFrom(
                backgroundColor:
                _treinoAtivo ? const Color(0xFFD9534F) : const Color(0xFFFF4B4B),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
              ),
              icon: Icon(_treinoAtivo ? Icons.stop_circle : Icons.play_circle_fill),
              label: Text(
                _treinoAtivo ? 'Encerrar e Salvar' : 'Iniciar Treino',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          if (_treinoAtivo) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _simularPassoEmulador,
              icon: const Icon(Icons.add_location_alt, size: 18),
              label: const Text('Simular deslocamento GPS (Emulador)'),
            ),
            const SizedBox(height: 12),
            Container(
              height: 230,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
              ),
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _coordenadas.last,
                  initialZoom: 16,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.ifpb.runapp_mobile',
                  ),
                  if (_coordenadas.length > 1)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _coordenadas,
                          color: const Color(0xFFFF4B4B),
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _botaoModalidade(String valor, String label, IconData icone) {
    final ativa = _modalidade == valor;

    return Expanded(
      child: GestureDetector(
        onTap: _treinoAtivo ? null : () => setState(() => _modalidade = valor),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: ativa ? const Color(0xFFFF4B4B) : Colors.transparent,
              width: 2,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icone,
                color: ativa ? const Color(0xFFFF4B4B) : Theme.of(context).hintColor,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: ativa ? const Color(0xFFFF4B4B) : Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}