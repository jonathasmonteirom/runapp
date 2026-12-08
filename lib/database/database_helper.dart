import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_common_ffi.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:core';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('runapp_mobile.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE Usuarios (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nome TEXT NOT NULL,
        email TEXT NOT NULL,
        senha TEXT NOT NULL,
        foto_url TEXT
      )
    ''');

    await db.execute('CREATE UNIQUE INDEX idx_usuarios_email ON Usuarios(email)');

    await db.execute('''
      CREATE TABLE Treinos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        usuario_id INTEGER NOT NULL,
        tipo_atividade TEXT NOT NULL DEFAULT 'corrida',
        distancia_total_km REAL NOT NULL DEFAULT 0,
        tempo_percorrido_segundos INTEGER NOT NULL DEFAULT 0,
        velocidade_media REAL NOT NULL DEFAULT 0,
        calorias REAL DEFAULT 0,
        data_treino DATETIME DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (usuario_id) REFERENCES Usuarios(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE Rotas_GPS (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        treino_id INTEGER NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        ordem_ponto INTEGER NOT NULL,
        FOREIGN KEY (treino_id) REFERENCES Treinos(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE Postagens_Feed (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        treino_id INTEGER NOT NULL UNIQUE,
        usuario_id INTEGER NOT NULL,
        data_postagem DATETIME DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (treino_id) REFERENCES Treinos(id) ON DELETE CASCADE,
        FOREIGN KEY (usuario_id) REFERENCES Usuarios(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE Curtidas (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        postagem_id INTEGER NOT NULL,
        usuario_id INTEGER NOT NULL,
        data_curtida DATETIME DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (postagem_id) REFERENCES Postagens_Feed(id) ON DELETE CASCADE,
        FOREIGN KEY (usuario_id) REFERENCES Usuarios(id) ON DELETE CASCADE,
        UNIQUE (postagem_id, usuario_id)
      )
    ''');

    await db.execute('''
      CREATE VIEW vw_estatisticas_perfil AS
      SELECT 
        u.id AS usuario_id,
        COALESCE(SUM(t.distancia_total_km), 0) AS distancia_total_historica,
        COALESCE(SUM(CASE WHEN t.data_treino >= datetime('now', '-7 days') THEN t.distancia_total_km ELSE 0 END), 0) AS distancia_semanal_km
      FROM Usuarios u
      LEFT JOIN Treinos t ON u.id = t.usuario_id
      GROUP BY u.id
    ''');

    await db.execute('''
      CREATE TRIGGER trg_calcular_calorias
      AFTER INSERT ON Treinos
      FOR EACH ROW
      BEGIN
        UPDATE Treinos
        SET calorias = ROUND(
          NEW.distancia_total_km * CASE LOWER(NEW.tipo_atividade)
            WHEN 'corrida' THEN 65
            WHEN 'ciclismo' THEN 30
            WHEN 'caminhada' THEN 50
            ELSE 60
          END, 1
        )
        WHERE id = NEW.id;
      END
    ''');
  }

  // --- CRIPTOGRAFIA DE SENHA (SALT + SHA-256) ---
  String _gerarHashSenha(String senha) {
    final random = Random.secure();
    final saltBytes = List<int>.generate(16, (_) => random.nextInt(256));
    final salt = base64Url.encode(saltBytes);
    final hash = sha256.convert(utf8.encode('$salt:$senha')).toString();
    return '$salt:$hash';
  }

  bool _verificarSenha(String senhaDigitada, String senhaSalva) {
    if (!senhaSalva.contains(':')) return false;
    final partes = senhaSalva.split(':');
    final salt = partes[0];
    final hashOriginal = partes[1];
    final hashTentativa = sha256.convert(utf8.encode('$salt:$senhaDigitada')).toString();
    return hashOriginal == hashTentativa;
  }

  // --- AUTENTICAÇÃO ---
  Future<Usuario> registrarUsuario({
    required String nome,
    required String email,
    required String senha,
    String? fotoUrl,
  }) async {
    final db = await database;
    final emailFormatado = email.trim().toLowerCase();
    final senhaHash = _gerarHashSenha(senha);
    final fotoFinal = (fotoUrl != null && fotoUrl.trim().isNotEmpty)
        ? fotoUrl.trim()
        : 'https://cdn-icons-png.flaticon.com/512/149/149071.png';

    try {
      final id = await db.insert('Usuarios', {
        'nome': nome.trim(),
        'email': emailFormatado,
        'senha': senhaHash,
        'foto_url': fotoFinal,
      });

      return Usuario(
        id: id,
        nome: nome.trim(),
        email: emailFormatado,
        fotoUrl: fotoFinal,
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw Exception('Este e-mail já está cadastrado.');
      }
      throw Exception('Erro ao cadastrar usuário.');
    }
  }

  Future<Usuario> loginUsuario({
    required String email,
    required String senha,
  }) async {
    final db = await database;
    final emailFormatado = email.trim().toLowerCase();

    final res = await db.query(
      'Usuarios',
      where: 'email = ?',
      whereArgs: [emailFormatado],
    );

    if (res.isEmpty) {
      throw Exception('E-mail ou senha incorretos.');
    }

    final row = res.first;
    final senhaSalva = row['senha'] as String? ?? '';
    if (!_verificarSenha(senha, senhaSalva)) {
      throw Exception('E-mail ou senha incorretos.');
    }

    return Usuario.fromMap(row);
  }

  Future<Usuario?> buscarUsuarioPorId(int id) async {
    final db = await database;
    final res = await db.query('Usuarios', where: 'id = ?', whereArgs: [id]);
    if (res.isEmpty) return null;
    return Usuario.fromMap(res.first);
  }

  Future<void> atualizarPerfil({
    required int usuarioId,
    required String nome,
    required String fotoUrl,
  }) async {
    final db = await database;
    await db.update(
      'Usuarios',
      {
        'nome': nome.trim(),
        'foto_url': fotoUrl.trim().isNotEmpty
            ? fotoUrl.trim()
            : 'https://cdn-icons-png.flaticon.com/512/149/149071.png',
      },
      where: 'id = ?',
      whereArgs: [usuarioId],
    );
  }

  // --- SALVAR TREINO COM TRANSAÇÃO ATÔMICA ---
  Future<int> salvarTreino({
    required int usuarioId,
    required String tipoAtividade,
    required double distanciaKm,
    required int tempoSegundos,
    required double velocidadeMedia,
    required List<LatLng> coordenadas,
    required bool postarFeed,
  }) async {
    final db = await database;

    return await db.transaction<int>((txn) async {
      final treinoId = await txn.insert('Treinos', {
        'usuario_id': usuarioId,
        'tipo_atividade': tipoAtividade,
        'distancia_total_km': distanciaKm,
        'tempo_percorrido_segundos': tempoSegundos,
        'velocidade_media': velocidadeMedia,
      });

      for (int i = 0; i < coordenadas.length; i++) {
        await txn.insert('Rotas_GPS', {
          'treino_id': treinoId,
          'latitude': coordenadas[i].latitude,
          'longitude': coordenadas[i].longitude,
          'ordem_ponto': i + 1,
        });
      }

      if (postarFeed) {
        await txn.insert('Postagens_Feed', {
          'treino_id': treinoId,
          'usuario_id': usuarioId,
        });
      }

      return treinoId;
    });
  }

  // --- BUSCAR ROTA GPS DE UM TREINO ---
  Future<List<LatLng>> _buscarRotaTreino(Database db, int treinoId) async {
    final pontos = await db.query(
      'Rotas_GPS',
      columns: ['latitude', 'longitude'],
      where: 'treino_id = ?',
      whereArgs: [treinoId],
      orderBy: 'ordem_ponto ASC',
    );

    return pontos
        .map((p) => LatLng(
      (p['latitude'] as num).toDouble(),
      (p['longitude'] as num).toDouble(),
    ))
        .toList();
  }

  // --- LISTAR HISTÓRICO PRIVADO DO USUÁRIO ---
  Future<List<Treino>> listarTreinosUsuario(int usuarioId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT 
        t.id AS treino_id,
        t.usuario_id,
        t.tipo_atividade,
        t.calorias,
        t.distancia_total_km,
        t.tempo_percorrido_segundos,
        t.velocidade_media,
        t.data_treino,
        p.id AS postagem_id
      FROM Treinos t
      LEFT JOIN Postagens_Feed p ON p.treino_id = t.id
      WHERE t.usuario_id = ?
      ORDER BY t.id DESC
    ''', [usuarioId]);

    final List<Treino> lista = [];
    for (final row in rows) {
      final treinoId = row['treino_id'] as int;
      final rota = await _buscarRotaTreino(db, treinoId);

      lista.add(Treino(
        id: treinoId,
        usuarioId: row['usuario_id'] as int,
        tipoAtividade: row['tipo_atividade'] as String,
        distanciaTotalKm: (row['distancia_total_km'] as num).toDouble(),
        tempoPercorridoSegundos: row['tempo_percorrido_segundos'] as int,
        velocidadeMedia: (row['velocidade_media'] as num).toDouble(),
        calorias: (row['calorias'] as num?)?.toDouble() ?? 0.0,
        dataTreino: (row['data_treino'] ?? '') as String,
        postagemId: row['postagem_id'] as int?,
        rota: rota,
      ));
    }
    return lista;
  }

  // --- PUBLICAR TREINO EXISTENTE NO FEED ---
  Future<void> postarTreinoNoFeed(int treinoId, int usuarioId) async {
    final db = await database;
    final existe = await db.query(
      'Postagens_Feed',
      where: 'treino_id = ?',
      whereArgs: [treinoId],
    );
    if (existe.isNotEmpty) {
      throw Exception('Este treino já está publicado no feed.');
    }
    await db.insert('Postagens_Feed', {
      'treino_id': treinoId,
      'usuario_id': usuarioId,
    });
  }

  // --- LISTAR FEED SOCIAL ---
  Future<List<PostagemFeed>> listarFeed(int usuarioLogadoId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT 
        p.id AS postagem_id,
        p.usuario_id,
        u.nome,
        u.foto_url,
        t.id AS treino_id,
        t.tipo_atividade,
        t.calorias,
        t.distancia_total_km,
        t.tempo_percorrido_segundos,
        t.velocidade_media,
        p.data_postagem,
        (SELECT COUNT(*) FROM Curtidas WHERE postagem_id = p.id) AS total_curtidas,
        (SELECT COUNT(*) FROM Curtidas WHERE postagem_id = p.id AND usuario_id = ?) AS curtiu
      FROM Postagens_Feed p
      JOIN Treinos t ON p.treino_id = t.id
      JOIN Usuarios u ON p.usuario_id = u.id
      ORDER BY p.id DESC
    ''', [usuarioLogadoId]);

    final List<PostagemFeed> feed = [];
    for (final row in rows) {
      final treinoId = row['treino_id'] as int;
      final rota = await _buscarRotaTreino(db, treinoId);

      feed.add(PostagemFeed(
        postagemId: row['postagem_id'] as int,
        usuarioId: row['usuario_id'] as int,
        nomeUsuario: row['nome'] as String,
        fotoUsuario: (row['foto_url'] != null && (row['foto_url'] as String).isNotEmpty)
            ? row['foto_url'] as String
            : 'https://cdn-icons-png.flaticon.com/512/149/149071.png',
        treinoId: treinoId,
        tipoAtividade: row['tipo_atividade'] as String,
        distanciaTotalKm: (row['distancia_total_km'] as num).toDouble(),
        tempoPercorridoSegundos: row['tempo_percorrido_segundos'] as int,
        velocidadeMedia: (row['velocidade_media'] as num).toDouble(),
        calorias: (row['calorias'] as num?)?.toDouble() ?? 0.0,
        dataPostagem: (row['data_postagem'] ?? '') as String,
        totalCurtidas: (row['total_curtidas'] as num).toInt(),
        curtiu: ((row['curtiu'] as num).toInt()) > 0,
        rota: rota,
      ));
    }
    return feed;
  }

  // --- CURTIR / DESCURTIR ---
  Future<void> alternarCurtida(int postagemId, int usuarioId) async {
    final db = await database;
    final existente = await db.query(
      'Curtidas',
      where: 'postagem_id = ? AND usuario_id = ?',
      whereArgs: [postagemId, usuarioId],
    );

    if (existente.isNotEmpty) {
      await db.delete(
        'Curtidas',
        where: 'id = ?',
        whereArgs: [existente.first['id']],
      );
    } else {
      await db.insert('Curtidas', {
        'postagem_id': postagemId,
        'usuario_id': usuarioId,
      });
    }
  }

  // --- REMOVER DO FEED OU APAGAR TREINO ---
  Future<void> removerPostagemFeed(int postagemId) async {
    final db = await database;
    await db.delete('Postagens_Feed', where: 'id = ?', whereArgs: [postagemId]);
  }

  Future<void> apagarTreino(int treinoId) async {
    final db = await database;
    await db.delete('Treinos', where: 'id = ?', whereArgs: [treinoId]);
  }

  // --- CONSULTAR VIEW DE ESTATÍSTICAS E GRÁFICO ---
  Future obterEstatisticasPerfil(int usuarioId) async {
    final db = await database;
    final res = await db.query(
      'vw_estatisticas_perfil',
      where: 'usuario_id = ?',
      whereArgs: [usuarioId],
    );

    if (res.isEmpty) {
      return {'semanal': 0.0, 'total': 0.0};
    }

    return {
      'semanal': (res.first['distancia_semanal_km'] as num?)?.toDouble() ?? 0.0,
      'total': (res.first['distancia_total_historica'] as num?)?.toDouble() ?? 0.0,
    };
  }

  Future<List<double>> obterGraficoSemanal(int usuarioId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT 
        strftime('%w', data_treino) AS dia_semana,
        SUM(distancia_total_km) AS total_km
      FROM Treinos
      WHERE usuario_id = ?
      GROUP BY dia_semana
    ''', [usuarioId]);

    final valores = List<double>.filled(7, 0.0);
    for (final row in rows) {
      if (row['dia_semana'] != null) {
        final dia = int.tryParse(row['dia_semana'].toString());
        if (dia != null && dia >= 0 && dia <= 6) {
          valores[dia] = (row['total_km'] as num?)?.toDouble() ?? 0.0;
        }
      }
    }
    return valores;
  }
}