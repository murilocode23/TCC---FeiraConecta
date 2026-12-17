import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'repositories/product_repository.dart';

final productRepo = ProductRepository();

class TelaProdutosLojista extends StatelessWidget {
  const TelaProdutosLojista({super.key, required this.uid});
  final String uid;

  Future<void> _formulario(
    BuildContext context, {
    Map<String, dynamic>? produto,
  }) async {
    final nome = TextEditingController(text: produto?['nome'] ?? '');
    final preco = TextEditingController(
        text: produto == null ? '' : '${produto['preco']}');
    final descricao =
        TextEditingController(text: produto?['descricao'] ?? '');
    String categoria =
        produto?['categoria'] ?? ProductRepository.categorias.first;
    String erro = '';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(produto == null ? 'Novo produto' : 'Editar produto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nome,
                  decoration: const InputDecoration(labelText: 'Nome'),
                ),
                DropdownButtonFormField<String>(
                  initialValue: categoria,
                  items: ProductRepository.categorias
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => categoria = v!),
                  decoration: const InputDecoration(labelText: 'Categoria'),
                ),
                TextField(
                  controller: preco,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Preço (R\$)'),
                ),
                TextField(
                  controller: descricao,
                  decoration: const InputDecoration(labelText: 'Descrição'),
                ),
                const SizedBox(height: 12),
                Text(erro, style: const TextStyle(color: Colors.red)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () async {
                final valor = double.tryParse(preco.text.replaceAll(',', '.'));
                if (nome.text.trim().isEmpty || valor == null) {
                  setState(() => erro = 'Informe o nome e um preço válido');
                  return;
                }
                try {
                  if (produto == null) {
                    await productRepo.criar(
                      uid: uid,
                      nome: nome.text,
                      categoria: categoria,
                      preco: valor,
                      descricao: descricao.text,
                    );
                  } else {
                    await productRepo.editar(
                      produto['id'],
                      nome: nome.text,
                      categoria: categoria,
                      preco: valor,
                      descricao: descricao.text,
                    );
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                } on FirebaseException catch (e) {
                  setState(() => erro = 'Erro: ${e.code}');
                }
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meus produtos')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _formulario(context),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        stream: productRepo.meusProdutos(uid),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final lista = snap.data!;
          if (lista.isEmpty) {
            return const Center(child: Text('Nenhum produto. Toque em +'));
          }
          return ListView.builder(
            itemCount: lista.length,
            itemBuilder: (context, i) {
              final p = lista[i];
              final disponivel = p['disponivel'] == true;
              return ListTile(
                title: Text(p['nome'] ?? ''),
                subtitle: Text(
                  'R\$ ${p['preco']} • ${p['categoria']}\n'
                  '${disponivel ? 'Disponível' : 'Indisponível'}',
                ),
                isThreeLine: true,
                onTap: () => _formulario(context, produto: p),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: disponivel,
                      onChanged: (v) =>
                          productRepo.definirDisponibilidade(p['id'], v),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () => productRepo.remover(p['id']),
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