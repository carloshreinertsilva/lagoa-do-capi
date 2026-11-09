import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/fases.dart';
import '../core/lagoa.dart';
import '../l10n/idioma.dart';
import '../ui/palette.dart';

/// Endereço público do jogo, usado nos textos de compartilhar.
const urlDoJogo = 'https://capimatch.vercel.app';

/// Jogadas de uma partida de desafio ou duelo. Mudar isto muda o valor dos
/// links de duelo já enviados.
const jogadasDeModo = 20;

/// A partida dos modos: tabuleiro limpo, todas as frutas, vale o total de
/// pontos ao fim das jogadas.
Fase faseDePontos(int semente) => Fase(
  numero: 0,
  config: ConfigLagoa(seed: semente),
  jogadas: jogadasDeModo,
  dificuldade: Dificuldade.normal,
  livre: true,
);

/// Compartilha [texto] pela janela do aparelho, com [imagem] quando houver.
/// Na web copia o texto, que funciona em qualquer navegador.
Future<void> compartilhar(
  BuildContext context, {
  required String texto,
  Uint8List? imagem,
  String nomeImagem = 'capimatch.png',
  GlobalKey? origem,
}) async {
  final mensageiro = ScaffoldMessenger.of(context);
  void avisa(String s) => mensageiro
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(s)));
  try {
    if (kIsWeb) {
      try {
        await Clipboard.setData(ClipboardData(text: texto));
        avisa(tr('Mensagem copiada. Cole para enviar.'));
      } catch (e) {
        // Navegador sem permissão de copiar: o jogador copia à mão.
        debugPrint('Copiar: $e');
        if (context.mounted) await _mostraTexto(context, texto);
      }
      return;
    }
    final caixa = origem?.currentContext?.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        text: texto,
        files: imagem == null
            ? null
            : [XFile.fromData(imagem, mimeType: 'image/png', name: nomeImagem)],
        fileNameOverrides: imagem == null ? null : [nomeImagem],
        // Sem a origem, a janela de compartilhar falha no iPad.
        sharePositionOrigin: caixa == null
            ? null
            : caixa.localToGlobal(Offset.zero) & caixa.size,
      ),
    );
  } catch (e) {
    debugPrint('Compartilhar: $e');
    avisa(tr('Não deu para compartilhar agora.'));
  }
}

Future<void> _mostraTexto(BuildContext context, String texto) =>
    showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Cores.painel,
        title: Text(tr('Copie a mensagem'), style: titulo(24, Cores.ouro)),
        content: SelectableText(texto, style: corpo(16)),
        actions: [
          Semantics(
            button: true,
            label: tr('Entendi'),
            excludeSemantics: true,
            child: TextButton(
              onPressed: () => Navigator.of(d).pop(),
              child: Text(tr('Entendi'), style: corpo(16, Cores.ouro)),
            ),
          ),
        ],
      ),
    );

/// A moldura das telas de modo: voltar, título e conteúdo que rola.
class TelaDeModo extends StatelessWidget {
  const TelaDeModo({super.key, required this.nome, required this.filhos});
  final String nome;
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    label: tr('Voltar'),
                    excludeSemantics: true,
                    child: IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Cores.texto,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      nome,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titulo(30),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: filhos,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
