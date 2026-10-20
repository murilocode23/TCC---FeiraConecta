import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'repositories/auth_repository.dart';
import 'package:google_sign_in/google_sign_in.dart';

final authRepo = AuthRepository();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const FeiraConectaApp());
}

class FeiraConectaApp extends StatelessWidget {
  const FeiraConectaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FeiraConecta',
      home: StreamBuilder<User?>(
        stream: authRepo.estadoDeSessao,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snap.data == null) return const TelaAcesso();
          return TelaLogado(usuario: snap.data!);
        },
      ),
    );
  }
}

class TelaAcesso extends StatefulWidget {
  const TelaAcesso({super.key});

  @override
  State<TelaAcesso> createState() => _TelaAcessoState();
}

class _TelaAcessoState extends State<TelaAcesso> {
  final _nome = TextEditingController();
  final _email = TextEditingController();
  final _senha = TextEditingController();
  String _mensagem = '';
  bool _carregando = false;

  Future<void> _executar(Future<void> Function() acao) async {
    setState(() {
      _carregando = true;
      _mensagem = '';
    });
    String erro = '';
  try {
      await acao();
    } on FirebaseAuthException catch (e) {
      erro = 'Erro: ${e.code}';
    } on GoogleSignInException catch (e) {
      erro = 'Google: ${e.code.name}';
    } on FirebaseException catch (e) {
      erro = 'Erro no Firestore: ${e.code}';
    }
    if (!mounted) return;
    setState(() {
      _carregando = false;
      _mensagem = erro;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Acesso')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _nome,
            decoration:
                const InputDecoration(labelText: 'Nome (só para cadastrar)'),
          ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'E-mail'),
          ),
          TextField(
            controller: _senha,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Senha'),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _carregando
                ? null
                : () => _executar(() => authRepo.entrar(
                      email: _email.text,
                      senha: _senha.text,
                    )),
            child: const Text('Entrar'),
          ),
          OutlinedButton(
            onPressed: _carregando
                ? null
                : () => _executar(() => authRepo.cadastrar(
                      nome: _nome.text,
                      email: _email.text,
                      senha: _senha.text,
                    )),
            child: const Text('Cadastrar'),
          ), OutlinedButton(
            onPressed: _carregando
                ? null
                : () => _executar(() => authRepo.entrarComGoogle()),
            child: const Text('Entrar com Google'),
          ),
          const SizedBox(height: 24),
          Text(_mensagem, style: const TextStyle(color: Colors.red)),
        ],
      ),
    );
  }
}

class TelaLogado extends StatelessWidget {
  const TelaLogado({super.key, required this.usuario});
  final User usuario;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logado')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('E-mail: ${usuario.email}'),
            FutureBuilder<String?>(
              future: authRepo.tipoDoUsuario(),
              builder: (context, snap) =>
                  Text('Tipo: ${snap.data ?? '...'}'),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: authRepo.sair,
              child: const Text('Sair'),
            ),
          ],
        ),
      ),
    );
  }
}