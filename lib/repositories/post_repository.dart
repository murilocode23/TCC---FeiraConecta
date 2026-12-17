import 'package:cloud_firestore/cloud_firestore.dart';

class PostRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  List<Map<String, dynamic>> _docs(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map((d) => {...d.data(), 'id': d.id}).toList();

  /// Publicação do lojista (RF11). Copia o status da loja, como nos produtos.
  Future<void> criar({required String uid, required String texto}) async {
    final loja = await _db.collection('stores').doc(uid).get();
    final dados = loja.data();
    await _db.collection('posts').add({
      'storeId': uid,
      'lojaNome': dados?['nome'] ?? '',
      'lojaAprovada': dados?['status'] == 'aprovado',
      'texto': texto.trim(),
      'imagemUrl': null,
      'curtidas': 0,
      'compartilhamentos': 0,
      'salvos': 0,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> remover(String id) => _db.collection('posts').doc(id).delete();

  /// Feed: publicações de lojas aprovadas, das mais recentes para as mais antigas.
  Stream<List<Map<String, dynamic>>> feed() => _db
      .collection('posts')
      .where('lojaAprovada', isEqualTo: true)
      .orderBy('criadoEm', descending: true)
      .limit(30)
      .snapshots()
      .map(_docs);

  /// Publicações da loja em tempo real, com os contadores de interação (RF13).
  Stream<List<Map<String, dynamic>>> minhasPublicacoes(String uid) => _db
          .collection('posts')
          .where('storeId', isEqualTo: uid)
          .snapshots()
          .map((q) {
        final lista = _docs(q);
        lista.sort((a, b) {
          final ta = a['criadoEm'] as Timestamp?;
          final tb = b['criadoEm'] as Timestamp?;
          if (ta == null && tb == null) return 0;
          if (ta == null) return -1;
          if (tb == null) return 1;
          return tb.compareTo(ta);
        });
        return lista;
      });

  Stream<bool> curtiu(String postId, String uid) => _db
      .collection('posts')
      .doc(postId)
      .collection('curtidas')
      .doc(uid)
      .snapshots()
      .map((d) => d.exists);

  Stream<bool> salvou(String postId, String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('salvos')
      .doc(postId)
      .snapshots()
      .map((d) => d.exists);

  Future<void> alternarCurtida(String postId, String uid) async {
    final post = _db.collection('posts').doc(postId);
    final marca = post.collection('curtidas').doc(uid);
    await _db.runTransaction((t) async {
      final snap = await t.get(marca);
      if (snap.exists) {
        t.delete(marca);
        t.update(post, {'curtidas': FieldValue.increment(-1)});
      } else {
        t.set(marca, {'em': FieldValue.serverTimestamp()});
        t.update(post, {'curtidas': FieldValue.increment(1)});
      }
    });
  }

  Future<void> alternarSalvo(String postId, String uid) async {
    final post = _db.collection('posts').doc(postId);
    final marca =
        _db.collection('users').doc(uid).collection('salvos').doc(postId);
    await _db.runTransaction((t) async {
      final snap = await t.get(marca);
      if (snap.exists) {
        t.delete(marca);
        t.update(post, {'salvos': FieldValue.increment(-1)});
      } else {
        t.set(marca, {'salvoEm': FieldValue.serverTimestamp()});
        t.update(post, {'salvos': FieldValue.increment(1)});
      }
    });
  }

  Future<void> registrarCompartilhamento(String postId) => _db
      .collection('posts')
      .doc(postId)
      .update({'compartilhamentos': FieldValue.increment(1)});

    /// Publicação com foto opcional. A foto vai como texto (base64) no próprio
  /// documento, o que dispensa o Firebase Storage nesta versão.
  Future<void> criarComFoto({
    required String uid,
    required String texto,
    String? imagemBase64,
  }) async {
    final loja = await _db.collection('stores').doc(uid).get();
    final dados = loja.data();
    await _db.collection('posts').add({
      'storeId': uid,
      'lojaNome': dados?['nome'] ?? '',
      'lojaAprovada': dados?['status'] == 'aprovado',
      'texto': texto.trim(),
      'imagemUrl': null,
      'imagemBase64': imagemBase64,
      'curtidas': 0,
      'compartilhamentos': 0,
      'salvos': 0,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }
}