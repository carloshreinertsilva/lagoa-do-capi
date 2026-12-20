import 'abrir_link_nativo.dart'
    if (dart.library.js_interop) 'abrir_link_web.dart'
    as plataforma;

/// Tenta abrir [url] fora do jogo. Devolve false se não conseguir, e quem
/// chamou oferece o endereço de outro jeito.
Future<bool> abrirLink(String url) => plataforma.abrir(url);
