// Serve a página de render e grava em art/frutas/ os PNGs que ela envia.
//   node tool/arte/servir.js    e abra http://127.0.0.1:18791/
const http = require('http'), fs = require('fs'), path = require('path');
const saida = path.join(__dirname, '..', '..', 'art', 'frutas');
fs.mkdirSync(saida, { recursive: true });

http.createServer((q, s) => {
  const u = new URL(q.url, 'http://x');
  if (q.method === 'POST' && u.pathname === '/salvar') {
    const nome = (u.searchParams.get('n') || '').replace(/[^a-z0-9_]/g, '');
    let corpo = '';
    q.on('data', d => { corpo += d; });
    q.on('end', () => {
      fs.writeFileSync(path.join(saida, nome + '.png'), Buffer.from(corpo.split(',')[1], 'base64'));
      s.writeHead(200); s.end('ok');
    });
    return;
  }
  fs.readFile(path.join(__dirname, 'frutas3d.html'), (e, d) => {
    if (e) { s.writeHead(404); return s.end(); }
    s.writeHead(200, { 'content-type': 'text/html; charset=utf-8', 'cache-control': 'no-store' });
    s.end(d);
  });
}).listen(18791, '127.0.0.1');
