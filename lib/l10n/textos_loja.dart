import 'idioma.dart';

/// Texto da loja, do passe e dos anúncios no idioma do jogador. Procura em
/// [textosLoja] e, sem tradução ali, cai no [tr] comum.
String trLoja(String pt, [Map<String, Object> dados = const {}]) =>
    tr(textosLoja[pt]?[idiomaAtual] ?? pt, dados);

/// Traduções da área "loja". Chave em português.
const textosLoja = <String, Map<String, String>>{
  // Produtos.
  'Remover anúncios': {'en': 'Remove ads', 'es': 'Quitar anuncios'},
  'Sem anúncios entre fases, para sempre.': {
    'en': 'No ads between levels, forever.',
    'es': 'Sin anuncios entre niveles, para siempre.',
  },
  'Pacote Inicial': {'en': 'Starter Pack', 'es': 'Paquete Inicial'},
  'Sem anúncios entre fases + 300 estrelas + o Capacete Dourado.': {
    'en': 'No ads between levels + 300 stars + the Golden Helmet.',
    'es': 'Sin anuncios entre niveles + 300 estrellas + el Casco Dorado.',
  },
  '5 continuações': {'en': '5 continues', 'es': '5 continuaciones'},
  '5 usos de +5 jogadas, para quando as jogadas acabarem.': {
    'en': '5 uses of +5 moves, for when you run out of moves.',
    'es': '5 usos de +5 jugadas, para cuando se acaben las jugadas.',
  },
  'Mini kit': {'en': 'Mini kit', 'es': 'Mini kit'},
  '1 martelo, 1 pá e 1 redemoinho.': {
    'en': '1 hammer, 1 shovel and 1 whirlpool.',
    'es': '1 martillo, 1 pala y 1 remolino.',
  },
  'Kit de ferramentas': {'en': 'Tool kit', 'es': 'Kit de herramientas'},
  '3 martelos, 3 pás e 3 redemoinhos.': {
    'en': '3 hammers, 3 shovels and 3 whirlpools.',
    'es': '3 martillos, 3 palas y 3 remolinos.',
  },
  '150 estrelas': {'en': '150 stars', 'es': '150 estrellas'},
  '400 estrelas': {'en': '400 stars', 'es': '400 estrellas'},
  '1.000 estrelas': {'en': '1,000 stars', 'es': '1.000 estrellas'},
  'Passe do Capi premium': {
    'en': "Capi's Pass premium",
    'es': 'Pase de Capi premium',
  },
  'Trilha premium da temporada: 3 chapéus, 141 estrelas e ferramentas.': {
    'en': "This season's premium track: 3 hats, 141 stars and tools.",
    'es': 'Ruta premium de la temporada: 3 sombreros, 141 estrellas y herramientas.',
  },
  // Compra.
  'Pronto! {produto} é seu.': {
    'en': 'Done! {produto} is yours.',
    'es': '¡Listo! {produto} es tuyo.',
  },
  'Pagamento pendente. Assim que for aprovado, entregamos na hora.': {
    'en': 'Payment pending. We will deliver as soon as it is approved.',
    'es': 'Pago pendiente. Lo entregamos en cuanto se apruebe.',
  },
  'Não deu certo agora. Tente de novo.': {
    'en': "That didn't work. Please try again.",
    'es': 'No funcionó. Inténtalo de nuevo.',
  },
  'A loja não está disponível agora. Tente mais tarde.': {
    'en': 'The shop is not available right now. Try again later.',
    'es': 'La tienda no está disponible ahora. Inténtalo más tarde.',
  },
  'Pronto! Suas compras foram verificadas.': {
    'en': 'Done! Your purchases have been checked.',
    'es': '¡Listo! Tus compras fueron verificadas.',
  },
  'Gastar {n} estrelas?': {
    'en': 'Spend {n} stars?',
    'es': '¿Gastar {n} estrellas?',
  },
  'Agora não': {'en': 'Not now', 'es': 'Ahora no'},
  'Comprar': {'en': 'Buy', 'es': 'Comprar'},
  'Faltam estrelas para esta compra.': {
    'en': 'Not enough stars for this purchase.',
    'es': 'Faltan estrellas para esta compra.',
  },
  'Comprar {item} por {preco}': {
    'en': 'Buy {item} for {preco}',
    'es': 'Comprar {item} por {preco}',
  },
  'Comprar {item} por {n} estrelas': {
    'en': 'Buy {item} for {n} stars',
    'es': 'Comprar {item} por {n} estrellas',
  },
  'Abrindo…': {'en': 'Opening…', 'es': 'Abriendo…'},
  // Tela da loja.
  'Loja do Capi': {'en': "Capi's Shop", 'es': 'Tienda de Capi'},
  'Você tem {n} estrelas': {
    'en': 'You have {n} stars',
    'es': 'Tienes {n} estrellas',
  },
  'Sem anúncios entre fases': {
    'en': 'No ads between levels',
    'es': 'Sin anuncios entre niveles',
  },
  'Obrigado por apoiar o CapiMatch!': {
    'en': 'Thanks for supporting CapiMatch!',
    'es': '¡Gracias por apoyar CapiMatch!',
  },
  'Para levar à partida': {
    'en': 'To bring to your game',
    'es': 'Para llevar a la partida',
  },
  'Você tem {n} usos guardados': {
    'en': 'You have {n} uses saved',
    'es': 'Tienes {n} usos guardados',
  },
  'Gaste suas estrelas': {
    'en': 'Spend your stars',
    'es': 'Gasta tus estrellas',
  },
  'Estrelas': {'en': 'Stars', 'es': 'Estrellas'},
  'Um martelo': {'en': 'One hammer', 'es': 'Un martillo'},
  'Uma pá': {'en': 'One shovel', 'es': 'Una pala'},
  'Um redemoinho': {'en': 'One whirlpool', 'es': 'Un remolino'},
  'Você tem {n}': {'en': 'You have {n}', 'es': 'Tienes {n}'},
  'Opções de privacidade dos anúncios': {
    'en': 'Ad privacy options',
    'es': 'Opciones de privacidad de anuncios',
  },
  'O pagamento é feito pela App Store. Nada aqui é sorteio: você sempre sabe o que está comprando.':
      {
        'en': 'Payment goes through the App Store. Nothing here is random: you always know what you are buying.',
        'es': 'El pago se hace en la App Store. Nada aquí es un sorteo: siempre sabes lo que compras.',
      },
  'O pagamento é feito pelo Google Play. Nada aqui é sorteio: você sempre sabe o que está comprando.':
      {
        'en': 'Payment goes through Google Play. Nothing here is random: you always know what you are buying.',
        'es': 'El pago se hace en Google Play. Nada aquí es un sorteo: siempre sabes lo que compras.',
      },
  'Oferta de boas-vindas: acaba em {n} dias': {
    'en': 'Welcome offer: ends in {n} days',
    'es': 'Oferta de bienvenida: termina en {n} días',
  },
  'Oferta de boas-vindas: acaba em {n} h': {
    'en': 'Welcome offer: ends in {n} h',
    'es': 'Oferta de bienvenida: termina en {n} h',
  },
  // Passe.
  'Abrir o Passe do Capi': {
    'en': "Open Capi's Pass",
    'es': 'Abrir el Pase de Capi',
  },
  'Passe do Capi': {'en': "Capi's Pass", 'es': 'Pase de Capi'},
  '{n} prêmios para pegar. Toque para ver.': {
    'en': '{n} rewards to collect. Tap to see.',
    'es': '{n} premios para recoger. Toca para ver.',
  },
  'Premium liberado nesta temporada. Toque para ver.': {
    'en': 'Premium unlocked this season. Tap to see.',
    'es': 'Premium desbloqueado esta temporada. Toca para ver.',
  },
  'Trilha premium da temporada: {preco}. Toque para ver.': {
    'en': "This season's premium track: {preco}. Tap to see.",
    'es': 'Ruta premium de la temporada: {preco}. Toca para ver.',
  },
  'Temporada {t}: faltam {n} dias': {
    'en': 'Season {t}: {n} days left',
    'es': 'Temporada {t}: faltan {n} días',
  },
  'Nível {n} de {t}': {'en': 'Level {n} of {t}', 'es': 'Nivel {n} de {t}'},
  'Cada estrela ganha jogando vale 1 ponto. {p} de {m}.': {
    'en': 'Each star earned by playing is worth 1 point. {p} of {m}.',
    'es': 'Cada estrella ganada jugando vale 1 punto. {p} de {m}.',
  },
  'Liberar a trilha premium: {preco}': {
    'en': 'Unlock the premium track: {preco}',
    'es': 'Desbloquear la ruta premium: {preco}',
  },
  'premium': {'en': 'premium', 'es': 'premium'},
  'grátis': {'en': 'free', 'es': 'gratis'},
  'já pego': {'en': 'collected', 'es': 'ya recogido'},
  'Toque para pegar': {'en': 'Tap to collect', 'es': 'Toca para recoger'},
  'bloqueado': {'en': 'locked', 'es': 'bloqueado'},
  'Nível {n}, {trilha}: {premio}. {estado}': {
    'en': 'Level {n}, {trilha}: {premio}. {estado}',
    'es': 'Nivel {n}, {trilha}: {premio}. {estado}',
  },
  '{n} estrelas (você já tem {c})': {
    'en': '{n} stars (you already have {c})',
    'es': '{n} estrellas (ya tienes {c})',
  },
  '{n} martelo': {'en': '{n} hammer', 'es': '{n} martillo'},
  '{n} martelos': {'en': '{n} hammers', 'es': '{n} martillos'},
  '{n} pá': {'en': '{n} shovel', 'es': '{n} pala'},
  '{n} pás': {'en': '{n} shovels', 'es': '{n} palas'},
  '{n} redemoinho': {'en': '{n} whirlpool', 'es': '{n} remolino'},
  '{n} redemoinhos': {'en': '{n} whirlpools', 'es': '{n} remolinos'},
  '{n} estrela': {'en': '{n} star', 'es': '{n} estrella'},
  '{n} estrelas': {'en': '{n} stars', 'es': '{n} estrellas'},
  // Anúncios.
  'Anúncio com recompensa (teste)': {
    'en': 'Rewarded ad (test)',
    'es': 'Anuncio con recompensa (prueba)',
  },
  'Anúncio entre fases (teste)': {
    'en': 'Ad between levels (test)',
    'es': 'Anuncio entre niveles (prueba)',
  },
  'Nenhum vídeo disponível agora. Tente de novo daqui a pouco.': {
    'en': 'No video available right now. Try again in a moment.',
    'es': 'Ningún video disponible ahora. Inténtalo de nuevo en un momento.',
  },
  'Carregando vídeo': {'en': 'Loading video', 'es': 'Cargando video'},
  // Ajustes.
  'Tem certeza?': {'en': 'Are you sure?', 'es': '¿Estás seguro?'},
};
