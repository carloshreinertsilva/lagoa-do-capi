import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/idioma.dart';
import '../services/ajustes.dart';
import '../services/musica.dart';
import '../services/sons.dart';
import '../ui/abrir_link.dart';
import '../ui/kit.dart';
import '../ui/palette.dart';
import '../ui/tela_capi.dart';
import 'abertura_screen.dart';
import 'rotas.dart';

const urlPrivacidade = 'https://capimatch.vercel.app/privacidade/';

class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key, required this.dados, this.restaurar});
  final DadosApp dados;

  /// Por padrão usa [Rotas.restaurarCompras].
  final Future<void> Function()? restaurar;

  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  bool _confirmaApagar = false;
  bool _apagando = false;
  String? _versao;
  final _chaveConfirma = GlobalKey();

  Ajustes get _a => widget.dados.ajustes;
  Future<void> Function()? get _restaurar =>
      widget.restaurar ?? Rotas.restaurarCompras;

  @override
  void initState() {
    super.initState();
    versaoInstalada().then((v) {
      if (mounted) setState(() => _versao = v);
    });
  }

  void _avisa(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _abrePrivacidade() async {
    if (await abrirLink(urlPrivacidade)) return;
    await Clipboard.setData(const ClipboardData(text: urlPrivacidade));
    if (mounted) _avisa(tr('Endereço copiado. Cole no navegador.'));
  }

  Future<void> _restauraCompras() async {
    try {
      await _restaurar!();
      if (mounted) _avisa(tr('Compras restauradas.'));
    } catch (e) {
      debugPrint('Restaurar compras: $e');
      if (mounted) _avisa(tr('Não deu para restaurar agora.'));
    }
  }

  void _mudaSom(bool v) {
    unawaited(_a.defineSom(v));
    if (v) unawaited(Sons.carrega());
  }

  void _mudaMusica(bool v) {
    // defineMusica já troca Ajustes.musicaAtiva antes de salvar.
    unawaited(_a.defineMusica(v));
    Musica.atualiza();
  }

  void _mudaLembrete(bool v) {
    final l = widget.dados.lembretes;
    unawaited(l != null ? l.define(v) : _a.defineLembrete(v));
  }

  void _mudaEstatisticas(bool v) {
    unawaited(_a.defineEstatisticas(v));
    widget.dados.analise.defineLigada(v);
  }

  /// Mostra o cartão de confirmação e rola até ele.
  void _pedeConfirmacao() {
    setState(() => _confirmaApagar = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _chaveConfirma.currentContext;
      if (c == null || !c.mounted) return;
      Scrollable.ensureVisible(
        c,
        alignment: 0.5,
        duration: Kit.anima(c)
            ? const Duration(milliseconds: 320)
            : Duration.zero,
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _apaga() async {
    setState(() => _apagando = true);
    final nav = Navigator.of(context);
    await _a.apagaTudo();
    // Recomeça pela abertura, com o progresso recarregado do zero.
    nav.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const AberturaScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => TelaCapi(
    titulo: tr('Ajustes'),
    escurecer: 0.25,
    corpo: ListenableBuilder(
      listenable: _a,
      builder: (context, _) {
        var i = 0;
        Widget entra(Widget w) => Entrada(
          atraso: Duration(milliseconds: 50 * i++),
          child: w,
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            entra(
              FichaOpcao(
                icone: _a.som
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                cor: Cores.azulBotao,
                titulo: tr('Som'),
                ligado: _a.som,
                direita: InterruptorCapi(ligado: _a.som),
                aoTocar: () => _mudaSom(!_a.som),
              ),
            ),
            entra(
              FichaOpcao(
                icone: _a.musica
                    ? Icons.music_note_rounded
                    : Icons.music_off_rounded,
                cor: const Color(0xFFFF7EC8),
                titulo: tr('Música'),
                ligado: _a.musica,
                direita: InterruptorCapi(ligado: _a.musica),
                aoTocar: () => _mudaMusica(!_a.musica),
              ),
            ),
            entra(
              FichaOpcao(
                icone: _a.lembrete
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_off_rounded,
                cor: const Color(0xFFFFB020),
                titulo: tr('Lembrete diário'),
                ligado: _a.lembrete,
                direita: InterruptorCapi(ligado: _a.lembrete),
                aoTocar: () => _mudaLembrete(!_a.lembrete),
              ),
            ),
            entra(
              FichaOpcao(
                icone: Icons.insights_rounded,
                cor: const Color(0xFF8E7BFF),
                titulo: tr('Estatísticas de uso'),
                ligado: _a.estatisticas,
                direita: InterruptorCapi(ligado: _a.estatisticas),
                aoTocar: () => _mudaEstatisticas(!_a.estatisticas),
              ),
            ),
            entra(TituloSecao(tr('Idioma'))),
            entra(_idiomas()),
            const SizedBox(height: 18),
            entra(
              FichaOpcao(
                icone: Icons.restore_rounded,
                cor: Cores.verde,
                titulo: tr('Restaurar compras'),
                direita: const Icon(
                  Icons.chevron_right_rounded,
                  color: Cores.suave,
                ),
                aoTocar: _restaurar == null ? null : _restauraCompras,
              ),
            ),
            entra(
              FichaOpcao(
                icone: Icons.privacy_tip_rounded,
                cor: Cores.azulBotaoEscuro,
                titulo: tr('Política de privacidade'),
                direita: const Icon(
                  Icons.open_in_new_rounded,
                  color: Cores.suave,
                ),
                aoTocar: _abrePrivacidade,
              ),
            ),
            const SizedBox(height: 8),
            // O botão vermelho dá lugar ao cartão de confirmação.
            if (_confirmaApagar)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: KeyedSubtree(key: _chaveConfirma, child: _confirmacao()),
              )
            else
              entra(
                BotaoCapi(
                  texto: tr('Apagar meus dados'),
                  icone: Icons.delete_forever_rounded,
                  estilo: EstiloBotao.vermelho,
                  altura: 50,
                  tamanhoTexto: 19,
                  aoTocar: _pedeConfirmacao,
                ),
              ),
            if (_versao != null) ...[
              const SizedBox(height: 18),
              Center(
                child: Text(
                  tr('Versão {v}', {'v': _versao!}),
                  style: corpo(14, Cores.suave),
                ),
              ),
            ],
          ],
        );
      },
    ),
  );

  Widget _idiomas() => Row(
    children: [
      _idioma('pt', tr('Português')),
      const SizedBox(width: 8),
      _idioma('en', tr('English')),
      const SizedBox(width: 8),
      _idioma('es', tr('Español')),
    ],
  );

  Widget _idioma(String codigo, String nome) {
    final atual = _a.idioma == codigo;
    return Expanded(
      child: Semantics(
        selected: atual,
        child: BotaoCapi(
          texto: nome,
          rotulo: nome,
          estilo: atual ? EstiloBotao.ouro : EstiloBotao.azul,
          icone: atual ? Icons.check_rounded : null,
          altura: 46,
          tamanhoTexto: 17,
          aoTocar: () => unawaited(_a.defineIdioma(codigo)),
        ),
      ),
    );
  }

  /// Confirmação na própria tela, sem diálogo.
  Widget _confirmacao() => Center(
    child: CartaoCapi(
      titulo: tr('Tem certeza?'),
      largura: 420,
      filhos: [
        Text(
          tr(
            'Isso apaga fases, estrelas, bichos e chapéus deste aparelho. Não dá para desfazer.',
          ),
          textAlign: TextAlign.center,
          style: corpo(16),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                child: BotaoCapi(
                  texto: tr('Cancelar'),
                  estilo: EstiloBotao.azul,
                  altura: 48,
                  tamanhoTexto: 18,
                  aoTocar: _apagando
                      ? null
                      : () => setState(() => _confirmaApagar = false),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                container: true,
                child: BotaoCapi(
                  texto: tr('Apagar tudo'),
                  estilo: EstiloBotao.vermelho,
                  altura: 48,
                  tamanhoTexto: 18,
                  aoTocar: _apagando ? null : _apaga,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
