import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

class AuthRepository {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  bool _googleIniciado = false;

  /// Emite um evento sempre que alguém entra ou sai.
  Stream<User?> get estadoDeSessao => _auth.authStateChanges();

    /// Acompanha o perfil do usuário em tempo real.
  Stream<Map<String, dynamic>?> perfil(String uid) =>
      _db.collection('users').doc(uid).snapshots().map((d) => d.data());

  Future<void> cadastrar({
    required String nome,
    required String email,
    required String senha,
    String tipo = 'consumidor',
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );
    await _db.collection('users').doc(cred.user!.uid).set({
      'nome': nome.trim(),
      'email': email.trim(),
      'tipo': tipo,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> entrar({required String email, required String senha}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );
  }

  Future<void> entrarComGoogle() async {
    if (!_googleIniciado) {
      await GoogleSignIn.instance.initialize(
        serverClientId: '72386178386-8cb52lk4f8ae9lprfhs1pd2buf2up443.apps.googleusercontent.com',
      );
      _googleIniciado = true;
    }
    final googleUser = await GoogleSignIn.instance.authenticate();
    final idToken = googleUser.authentication.idToken;
    final credential = GoogleAuthProvider.credential(idToken: idToken);
    final cred = await _auth.signInWithCredential(credential);

    // primeiro acesso: cria o perfil em users/{uid}
    final ref = _db.collection('users').doc(cred.user!.uid);
    final doc = await ref.get();
    if (!doc.exists) {
      await ref.set({
        'nome': cred.user!.displayName ?? '',
        'email': cred.user!.email ?? '',
        'tipo': 'consumidor',
        'criadoEm': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> sair() async {
    if (_googleIniciado) await GoogleSignIn.instance.signOut();
    await _auth.signOut();
  }

  Future<String?> tipoDoUsuario() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final doc = await _db.collection('users').doc(uid).get();
    return doc.data()?['tipo'] as String?;
  }
}