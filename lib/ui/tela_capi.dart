import 'package:flutter/material.dart';

import '../l10n/idioma.dart';
import 'kit.dart';
import 'palette.dart';

/// Largura máxima do conteúdo das telas secundárias em telas largas.
const larguraMaxTela = 520.0;

/// Moldura das telas secundárias (loja, passe, coleção, ajustes, modos):
/// cenário da lagoa, cabeçalho com voltar e título, conteúdo centralizado.
class TelaCapi extends StatelessWidget {
  const TelaCapi({
    super.key,
    required this.titulo,
    required this.corpo,
    this.direita,
    this.escurecer = 0.22,
  });

  final String titulo;
  final Widget corpo;

  /// Ficha à direita do título (ex.: saldo de estrelas).
  final Widget? direita;
  final double escurecer;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Cores.fundoBase,
    body: FundoCena(
      cena: Cena.lagoa,
      escurecer: escurecer,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: larguraMaxTela),
            child: Column(
              children: [
                CabecalhoCapi(titulo: titulo, direita: direita),
                Expanded(child: corpo),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Voltar redondo, título com contorno e uma ficha opcional à direita.
class CabecalhoCapi extends StatelessWidget {
  const CabecalhoCapi({super.key, required this.titulo, this.direita});
  final String titulo;
  final Widget? direita;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
    child: Row(
      children: [
        BotaoRedondo(
          icone: Icons.arrow_back_rounded,
          rotulo: tr('Voltar'),
          tamanho: 44,
          aoTocar: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Semantics(
            container: true,
            header: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: TextoContorno(
                titulo,
                tamanho: 30,
                cor: const Color(0xFFFFF3CF),
                maxLinhas: 1,
              ),
            ),
          ),
        ),
        if (direita != null) ...[const SizedBox(width: 8), direita!],
      ],
    ),
  );
}

/// Ficha de saldo: um ícone e um número com contorno.
class FichaSaldo extends StatelessWidget {
  const FichaSaldo({
    super.key,
    required this.icone,
    required this.valor,
    required this.rotulo,
  });
  final Widget icone;
  final String valor;
  final String rotulo;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: rotulo,
    excludeSemantics: true,
    child: PainelCapi(
      raio: 22,
      padding: const EdgeInsets.fromLTRB(8, 4, 12, 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          icone,
          const SizedBox(width: 5),
          TextoContorno(valor, tamanho: 19, maxLinhas: 1),
        ],
      ),
    ),
  );
}

/// Título de seção em ouro, com um filete que se apaga para a direita.
class TituloSecao extends StatelessWidget {
  const TituloSecao(this.texto, {super.key});
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Semantics(
      container: true,
      header: true,
      child: Row(
        children: [
          Flexible(
            child: TextoContorno(
              texto,
              tamanho: 21,
              cor: Cores.ouro,
              maxLinhas: 2,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                gradient: LinearGradient(
                  colors: [
                    Cores.ouro.withValues(alpha: 0.8),
                    Cores.ouro.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Medalhão redondo com degradê, para ícones de lista.
class Medalhao extends StatelessWidget {
  const Medalhao({
    super.key,
    this.icone,
    this.imagem,
    required this.cor,
    this.tamanho = 44,
  });
  final IconData? icone;
  final Widget? imagem;
  final Color cor;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Container(
    width: tamanho,
    height: tamanho,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(cor, Colors.white, 0.45)!, cor],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 2),
      boxShadow: [
        BoxShadow(
          color: Cores.contorno.withValues(alpha: 0.45),
          blurRadius: 6,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    alignment: Alignment.center,
    child:
        imagem ??
        Icon(
          icone,
          color: Colors.white,
          size: tamanho * 0.56,
          shadows: [
            Shadow(
              color: Cores.contorno.withValues(alpha: 0.6),
              offset: const Offset(0, 1.5),
              blurRadius: 2,
            ),
          ],
        ),
  );
}

/// Interruptor gordinho: verde ligado, azul-escuro desligado. Só desenho; a
/// ficha que o contém cuida do toque e da acessibilidade.
class InterruptorCapi extends StatelessWidget {
  const InterruptorCapi({super.key, required this.ligado});
  final bool ligado;

  @override
  Widget build(BuildContext context) {
    final d = Kit.anima(context)
        ? const Duration(milliseconds: 220)
        : Duration.zero;
    return AnimatedContainer(
      duration: d,
      curve: Curves.easeOutBack,
      width: 62,
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: ligado
              ? const [Cores.verdeEscuro, Cores.verde]
              : const [Color(0xFF082152), Cores.painel],
        ),
        border: Border.all(
          color: ligado ? Colors.white : Cores.borda.withValues(alpha: 0.6),
          width: 2,
        ),
      ),
      child: AnimatedAlign(
        duration: d,
        curve: Curves.easeOutBack,
        alignment: ligado ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0xFFD7E9FA)],
            ),
            boxShadow: [
              BoxShadow(
                color: Cores.contorno.withValues(alpha: 0.5),
                blurRadius: 3,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            ligado ? Icons.check_rounded : Icons.close_rounded,
            size: 16,
            color: ligado ? Cores.verdeEscuro : const Color(0xFF7B9CC2),
          ),
        ),
      ),
    );
  }
}

/// Uma linha em ficha: medalhão, título, detalhe opcional e algo à direita.
/// Com [aoTocar], a ficha inteira é um botão (ou interruptor, com
/// [ligado]).
class FichaOpcao extends StatelessWidget {
  const FichaOpcao({
    super.key,
    required this.icone,
    required this.cor,
    required this.titulo,
    this.detalhe,
    this.direita,
    this.aoTocar,
    this.ligado,
    this.botao = true,
    this.brilho = false,
    this.rotulo,
  });

  /// Rótulo de acessibilidade; padrão = título e detalhe.
  final String? rotulo;

  final IconData icone;
  final Color cor;
  final String titulo;
  final String? detalhe;
  final Widget? direita;
  final VoidCallback? aoTocar;

  /// Não nulo = interruptor, com este estado.
  final bool? ligado;

  /// Sem [aoTocar], ainda aparece como botão inativo para os leitores de tela.
  final bool botao;

  /// Contorno dourado para chamar atenção.
  final bool brilho;

  @override
  Widget build(BuildContext context) {
    final ativo = aoTocar != null;
    Widget ficha = PainelCapi(
      raio: 18,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Medalhao(icone: icone, cor: cor),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: _estiloTituloFicha),
                if (detalhe != null)
                  Text(detalhe!, style: corpo(14, Cores.suave)),
              ],
            ),
          ),
          if (direita != null) ...[const SizedBox(width: 8), direita!],
        ],
      ),
    );
    if (brilho) {
      ficha = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Cores.ouro.withValues(alpha: 0.55),
              blurRadius: 14,
              spreadRadius: 1,
            ),
          ],
        ),
        child: ficha,
      );
    }
    if (!ativo && botao && ligado == null) {
      ficha = Opacity(opacity: 0.55, child: ficha);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        container: true,
        button: botao && ligado == null,
        enabled: botao || ligado != null ? ativo : null,
        toggled: ligado,
        label: rotulo ?? (detalhe == null ? titulo : '$titulo. $detalhe'),
        excludeSemantics: true,
        onTap: aoTocar,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: aoTocar,
          child: ficha,
        ),
      ),
    );
  }
}

final _estiloTituloFicha = titulo(18);

/// Abre um [CartaoCapi] (o que [construtor] devolver) sobre um véu escuro,
/// como diálogo.
Future<T?> mostraCartao<T>(
  BuildContext context, {
  required WidgetBuilder construtor,
}) => showDialog<T>(
  context: context,
  barrierColor: const Color(0xB30B2A5C),
  builder: (c) => Material(
    type: MaterialType.transparency,
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: construtor(c),
      ),
    ),
  ),
);
