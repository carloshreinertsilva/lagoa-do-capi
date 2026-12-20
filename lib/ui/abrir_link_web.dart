import 'package:web/web.dart' as web;

Future<bool> abrir(String url) async {
  web.window.open(url, '_blank');
  return true;
}
