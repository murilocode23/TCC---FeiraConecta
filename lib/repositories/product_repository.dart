import 'package:cloud_firestore/cloud_firestore.dart';

class ProductRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const categorias = ['Roupas', 'Eletrônicos', 'Alimentos', 'Beleza'];

  /// Minúsculo e sem acento, para a busca por nome (RF05).
  static String normalizar(String texto) {
    const com = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const sem = 'aaaaaeeeeiiiiooooouuuucn';
    var r = texto.toLowerCase().trim();
    for (var i = 0; i < com.length; i++) {
      r = r.replaceAll(com[i], sem[i]);
    }
    return r;
  }

  Future<void> criar({
    required String uid,
    required String nome,
    required String categoria,
    required double preco,
    required String descricao,
  }) async {
    final loja = await _db.collection('stores').doc(uid).get();
    final dados = loja.data();
    await _db.collection('products').add({
      'storeId': uid,
      'lojaNome': dados?['nome'] ?? '',
      'lojaAprovada': dados?['status'] == 'aprovado',
      'nome': nome.trim(),
      'nomeBusca': normalizar(nome),
      'categoria': categoria,
      'preco': preco,
      'descricao': descricao.trim(),
      'imagemUrl': null,
      'disponivel': true,
      'visualizacoes': 0,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> editar(
    String id, {
    required String nome,
    required String categoria,
    required double preco,
    required String descricao,
  }) {
    return _db.collection('products').doc(id).update({
      'nome': nome.trim(),
      'nomeBusca': normalizar(nome),
      'categoria': categoria,
      'preco': preco,
      'descricao': descricao.trim(),
    });
  }

  Future<void> definirDisponibilidade(String id, bool disponivel) =>
      _db.collection('products').doc(id).update({'disponivel': disponivel});

  Future<void> remover(String id) =>
      _db.collection('products').doc(id).delete();

  /// Produtos da loja, em tempo real, em ordem alfabética.
  Stream<List<Map<String, dynamic>>> meusProdutos(String uid) {
    return _db
        .collection('products')
        .where('storeId', isEqualTo: uid)
        .snapshots()
        .map((q) {
      final lista = q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      lista.sort((a, b) =>
          (a['nome'] as String? ?? '').compareTo(b['nome'] as String? ?? ''));
      return lista;
    });
  }
    Stream<List<Map<String, dynamic>>> _lista(Query<Map<String, dynamic>> q) =>
      q.snapshots().map(
            (s) => s.docs.map((d) => {...d.data(), 'id': d.id}).toList(),
          );

  /// Mais visualizados; em empate, os mais recentes (RF07).
  Stream<List<Map<String, dynamic>>> populares() => _lista(
        _db
            .collection('products')
            .where('lojaAprovada', isEqualTo: true)
            .orderBy('visualizacoes', descending: true)
            .orderBy('criadoEm', descending: true)
            .limit(10),
      );

  Stream<List<Map<String, dynamic>>> porCategoria(String categoria) => _lista(
        _db
            .collection('products')
            .where('lojaAprovada', isEqualTo: true)
            .where('categoria', isEqualTo: categoria),
      );

  /// Busca por prefixo do nome, sem diferenciar maiúsculas e acentos (RF05).
  Stream<List<Map<String, dynamic>>> buscar(String texto) {
    final t = normalizar(texto);
    return _lista(
      _db
          .collection('products')
          .where('lojaAprovada', isEqualTo: true)
          .where('nomeBusca', isGreaterThanOrEqualTo: t)
          .where('nomeBusca', isLessThan: '$t\uf8ff'),
    );
  }

  Future<void> registrarVisualizacao(String id) => _db
      .collection('products')
      .doc(id)
      .update({'visualizacoes': FieldValue.increment(1)});
}