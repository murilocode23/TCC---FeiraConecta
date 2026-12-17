import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'imagem_util.dart';
import 'repositories/post_repository.dart';

final postRepo = PostRepository();

class FeedTela extends StatelessWidget {
  const FeedTela({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Feed')),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: postRepo.feed(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: SelectableText('Erro: ${snap.error}'),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final lista = snap.data!;
          if (lista.isEmpty) {
            return const Center(child: Text('Nenhuma publicação ainda'));
          }
          return ListView.builder(
            itemCount: lista.length,
            itemBuilder: (context, i) => _PostCard(post: lista[i]),
          );
        },
      ),
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});
  final Map<String, dynamic> post;

  void _aviso(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _agir(
    BuildContext context,
    Future<void> Function(String uid) acao,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _aviso(context, 'Entre na sua conta para interagir com as publicações.');
      return;
    }
    try {
      await acao(uid);
    } on FirebaseException catch (e) {
      if (context.mounted) _aviso(context, 'Erro: ${e.code}');
    }
  }

  Future<void> _compartilhar(BuildContext context) async {
    if (FirebaseAuth.instance.currentUser == null) {
      _aviso(context, 'Entre na sua conta para interagir com as publicações.');
      return;
    }
    final texto = '${post['lojaNome']} no FeiraConecta: ${post['texto']}';
    final resultado =
        await SharePlus.instance.share(ShareParams(text: texto));
    if (resultado.status == ShareResultStatus.dismissed) return;
    try {
      await postRepo.registrarCompartilhamento(post['id']);
    } on FirebaseException catch (e) {
      if (context.mounted) _aviso(context, 'Erro: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final id = post['id'] as String;
    final texto = (post['texto'] ?? '') as String;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              post['lojaNome'] ?? '',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ImagemDoItem(item: post),
            ),
            if (texto.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(texto),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                StreamBuilder<bool>(
                  stream:
                      uid == null ? Stream.value(false) : postRepo.curtiu(id, uid),
                  builder: (context, s) => TextButton.icon(
                    onPressed: () => _agir(
                      context,
                      (u) => postRepo.alternarCurtida(id, u),
                    ),
                    icon: Icon(
                      s.data == true ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: Text('${post['curtidas'] ?? 0}'),
                  ),
                ),
                StreamBuilder<bool>(
                  stream:
                      uid == null ? Stream.value(false) : postRepo.salvou(id, uid),
                  builder: (context, s) => TextButton.icon(
                    onPressed: () => _agir(
                      context,
                      (u) => postRepo.alternarSalvo(id, u),
                    ),
                    icon: Icon(
                      s.data == true ? Icons.bookmark : Icons.bookmark_border,
                    ),
                    label: Text('${post['salvos'] ?? 0}'),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _compartilhar(context),
                  icon: const Icon(Icons.share),
                  label: Text('${post['compartilhamentos'] ?? 0}'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}