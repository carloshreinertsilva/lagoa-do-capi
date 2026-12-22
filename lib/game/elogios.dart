import 'dart:math';

/// As palavras que o jogo grita nos combos. Cada nível tem várias, sorteadas
/// sem repetir nenhuma até todas saírem. O sorteio é só enfeite: não usa o
/// gerador da partida e não muda o resultado de nada.
class Elogios {
  Elogios([Random? sorte]) : _sorte = sorte ?? Random();

  final Random _sorte;
  final _saco = <int, List<String>>{};
  final _ultima = <int, String>{};

  /// Nível do combo → palavras. A de 6 vale dali para cima, com mais opções
  /// porque uma cascata longa grita várias em seguida.
  static const palavras = <int, List<String>>{
    2: ['Boa!', 'Isso aí!', 'Legal!', 'Delícia!'],
    3: ['Muito bem!', 'Mandou bem!', 'Que beleza!', 'Arrasou!', 'Show!'],
    4: ['Incrível!', 'Demais!', 'Sensacional!', 'Que suco!', 'Fantástico!'],
    5: [
      'Espetacular!',
      'Fenomenal!',
      'Extraordinário!',
      'Que salada!',
      'Imparável!',
    ],
    6: [
      'Capivástico!',
      'Capitástico!',
      'Capincrível!',
      'Capitacular!',
      'Chuva de frutas!',
      'Lenda da lagoa!',
      'Explosão tropical!',
      'Que cascata!',
      'Inacreditável!',
      'Coisa de mestre!',
    ],
  };

  /// A próxima palavra (em português, para passar por `tr`) do combo [nivel].
  String proxima(int nivel) {
    final n = nivel.clamp(2, 6);
    var saco = _saco[n];
    if (saco == null || saco.isEmpty) {
      saco = [...palavras[n]!]..shuffle(_sorte);
      // Virou o saco: a primeira não pode ser a que acabou de sair.
      if (saco.last == _ultima[n]) saco.insert(0, saco.removeLast());
      _saco[n] = saco;
    }
    return _ultima[n] = saco.removeLast();
  }
}
