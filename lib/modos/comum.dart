import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/fases.dart';
import '../core/lagoa.dart' hide Entrada;
import '../game/cartao_fim.dart' show BotaoJogo;
import '../l10n/idioma.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/tela_capi.dart';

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
    mostraCartao<void>(
      context,
      construtor: (d) => CartaoCapi(
        titulo: tr('Copie a mensagem'),
        estiloTitulo: EstiloBotao.azul,
        filhos: [
          SelectableText(texto, style: corpo(16)),
          const SizedBox(height: 12),
          BotaoCapi(
            texto: tr('Entendi'),
            altura: 48,
            tamanhoTexto: 19,
            aoTocar: () => Navigator.of(d).pop(),
          ),
        ],
      ),
    );

/// A moldura das telas de modo: cenário da lagoa, voltar, título e o
/// conteúdo centralizado, entrando em cascata.
class TelaDeModo extends StatelessWidget {
  const TelaDeModo({
    super.key,
    required this.nome,
    required this.filhos,
    this.sobre,
  });
  final String nome;
  final List<Widget> filhos;

  /// Camada por cima de tudo, sem toque (ex.: confete).
  final Widget? sobre;

  @override
  Widget build(BuildContext context) => TelaCapi(
    titulo: nome,
    escurecer: 0.2,
    corpo: Stack(
      children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < filhos.length; i++)
                    Entrada(
                      atraso: Duration(milliseconds: 70 * i),
                      child: filhos[i],
                    ),
                ],
              ),
            ),
          ),
        ),
        if (sobre != null) Positioned.fill(child: IgnorePointer(child: sobre)),
      ],
    ),
  );
}

/// O Capi do modo, flutuando sobre uma luz.
class CapiDoModo extends StatelessWidget {
  const CapiDoModo({super.key, required this.asset, this.altura = 130});
  final String asset;
  final double altura;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: altura + 16,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: altura * 1.3,
          height: altura * 1.3,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                const Color(0xFFFFF3CF).withValues(alpha: 0.5),
                const Color(0xFFFFF3CF).withValues(alpha: 0),
              ],
            ),
          ),
        ),
        Flutuar(
          child: Image.asset(
            asset,
            height: altura,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
        ),
      ],
    ),
  );
}

/// Botão de compartilhar em destaque: grande, com ícone e respiro.
class BotaoCompartilhar extends StatelessWidget {
  const BotaoCompartilhar({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.estilo = EstiloBotao.verde,
  });
  final String texto;
  final VoidCallback? aoTocar;
  final EstiloBotao estilo;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      container: true,
      child: BotaoCapi(
        texto: texto,
        icone: Icons.ios_share_rounded,
        estilo: estilo,
        altura: 56,
        tamanhoTexto: 21,
        pulsar: aoTocar != null,
        aoTocar: aoTocar,
      ),
    ),
  );
}

/// [BotaoJogo] num nó de acessibilidade próprio, para o rótulo não se
/// juntar aos textos do cartão.
class BotaoDeModo extends StatelessWidget {
  const BotaoDeModo({
    super.key,
    required this.texto,
    required this.aoTocar,
    this.principal = false,
    this.pulsar = false,
  });
  final String texto;
  final VoidCallback? aoTocar;
  final bool principal, pulsar;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: BotaoJogo(
      texto: texto,
      aoTocar: aoTocar,
      principal: principal,
      pulsar: pulsar,
    ),
  );
}
