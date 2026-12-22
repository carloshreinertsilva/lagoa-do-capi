import 'package:flutter/material.dart';

import '../core/lagoa.dart' show Ferramenta;
import '../analise/analise.dart';
import '../game/cartao_fim.dart';
import '../ofertas/motor_ofertas.dart';
import '../promo/mais_jogos.dart';
import '../screens/mapa_screen.dart' show SeloDificil;
import 'kit.dart';
import 'painel_oferta.dart';
import 'palette.dart';

/// Vitrine do kit visual, para conferência. Só se abre pela rota `/vitrine`
/// (na web, `#/vitrine`); nenhum botão do jogo leva até aqui. Os textos são
/// fixos de propósito: esta tela não é vista pelo jogador.
class VitrineKit extends StatefulWidget {
  const VitrineKit({super.key});

  @override
  State<VitrineKit> createState() => _VitrineKitState();
}

class _VitrineKitState extends State<VitrineKit> {
  int _festa = 0;

  /// Cartão de fim à mostra: 0 nenhum, 1 vitória, 2 derrota.
  int _fim = 0;

  Widget _secao(String nome) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: TextoContorno(nome, tamanho: 22),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FundoCena(
      cena: Cena.lagoa,
      child: Stack(
        children: [
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
              children: [
                Row(
                  children: [
                    BotaoRedondo(
                      icone: Icons.arrow_back_rounded,
                      rotulo: 'Voltar',
                      aoTocar: Navigator.of(context).canPop()
                          ? () => Navigator.of(context).pop()
                          : null,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: TextoContorno('Vitrine do kit', tamanho: 32),
                    ),
                    const BotaoRedondo(
                      icone: Icons.settings_rounded,
                      rotulo: 'Ajustes',
                      estilo: EstiloBotao.ouro,
                      aoTocar: _nada,
                    ),
                  ],
                ),
                _secao('Botões'),
                for (final (i, e) in EstiloBotao.values.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Entrada(
                      atraso: Duration(milliseconds: 70 * i),
                      child: BotaoCapi(
                        texto: 'Estilo ${e.name}',
                        estilo: e,
                        icone: i.isEven ? Icons.play_arrow_rounded : null,
                        aoTocar: _nada,
                      ),
                    ),
                  ),
                const BotaoCapi(
                  texto: 'Jogar!',
                  aoTocar: _nada,
                  pulsar: true,
                  altura: 66,
                  tamanhoTexto: 30,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Expanded(
                      child: BotaoCapi(
                        texto: 'Desabilitado',
                        aoTocar: null,
                        altura: 48,
                        tamanhoTexto: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    BotaoCapi(
                      texto: '120',
                      largura: 120,
                      altura: 48,
                      tamanhoTexto: 20,
                      estilo: EstiloBotao.ouro,
                      prefixo: const EstrelaCapi(tamanho: 26),
                      aoTocar: _nada,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final e in EstiloBotao.values)
                      BotaoRedondo(
                        icone: Icons.pause_rounded,
                        rotulo: 'Pausa',
                        estilo: e,
                        aoTocar: _nada,
                      ),
                  ],
                ),
                _secao('Compra e oferta'),
                BotaoCompra(
                  texto: '+5 jogadas',
                  detalhe: 'Continue de onde parou',
                  preco: r'R$ 1,90',
                  icone: const MedalhaJogadas(tamanho: 52),
                  aoTocar: _nada,
                ),
                const SizedBox(height: 10),
                BotaoCompra(
                  texto: '+5 jogadas',
                  detalhe: 'Assista a um vídeo',
                  icone: const MedalhaJogadas(tamanho: 52),
                  estilo: EstiloCompra.video,
                  aoTocar: _nada,
                ),
                BotaoNaoObrigado(texto: 'Não, obrigado', aoTocar: _nada),
                const SizedBox(height: 8),
                PainelCapi(
                  child: PainelOferta(
                    oferta: const Oferta(
                      'pre_fase',
                      Opcao.comprarMartelos,
                      Opcao.videoMartelo,
                    ),
                    preco: (o) =>
                        o == Opcao.comprarMartelos ? r'R$ 4,90' : null,
                    aoEscolher: (_) {},
                    aoRecusar: _nada,
                  ),
                ),
                const SizedBox(height: 10),
                const Center(child: SeloDificil()),
                const SizedBox(height: 10),
                const CartaoMaisJogos(analise: SemAnalise(), onde: 'vitrine'),
                _secao('Painéis'),
                PainelCapi(
                  child: Text(
                    'Painel vidro oceano: texto claro sobre azul.',
                    style: corpo(16),
                  ),
                ),
                const SizedBox(height: 12),
                PainelCapi(
                  claro: true,
                  child: Text(
                    'Painel creme: texto marrom.',
                    style: corpo(16, Cores.marrom),
                  ),
                ),
                _secao('Faixas'),
                const Center(child: FaixaTitulo('Fase 12')),
                const SizedBox(height: 8),
                const Center(
                  child: FaixaTitulo('Vitória!', estilo: EstiloBotao.verde),
                ),
                const SizedBox(height: 8),
                const Center(
                  child: FaixaTitulo('Tesouro', estilo: EstiloBotao.ouro),
                ),
                _secao('Cartão'),
                Center(
                  child: CartaoCapi(
                    titulo: 'Fase vencida!',
                    estiloTitulo: EstiloBotao.verde,
                    filhos: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          EstrelaCapi(tamanho: 56),
                          EstrelaCapi(tamanho: 72),
                          EstrelaCapi(tamanho: 56, acesa: false),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Filhotes resgatados: 3', style: corpo(16)),
                      const SizedBox(height: 12),
                      const BotaoCapi(texto: 'Próxima fase', aoTocar: _nada),
                      const SizedBox(height: 8),
                      const BotaoCapi(
                        texto: 'Sair',
                        estilo: EstiloBotao.azul,
                        altura: 50,
                        tamanhoTexto: 20,
                        aoTocar: _nada,
                      ),
                    ],
                  ),
                ),
                _secao('Texto com contorno'),
                const TextoContorno('Capivástico!', tamanho: 44),
                const TextoContorno(
                  'Combo x4',
                  tamanho: 34,
                  cor: Cores.ouro,
                  contorno: Cores.marrom,
                ),
                _secao('Personagem'),
                Center(
                  child: Flutuar(
                    child: Image.asset('assets/capi/feliz.webp', height: 140),
                  ),
                ),
                _secao('Fim de fase'),
                Row(
                  children: [
                    Expanded(
                      child: BotaoCapi(
                        texto: 'Vitória',
                        aoTocar: () => setState(() => _fim = 1),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BotaoCapi(
                        texto: 'Derrota',
                        estilo: EstiloBotao.azul,
                        aoTocar: () => setState(() => _fim = 2),
                      ),
                    ),
                  ],
                ),
                _secao('Celebração'),
                BotaoCapi(
                  texto: 'Soltar confete',
                  estilo: EstiloBotao.vermelho,
                  icone: Icons.celebration_rounded,
                  aoTocar: () => setState(() => _festa++),
                ),
                _secao('Cena submersa'),
                const SizedBox(
                  height: 260,
                  child: ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(20)),
                    child: FundoCena(
                      cena: Cena.submersa,
                      child: SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_festa > 0) Confete(key: ValueKey(_festa)),
          if (_fim != 0)
            CartaoFim(
              key: ValueKey(_fim),
              venceu: _fim == 1,
              estrelas: _fim == 1 ? 3 : 0,
              filhotes: 2,
              restantes: _fim == 1 ? 4 : 0,
              pontos: 5320,
              premio: _fim == 1 ? Ferramenta.martelo : null,
              faltas: _fim == 1
                  ? const []
                  : const [Falta('Faltaram 350 pontos')],
              aoProxima: _fim == 1 ? () => setState(() => _fim = 0) : null,
              aoTentar: () => setState(() => _fim = 0),
              rotuloSair: 'Mapa',
              aoSair: () => setState(() => _fim = 0),
            ),
        ],
      ),
    ),
  );
}

void _nada() {}
