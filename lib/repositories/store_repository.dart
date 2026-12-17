import 'package:cloud_firestore/cloud_firestore.dart';

class StoreRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// A loja usa o uid do lojista como ID: uma loja por lojista.
  Future<void> criarLoja({
    required String uid,
    required String nome,
    required String endereco,
    required String horario,
    required String contato,
  }) {
    return _db.collection('stores').doc(uid).set({
      'nome': nome.trim(),
      'endereco': endereco.trim(),
      'horario': horario.trim(),
      'contato': contato.trim(),
      'status': 'pendente',
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  /// Acompanha a loja em tempo real (muda na tela quando o status muda).
  Stream<Map<String, dynamic>?> minhaLoja(String uid) =>
      _db.collection('stores').doc(uid).snapshots().map((d) => d.data());

  Future<void> salvarLocalizacao(String uid, double lat, double lng) => _db
      .collection('stores')
      .doc(uid)
      .update({'localizacao': GeoPoint(lat, lng)});

  /// Lojas aprovadas por id (distância e dados de retirada).
  Future<Map<String, Map<String, dynamic>>> lojasAprovadas() async {
    final q = await _db
        .collection('stores')
        .where('status', isEqualTo: 'aprovado')
        .get();
    return {for (final d in q.docs) d.id: d.data()};
  }
}