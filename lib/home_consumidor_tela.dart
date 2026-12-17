import 'package:cloud_firestore/cloud_firestore.dart' show GeoPoint;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'produtos_lojista_tela.dart' show productRepo;
import 'repositories/location_service.dart';
import 'repositories/product_repository.dart';
import 'repositories/store_repository.dart';

class HomeConsumidor extends StatefulWidget {
  const HomeConsumidor({super.key});

  @override
  State<HomeConsumidor> createState() => _HomeConsumidorState();
}

class _HomeConsumidorState extends State<HomeConsumidor> {
  final _busca = TextEditingController();
  final _loc = LocationService();
  final _storeRepo = StoreRepository();
  String _texto = '';
  String? _categoria;
  Position? _pos;
  bool _porProximidade = true;
  Map<String, Map<String, dynamic>> _lojas = {};

  @override
  void initState() {
    super.initState();
    _carregarLojas();
  }

  Future<void> _carregarLojas() async {
    try {
      final lojas = await _storeRepo.lojasAprovadas();
      if (mounted) setState(() => _lojas = lojas);
    } catch (_) {}
  }

  Future<void> _ativarLocalizacao() async {
    final aceitou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usar sua localização?'),
        content: const Text(
          'O FeiraConecta usa a sua localização apenas para mostrar a '
          'distância até as lojas. Você pode negar e continuar usando o app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Agora não'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Permitir'),
          ),
        ],
      ),
    );
    if (aceitou != true) return;
    final pos = await _loc.posicaoAtual();
    if (!mounted) return;
    if (pos == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Não foi possível obter a localização. Verifique a permissão e o GPS.',
          ),
        ),
      );
      return;
    }
    setState(() => _pos = pos);
  }

  double? _distancia(Map<String, dynamic> p) {
    final pos = _pos;
    if (pos == null) return null;
    final gp = _lojas[p['storeId']]?['localizacao'];
    if (gp is! GeoPoint) return null;
    return LocationService.distanciaMetros(
      pos.latitude,
      pos.longitude,
      gp.latitude,
      gp.longitude,
    );
  }

  Stream<List<Map<String, dynamic>>> get _stream {
    if (_texto.trim().isNotEmpty) return productRepo.buscar(_texto);
    if (_categoria != null) return productRepo.porCategoria(_categoria!);
    return productRepo.populares();
  }

  String get _titulo {
    if (_texto.trim().isNotEmpty) return 'Resultados da busca';
    if (_categoria != null) return _categoria!;
    return 'Produtos populares';
  }

  String _preco(dynamic v) =>
      'R\$ ${(v as num).toStringAsFixed(2).replaceAll('.', ',')}';

  void _abrirDetalhe(Map<String, dynamic> p) {
    productRepo.registrarVisualizacao(p['id']).catchError((_) {});
    final disponivel = p['disponivel'] == true;
    final loja = _lojas[p['storeId']];
    final dist = _distancia(p);
    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p['nome'] ?? '',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(_preco(p['preco'])),
            Text('Categoria: ${p['categoria']}'),
            Text(disponivel ? 'Disponível' : 'Indisponível'),
            if ((p['descricao'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(p['descricao']),
            ],
            const Divider(height: 32),
            Text('Retirada no local',
                style: Theme.of(context).textTheme.titleSmall),
            Text('${p['lojaNome']}'),
            if (loja?['endereco'] != null) Text('Endereço: ${loja!['endereco']}'),
            if (loja?['horario'] != null) Text('Horário: ${loja!['horario']}'),
            if (loja?['contato'] != null) Text('Contato: ${loja!['contato']}'),
            if (dist != null)
              Text('Distância: ${LocationService.formatar(dist)}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FeiraConecta')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _busca,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'O que você procura?',
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _texto = v),
            ),
          ),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ProductRepository.categorias
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: _categoria == c,
                        onSelected: (sel) =>
                            setState(() => _categoria = sel ? c : null),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: _pos == null ? _ativarLocalizacao : null,
                  icon: const Icon(Icons.my_location),
                  label: Text(_pos == null
                      ? 'Usar minha localização'
                      : 'Localização ativa'),
                ),
                if (_pos != null)
                  FilterChip(
                    label: const Text('Mais próximos'),
                    selected: _porProximidade,
                    onSelected: (v) => setState(() => _porProximidade = v),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                _titulo,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: _stream,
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
                final lista = List<Map<String, dynamic>>.from(snap.data!);
                if (_pos != null && _porProximidade) {
                  lista.sort((a, b) {
                    final da = _distancia(a);
                    final db = _distancia(b);
                    if (da == null && db == null) return 0;
                    if (da == null) return 1;
                    if (db == null) return -1;
                    return da.compareTo(db);
                  });
                }
                if (lista.isEmpty) {
                  return const Center(child: Text('Nenhum produto encontrado'));
                }
                return ListView.builder(
                  itemCount: lista.length,
                  itemBuilder: (context, i) {
                    final p = lista[i];
                    final disponivel = p['disponivel'] == true;
                    final dist = _distancia(p);
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      child: ListTile(
                        title: Text(p['nome'] ?? ''),
                        subtitle: Text(
                          '${p['lojaNome']}'
                          '${dist != null ? ' • ${LocationService.formatar(dist)}' : ''}'
                          '\n${_preco(p['preco'])}',
                        ),
                        isThreeLine: true,
                        trailing: Chip(
                          label:
                              Text(disponivel ? 'Disponível' : 'Indisponível'),
                          backgroundColor: disponivel
                              ? Colors.green.shade100
                              : Colors.red.shade100,
                        ),
                        onTap: () => _abrirDetalhe(p),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}