import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class MiniMapaCard extends StatelessWidget {
  final List<LatLng> rota;

  const MiniMapaCard({super.key, required this.rota});

  @override
  Widget build(BuildContext context) {
    if (rota.isEmpty) return const SizedBox.shrink();

    final isEscuro = Theme.of(context).brightness == Brightness.dark;
    final bounds = LatLngBounds.fromPoints(rota);
    final pontoUnico = rota.length == 1 ||
        (bounds.north == bounds.south && bounds.east == bounds.west);

    Widget mapa = FlutterMap(
      options: MapOptions(
        initialCenter: rota.first,
        initialZoom: 16,
        initialCameraFit: pontoUnico
            ? null
            : CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(24),
        ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.none,
        ),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.ifpb.runapp_mobile',
        ),
        if (rota.length > 1)
          PolylineLayer(
            polylines: [
              Polyline(
                points: rota,
                color: const Color(0xFFFF4B4B),
                strokeWidth: 4.0,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            Marker(
              point: rota.first,
              width: 14,
              height: 14,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF2ECC71),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            if (rota.length > 1)
              Marker(
                point: rota.last,
                width: 14,
                height: 14,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFFFF4B4B),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ],
    );

    if (isEscuro) {
      mapa = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -1, 0, 0, 0, 255,
          0, -1, 0, 0, 255,
          0, 0, -1, 0, 255,
          0, 0, 0, 1, 0,
        ]),
        child: mapa,
      );
    }

    return Container(
      height: 160,
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
      ),
      child: mapa,
    );
  }
}