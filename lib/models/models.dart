import 'package:latlong2/latlong.dart';

class Usuario {
  final int id;
  final String nome;
  final String email;
  final String fotoUrl;

  Usuario({
    required this.id,
    required this.nome,
    required this.email,
    required this.fotoUrl,
  });

  factory Usuario.fromMap(Map<String, dynamic> map) {
    return Usuario(
      id: map['id'] as int,
      nome: map['nome'] as String,
      email: (map['email'] ?? '') as String,
      fotoUrl: (map['foto_url'] != null && (map['foto_url'] as String).isNotEmpty)
          ? map['foto_url'] as String
          : 'https://cdn-icons-png.flaticon.com/512/149/149071.png',
    );
  }
}

class Treino {
  final int id;
  final int usuarioId;
  final String tipoAtividade;
  final double distanciaTotalKm;
  final int tempoPercorridoSegundos;
  final double velocidadeMedia;
  final double calorias;
  final String dataTreino;
  final int? postagemId;
  final List<LatLng> rota;

  Treino({
    required this.id,
    required this.usuarioId,
    required this.tipoAtividade,
    required this.distanciaTotalKm,
    required this.tempoPercorridoSegundos,
    required this.velocidadeMedia,
    required this.calorias,
    required this.dataTreino,
    this.postagemId,
    required this.rota,
  });
}

class PostagemFeed {
  final int postagemId;
  final int usuarioId;
  final String nomeUsuario;
  final String fotoUsuario;
  final int treinoId;
  final String tipoAtividade;
  final double distanciaTotalKm;
  final int tempoPercorridoSegundos;
  final double velocidadeMedia;
  final double calorias;
  final String dataPostagem;
  final int totalCurtidas;
  final bool curtiu;
  final List<LatLng> rota;

  PostagemFeed({
    required this.postagemId,
    required this.usuarioId,
    required this.nomeUsuario,
    required this.fotoUsuario,
    required this.treinoId,
    required this.tipoAtividade,
    required this.distanciaTotalKm,
    required this.tempoPercorridoSegundos,
    required this.velocidadeMedia,
    required this.calorias,
    required this.dataPostagem,
    required this.totalCurtidas,
    required this.curtiu,
    required this.rota,
  });
}