/// Server-Sent Events broadcaster. Each connected client gets a long-lived
/// response stream; `broadcast` fans out a JSON event to all of them.
/// Used by the dashboard's Live page and (eventually) by the iOS app.

const clients = new Set();

export function sseHandler(req, res) {
  res.writeHead(200, {
    'Content-Type': 'text/event-stream',
    'Cache-Control': 'no-cache, no-transform',
    'Connection': 'keep-alive',
    'X-Accel-Buffering': 'no'
  });
  res.write(`retry: 5000\n\n`);
  res.write(`event: hello\ndata: ${JSON.stringify({ ts: Date.now(), clients: clients.size + 1 })}\n\n`);

  const client = { res, ip: req.ip, connectedAt: Date.now() };
  clients.add(client);

  const ping = setInterval(() => {
    try { res.write(`: ping\n\n`); } catch {}
  }, 25_000);

  req.on('close', () => {
    clearInterval(ping);
    clients.delete(client);
    broadcast('presence', { clients: clients.size });
  });

  broadcast('presence', { clients: clients.size });
}

export function broadcast(event, payload) {
  const data = `event: ${event}\ndata: ${JSON.stringify({ ...payload, ts: Date.now() })}\n\n`;
  for (const c of clients) {
    try { c.res.write(data); } catch {}
  }
}

export function clientCount() {
  return clients.size;
}
