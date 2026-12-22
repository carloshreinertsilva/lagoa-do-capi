import 'textos_jogo.dart';
import 'textos_loja.dart';
import 'textos_modos.dart';
import 'textos_retencao.dart';
import 'textos_telas.dart';
import 'textos_vendas.dart';

abstract final class Textos {
  static final mapa = <String, Map<String, String>>{
    ..._base,
    ...textosJogo,
    ...textosTelas,
    ...textosLoja,
    ...textosModos,
    ...textosVendas,
    ...textosRetencao,
  };

  static const _base = <String, Map<String, String>>{
    'Jogar': {'en': 'Play', 'es': 'Jugar'},
    'Fase {n}': {'en': 'Level {n}', 'es': 'Nivel {n}'},
    'Fase {n}, bloqueada': {
      'en': 'Level {n}, locked',
      'es': 'Nivel {n}, bloqueado',
    },
    'Fase {n}, {e} de 3 estrelas': {
      'en': 'Level {n}, {e} of 3 stars',
      'es': 'Nivel {n}, {e} de 3 estrellas',
    },
    'Voltar': {'en': 'Back', 'es': 'Volver'},
    'Jogadas': {'en': 'Moves', 'es': 'Jugadas'},
    'Pontos': {'en': 'Points', 'es': 'Puntos'},
    'Filhotes': {'en': 'Pups', 'es': 'Crías'},
    'Lodo': {'en': 'Mud', 'es': 'Lodo'},
    'Faça {n} pontos': {'en': 'Score {n} points', 'es': 'Haz {n} puntos'},
    'Leve {n} filhotes até a superfície': {
      'en': 'Bring {n} pups to the surface',
      'es': 'Lleva {n} crías a la superficie',
    },
    'Limpe todo o lodo': {
      'en': 'Clear all the mud',
      'es': 'Limpia todo el lodo',
    },
    'Limpe o lodo e leve {n} filhotes até a superfície': {
      'en': 'Clear the mud and bring {n} pups to the surface',
      'es': 'Limpia el lodo y lleva {n} crías a la superficie',
    },
    'Colete {n} {fruta}': {
      'en': 'Collect {n} {fruta}',
      'es': 'Recoge {n} {fruta}',
    },
    'acerolas': {'en': 'acerolas', 'es': 'acerolas'},
    'cajus': {'en': 'cashew fruits', 'es': 'cajús'},
    'jabuticabas': {'en': 'jabuticabas', 'es': 'jabuticabas'},
    'limões': {'en': 'limes', 'es': 'limas'},
    'cocos': {'en': 'coconuts', 'es': 'cocos'},
    'Fase vencida!': {'en': 'Level complete!', 'es': '¡Nivel superado!'},
    'Quase!': {'en': 'So close!', 'es': '¡Casi!'},
    'Jogadas restantes: {n}': {
      'en': 'Moves left: {n}',
      'es': 'Jugadas restantes: {n}',
    },
    'As jogadas acabaram antes da meta.': {
      'en': 'You ran out of moves before reaching the goal.',
      'es': 'Las jugadas se acabaron antes de la meta.',
    },
    'Próxima fase': {'en': 'Next level', 'es': 'Siguiente nivel'},
    'Mapa': {'en': 'Map', 'es': 'Mapa'},
    'Tentar de novo': {'en': 'Try again', 'es': 'Intentar de nuevo'},
    '+5 jogadas': {'en': '+5 moves', 'es': '+5 jugadas'},
    'Novidade!': {'en': 'New!', 'es': '¡Novedad!'},
    'Entendi': {'en': 'Got it', 'es': 'Entendido'},
    'Arraste uma fruta para trocar com a vizinha e junte 3 iguais. Aqui tudo boia: as frutas sobem!':
        {
          'en': 'Drag a fruit to swap it with its neighbor and match 3. Everything floats here: the fruits rise!',
          'es': 'Arrastra una fruta para cambiarla con su vecina y junta 3 iguales. Aquí todo flota: ¡las frutas suben!',
        },
    'Os filhotes estão presos nas bolhas. Limpe as frutas acima deles para que subam até a superfície.':
        {
          'en': 'The pups are trapped in bubbles. Clear the fruits above them so they rise to the surface.',
          'es': 'Las crías están atrapadas en burbujas. Limpia las frutas de arriba para que suban a la superficie.',
        },
    'Nesta fase, a meta é coletar uma fruta específica. Fique de olho nela!': {
      'en': 'In this level, the goal is to collect one specific fruit. Keep an eye on it!',
      'es': 'En este nivel, la meta es recoger una fruta específica. ¡No la pierdas de vista!',
    },
    'O lodo fica no fundo. Junte frutas em cima das casas sujas para limpar.': {
      'en': 'The mud stays at the bottom. Match fruits on the dirty tiles to clean them.',
      'es': 'El lodo queda en el fondo. Junta frutas sobre las casillas sucias para limpiarlas.',
    },
    'Juntar 4 cria o Martelo, em L ou T cria a Pá e 5 em linha cria o Redemoinho. Troque-os para disparar!':
        {
          'en': 'Match 4 for a Hammer, an L or T for a Shovel, and 5 in a row for a Whirlpool. Swap them to fire!',
          'es': 'Junta 4 para el Martillo, en L o T para la Pala y 5 en línea para el Remolino. ¡Cámbialos para dispararlos!',
        },
    'Vença pelo menos uma fase por dia para manter seus dias seguidos e ganhar ferramentas!':
        {
          'en': 'Win at least one level a day to keep your streak going and earn tools!',
          'es': '¡Gana al menos un nivel al día para mantener tu racha y ganar herramientas!',
        },
    'Missões de hoje': {'en': "Today's missions", 'es': 'Misiones de hoy'},
    'Missões de hoje: {a} de 3. Sequência: {n}': {
      'en': "Today's missions: {a} of 3. Streak: {n}",
      'es': 'Misiones de hoy: {a} de 3. Racha: {n}',
    },
    'Missões de hoje completas! Sequência: {n}. +{e} estrelas': {
      'en': "Today's missions complete! Streak: {n}. +{e} stars",
      'es': '¡Misiones de hoy completas! Racha: {n}. +{e} estrellas',
    },
    'Missão concluída!': {
      'en': 'Mission complete!',
      'es': '¡Misión completada!',
    },
    'Vença {n} fases': {'en': 'Win {n} levels', 'es': 'Gana {n} niveles'},
    'Limpe {n} frutas': {'en': 'Clear {n} fruits', 'es': 'Limpia {n} frutas'},
    'Crie {n} especiais': {
      'en': 'Create {n} specials',
      'es': 'Crea {n} especiales',
    },
    'Faça um combo x{n}': {
      'en': 'Make a x{n} combo',
      'es': 'Haz un combo x{n}',
    },
    'Salve {n} filhotes': {'en': 'Save {n} pups', 'es': 'Salva {n} crías'},
    '{n} dia': {'en': '{n} day', 'es': '{n} día'},
    '{n} dias': {'en': '{n} days', 'es': '{n} días'},
    'Tudo feito por hoje. Volte amanhã!': {
      'en': 'All done for today. Come back tomorrow!',
      'es': 'Todo listo por hoy. ¡Vuelve mañana!',
    },
    'Complete as 3 para somar um dia e ganhar {e} estrelas.': {
      'en': 'Complete all 3 to add a day and earn {e} stars.',
      'es': 'Completa las 3 para sumar un día y ganar {e} estrellas.',
    },
    'Prêmios da sequência': {
      'en': 'Streak rewards',
      'es': 'Premios de la racha',
    },
    'Faltou um dia? O Capi guarda sua sequência uma vez.': {
      'en': 'Missed a day? Capi saves your streak once.',
      'es': '¿Faltaste un día? Capi guarda tu racha una vez.',
    },
    'Perdão usado. Ele volta a cada 7 dias seguidos.': {
      'en': 'Save used. It comes back every 7 days in a row.',
      'es': 'Perdón usado. Vuelve cada 7 días seguidos.',
    },
    'Boa!': {'en': 'Nice!', 'es': '¡Bien!'},
    'Muito bem!': {'en': 'Great!', 'es': '¡Muy bien!'},
    'Incrível!': {'en': 'Amazing!', 'es': '¡Increíble!'},
    'Espetacular!': {'en': 'Spectacular!', 'es': '¡Espectacular!'},
    'Isso aí!': {'en': "That's it!", 'es': '¡Eso es!'},
    'Legal!': {'en': 'Cool!', 'es': '¡Genial!'},
    'Delícia!': {'en': 'Yummy!', 'es': '¡Qué rico!'},
    'Mandou bem!': {'en': 'Well done!', 'es': '¡Bien hecho!'},
    'Que beleza!': {'en': 'Beautiful!', 'es': '¡Qué belleza!'},
    'Arrasou!': {'en': 'You rock!', 'es': '¡Te luciste!'},
    'Show!': {'en': 'Awesome!', 'es': '¡Bravo!'},
    'Demais!': {'en': 'Wow!', 'es': '¡Guau!'},
    'Sensacional!': {'en': 'Sensational!', 'es': '¡Sensacional!'},
    'Que suco!': {'en': 'So juicy!', 'es': '¡Qué jugoso!'},
    'Fantástico!': {'en': 'Fantastic!', 'es': '¡Fantástico!'},
    'Fenomenal!': {'en': 'Phenomenal!', 'es': '¡Fenomenal!'},
    'Extraordinário!': {'en': 'Extraordinary!', 'es': '¡Extraordinario!'},
    'Que salada!': {'en': 'Fruit salad!', 'es': '¡Qué ensalada!'},
    'Imparável!': {'en': 'Unstoppable!', 'es': '¡Imparable!'},
    'Capitástico!': {'en': 'Capylicious!', 'es': '¡Capitástico!'},
    'Capincrível!': {'en': 'Capycredible!', 'es': '¡Capincreíble!'},
    'Capitacular!': {'en': 'Capytacular!', 'es': '¡Capitacular!'},
    'Chuva de frutas!': {'en': 'Fruit storm!', 'es': '¡Lluvia de frutas!'},
    'Lenda da lagoa!': {'en': 'Lagoon legend!', 'es': '¡Leyenda de la laguna!'},
    'Explosão tropical!': {
      'en': 'Tropical blast!',
      'es': '¡Explosión tropical!',
    },
    'Que cascata!': {'en': 'What a cascade!', 'es': '¡Qué cascada!'},
    'Inacreditável!': {'en': 'Unbelievable!', 'es': '¡Inigualable!'},
    'Coisa de mestre!': {'en': 'Masterful!', 'es': '¡De maestros!'},
    'Salvo!': {'en': 'Saved!', 'es': '¡Salvada!'},
    'A lagoa se mexeu': {
      'en': 'The lagoon shifted',
      'es': 'La laguna se movió',
    },
    'superfície': {'en': 'surface', 'es': 'superficie'},
    'Lagoa: arraste uma fruta para trocar com a vizinha': {
      'en': 'Lagoon: drag a fruit to swap it with its neighbor',
      'es': 'Laguna: arrastra una fruta para cambiarla con su vecina',
    },
  };
}
