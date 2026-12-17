import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'feed_tela.dart' show postRepo;
import 'imagem_util.dart';

class PublicacoesLojistaTela extends StatelessWidget {
  const PublicacoesLojistaTela({super.key, required this.uid});
  final String uid;

  Future<void> _nova(BuildContext context) async {
    final texto = TextEditingController();
    FotoEscolhida? foto;
    String erro = '';
    bool enviando = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> escolher(ImageSource origem) async {
            try {
              final f = await escolherFoto(origem);
              if (f != null) {
                setState(() {
                  foto = f;
                  erro = '';
                });
              }
            } catch (e) {
              setState(
                () => erro = e.toString().replaceFirst('Exception: ', ''),
              );
            }
          }

          return AlertDialog(
            title: const Text('Nova publicação'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: texto,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Fale sobre suas mercadorias',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (foto != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        foto!.bytes,
                        height: 150,
                        fit: BoxFit.cover,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => foto = null),
                      child: const Text('Remover foto'),
                    ),
                  ],
                  Wrap(
                    spacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: enviando
                            ? null
                            : () => escolher(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Galeria'),
                      ),
                      OutlinedButton.icon(
                        onPressed: enviando
                            ? null
                            : () => escolher(ImageSource.camera),
                        icon: const Icon(Icons.photo_camera),
                        label: const Text('Câmera'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(erro, style: const TextStyle(color: Colors.red)),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: enviando ? null : () => Navigator.pop(ctx),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                onPressed: enviando
                    ? null
                    : () async {
                        if (texto.text.trim().isEmpty && foto == null) {
                          setState(
                            () => erro = 'Escreva algo ou escolha uma foto',
                          );
                          return;
                        }
                        setState(() {
                          enviando = true;
                          erro = '';
                        });
                        try {
                          await postRepo.criarComFoto(
                            uid: uid,
                            texto: texto.text,
                            imagemBase64: foto?.dadosBase64,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                        } on FirebaseException catch (e) {
                          setState(() {
                            enviando = false;
                            erro = 'Erro: ${e.code}';
                          });
                        }
                      },
                child: Text(enviando ? 'Publicando...' : 'Publicar'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Minhas publicações')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _nova(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: postRepo.minhasPublicacoes(uid),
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
            return const Center(child: Text('Nenhuma publicação. Toque em +'));
          }
          return ListView.builder(
            itemCount: lista.length,
            itemBuilder: (context, i) {
              final p = lista[i];
              return Card(
                margin:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      child: ImagemDoItem(item: p, altura: 160),
                    ),
                    ListTile(
                      title: Text(p['texto'] ?? ''),
                      subtitle: Text(
                        'Curtidas: ${p['curtidas'] ?? 0}  •  '
                        'Compartilhamentos: ${p['compartilhamentos'] ?? 0}  •  '
                        'Salvos: ${p['salvos'] ?? 0}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => postRepo.remover(p['id']),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}