import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'feed_tela.dart';
import 'firebase_options.dart';
import 'home_consumidor_tela.dart';
import 'produtos_lojista_tela.dart';
import 'publicacoes_lojista_tela.dart';
import 'repositories/auth_repository.dart';
import 'repositories/location_service.dart';
import 'repositories/store_repository.dart';

final authRepo = AuthRepository();
final storeRepo = StoreRepository();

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
  final _lojaNome = TextEditingController();
  final _endereco = TextEditingController();
  final _horario = TextEditingController();
  final _contato = TextEditingController();
  bool _lojista = false;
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
          SwitchListTile(
            title: const Text('Sou lojista'),
            value: _lojista,
            onChanged: (v) => setState(() => _lojista = v),
          ),
          if (_lojista) ...[
            TextField(
              controller: _lojaNome,
              decoration: const InputDecoration(labelText: 'Nome da loja'),
            ),
            TextField(
              controller: _endereco,
              decoration: const InputDecoration(labelText: 'Endereço'),
            ),
            TextField(
              controller: _horario,
              decoration: const InputDecoration(labelText: 'Horário'),
            ),
            TextField(
              controller: _contato,
              decoration: const InputDecoration(labelText: 'Contato'),
            ),
          ],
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
                : () => _executar(() async {
                      await authRepo.cadastrar(
                        nome: _nome.text,
                        email: _email.text,
                        senha: _senha.text,
                        tipo: _lojista ? 'lojista' : 'consumidor',
                      );
                      if (_lojista) {
                        await storeRepo.criarLoja(
                          uid: FirebaseAuth.instance.currentUser!.uid,
                          nome: _lojaNome.text,
                          endereco: _endereco.text,
                          horario: _horario.text,
                          contato: _contato.text,
                        );
                      }
                    }),
            child: const Text('Cadastrar'),
          ),
          OutlinedButton(
            onPressed: _carregando
                ? null
                : () => _executar(() => authRepo.entrarComGoogle()),
            child: const Text('Entrar com Google'),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HomeConsumidor()),
            ),
            child: const Text('Continuar sem login'),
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

  Future<void> _definirLocalizacaoDaLoja(BuildContext context) async {
    final pos = await LocationService().posicaoAtual();
    String msg;
    if (pos == null) {
      msg = 'Não foi possível obter a localização. Verifique a permissão e o GPS.';
    } else {
      try {
        await storeRepo.salvarLocalizacao(
          usuario.uid,
          pos.latitude,
          pos.longitude,
        );
        msg = 'Localização da loja salva!';
      } on FirebaseException catch (e) {
        msg = 'Erro: ${e.code}';
      }
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Logado')),
      body: Center(
        child: StreamBuilder<Map<String, dynamic>?>(
          stream: authRepo.perfil(usuario.uid),
          builder: (context, snap) {
            final tipo = snap.data?['tipo'] as String?;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('E-mail: ${usuario.email}'),
                Text('Tipo: ${tipo ?? '...'}'),
                if (tipo == 'lojista')
                  StreamBuilder<Map<String, dynamic>?>(
                    stream: storeRepo.minhaLoja(usuario.uid),
                    builder: (context, s) => Text(
                      'Loja: ${s.data?['nome'] ?? '...'}\n'
                      'Status: ${s.data?['status'] ?? '...'}\n'
                      'Localização: ${s.data?['localizacao'] != null ? 'definida' : 'não definida'}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (tipo == 'lojista')
                  OutlinedButton(
                    onPressed: () => _definirLocalizacaoDaLoja(context),
                    child: const Text(
                        'Definir localização da loja (estou na loja)'),
                  ),
                if (tipo == 'lojista')
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TelaProdutosLojista(uid: usuario.uid),
                      ),
                    ),
                    child: const Text('Meus produtos'),
                  ),
                if (tipo == 'lojista')
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            PublicacoesLojistaTela(uid: usuario.uid),
                      ),
                    ),
                    child: const Text('Minhas publicações'),
                  ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HomeConsumidor()),
                  ),
                  child: const Text('Ver produtos'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FeedTela()),
                  ),
                  child: const Text('Feed'),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: authRepo.sair,
                  child: const Text('Sair'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}