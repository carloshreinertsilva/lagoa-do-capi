import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/idioma.dart';
import '../services/ajustes.dart';
import '../services/sons.dart';
import '../ui/abrir_link.dart';
import '../ui/palette.dart';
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
  Widget build(BuildContext context) => Scaffold(
    body: Container(
      decoration: fundoJogo,
      child: SafeArea(
        child: ListenableBuilder(
          listenable: _a,
          builder: (context, _) => Column(
            children: [
              _topo(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  children: [
                    _chave(Icons.volume_up_rounded, tr('Som'), _a.som, (v) {
                      unawaited(_a.defineSom(v));
                      if (v) unawaited(Sons.carrega());
                    }),
                    _chave(
                      Icons.music_note_rounded,
                      tr('Música'),
                      _a.musica,
                      (v) => unawaited(_a.defineMusica(v)),
                    ),
                    const SizedBox(height: 14),
                    Text(tr('Idioma'), style: titulo(20, Cores.ouro)),
                    const SizedBox(height: 8),
                    _idiomas(),
                    const SizedBox(height: 14),
                    _linha(
                      Icons.privacy_tip_rounded,
                      tr('Política de privacidade'),
                      _abrePrivacidade,
                    ),
                    _linha(
                      Icons.restore_rounded,
                      tr('Restaurar compras'),
                      _restaurar == null ? null : _restauraCompras,
                    ),
                    _linha(
                      Icons.delete_forever_rounded,
                      tr('Apagar meus dados'),
                      _confirmaApagar
                          ? null
                          : () => setState(() => _confirmaApagar = true),
                      perigo: true,
                    ),
                    if (_confirmaApagar) _confirmacao(),
                    if (_versao != null) ...[
                      const SizedBox(height: 16),
                      Center(
                        child: Text(
                          tr('Versão {v}', {'v': _versao!}),
                          style: corpo(14, Cores.suave),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _topo() => Padding(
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
        Expanded(child: Text(tr('Ajustes'), style: titulo(30))),
      ],
    ),
  );

  Widget _caixa({required Widget filho}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Cores.painel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Cores.borda),
      ),
      clipBehavior: Clip.antiAlias,
      child: filho,
    ),
  );

  Widget _chave(
    IconData icone,
    String texto,
    bool valor,
    ValueChanged<bool> aoMudar,
  ) => _caixa(
    filho: Semantics(
      label: texto,
      toggled: valor,
      excludeSemantics: true,
      onTap: () => aoMudar(!valor),
      child: SwitchListTile(
        value: valor,
        onChanged: aoMudar,
        activeThumbColor: Cores.ouro,
        secondary: Icon(icone, color: Cores.ouro),
        title: Text(texto, style: corpo(18)),
      ),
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
        button: true,
        selected: atual,
        label: nome,
        excludeSemantics: true,
        child: Material(
          color: atual ? Cores.ouro : Cores.painel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: atual ? Cores.ouro : Cores.borda),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => unawaited(_a.defineIdioma(codigo)),
            child: SizedBox(
              height: 52,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      nome,
                      maxLines: 1,
                      style: corpo(
                        16,
                        atual ? const Color(0xFF3A2300) : Cores.texto,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _linha(
    IconData icone,
    String texto,
    VoidCallback? aoTocar, {
    bool perigo = false,
  }) {
    final cor = aoTocar == null && !perigo
        ? Cores.suave
        : (perigo ? const Color(0xFFFF8A80) : Cores.texto);
    return _caixa(
      filho: Semantics(
        button: true,
        enabled: aoTocar != null,
        label: texto,
        excludeSemantics: true,
        child: InkWell(
          onTap: aoTocar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(icone, color: perigo ? cor : Cores.ouro),
                const SizedBox(width: 12),
                Expanded(child: Text(texto, style: corpo(18, cor))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _confirmacao() => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF3A1626),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFFF8A80)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(
            'Isso apaga fases, estrelas, bichos e chapéus deste aparelho. Não dá para desfazer.',
          ),
          style: corpo(16),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: tr('Cancelar'),
                excludeSemantics: true,
                child: OutlinedButton(
                  onPressed: _apagando
                      ? null
                      : () => setState(() => _confirmaApagar = false),
                  child: Text(tr('Cancelar'), style: corpo(16)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                button: true,
                label: tr('Apagar tudo'),
                excludeSemantics: true,
                child: FilledButton(
                  onPressed: _apagando ? null : _apaga,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFE5484D),
                    foregroundColor: Colors.white,
                  ),
                  child: Text(tr('Apagar tudo'), style: corpo(16)),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
