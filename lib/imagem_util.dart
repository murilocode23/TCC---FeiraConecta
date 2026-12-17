import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

/// Limite da foto já comprimida. O Firestore aceita até 1 MiB por documento
/// e o base64 aumenta o tamanho em cerca de 33%.
const int limiteFotoBytes = 450 * 1024;

class FotoEscolhida {
  FotoEscolhida(this.bytes) : dadosBase64 = base64Encode(bytes);
  final Uint8List bytes;
  final String dadosBase64;
}

/// Abre a galeria ou a câmera e devolve a foto já reduzida e comprimida.
/// Devolve null se o usuário cancelar.
Future<FotoEscolhida?> escolherFoto(ImageSource origem) async {
  final arquivo = await ImagePicker().pickImage(
    source: origem,
    maxWidth: 720,
    maxHeight: 720,
    imageQuality: 55,
  );
  if (arquivo == null) return null;
  final bytes = await arquivo.readAsBytes();
  if (bytes.length > limiteFotoBytes) {
    throw Exception('Foto muito grande. Escolha outra imagem.');
  }
  return FotoEscolhida(bytes);
}

final Map<String, Uint8List> _cache = {};

/// Decodifica a imagem uma única vez por item (publicação ou produto).
Uint8List? bytesDaImagem(Map<String, dynamic> item) {
  final dados = item['imagemBase64'];
  if (dados is! String || dados.isEmpty) return null;
  final chave = '${item['id']}:${dados.length}';
  return _cache.putIfAbsent(chave, () => base64Decode(dados));
}

/// Mostra a foto do item: endereço (Storage, no futuro) ou base64 (agora).
/// Não ocupa espaço se o item não tiver foto.
class ImagemDoItem extends StatelessWidget {
  const ImagemDoItem({super.key, required this.item, this.altura = 220});
  final Map<String, dynamic> item;
  final double altura;

  @override
  Widget build(BuildContext context) {
    final url = item['imagemUrl'];
    if (url is String && url.isNotEmpty) {
      return Image.network(
        url,
        height: altura,
        width: double.infinity,
        fit: BoxFit.cover,
      );
    }
    final bytes = bytesDaImagem(item);
    if (bytes == null) return const SizedBox.shrink();
    return Image.memory(
      bytes,
      height: altura,
      width: double.infinity,
      fit: BoxFit.cover,
      gaplessPlayback: true,
    );
  }
}