import { useEffect, useState } from 'react';
import { api, useServerEvents } from '../api.js';

const TEMPLATES = [
  { label: 'Promo', title: 'Lunch deal 🚀', body: '20% off your next order — today only.' },
  { label: 'Order ready', title: 'Your order is on its way 🛵', body: 'Driver will arrive in ~15 minutes.' },
  { label: 'New restaurant', title: 'Fresh on Grab 🍕', body: 'A new spot just joined your area.' }
];

export default function Notifications({ notify }) {
  const [history, setHistory] = useState([]);
  const [draft, setDraft] = useState({ title: '', body: '', target: 'all', imageUrl: '' });
  const [sending, setSending] = useState(false);

  async function reload() {
    try {
      setHistory(await api.listNotifications());
    } catch (e) {
      notify(e.message, 'error');
    }
  }

  useEffect(() => { reload(); }, []);

  useServerEvents(({ name, payload }) => {
    if (name === 'notification.sent') {
      setHistory((h) => [payload.notification, ...h.filter((n) => n.id !== payload.notification.id)]);
    }
  });

  const send = async () => {
    if (!draft.title.trim() || !draft.body.trim()) {
      notify('Title and body are required', 'error');
      return;
    }
    setSending(true);
    try {
      await api.sendNotification({
        title: draft.title.trim(),
        body: draft.body.trim(),
        target: draft.target,
        imageUrl: draft.imageUrl?.trim() || null
      });
      setDraft({ title: '', body: '', target: 'all', imageUrl: '' });
      notify('Notification broadcast');
    } catch (e) {
      notify(e.message, 'error');
    } finally {
      setSending(false);
    }
  };

  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">Push notifications</h1>
          <p className="page-subtitle">Compose and broadcast a notification. Connected clients receive it instantly via SSE.</p>
        </div>
      </div>

      <div className="editor-grid">
        <div className="card">
          <h3 className="section-title">Compose</h3>

          <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8, marginBottom: 14 }}>
            {TEMPLATES.map((t) => (
              <button
                key={t.label}
                className="btn"
                onClick={() => setDraft((d) => ({ ...d, title: t.title, body: t.body }))}
              >
                Use “{t.label}”
              </button>
            ))}
          </div>

          <div className="field">
            <label className="field-label">Title</label>
            <input
              className="input"
              value={draft.title}
              onChange={(e) => setDraft({ ...draft, title: e.target.value })}
              maxLength={80}
              placeholder="Lunch deal 🚀"
            />
          </div>

          <div className="spacer-12" />

          <div className="field">
            <label className="field-label">Body</label>
            <textarea
              className="textarea"
              value={draft.body}
              onChange={(e) => setDraft({ ...draft, body: e.target.value })}
              maxLength={240}
              placeholder="20% off your next order — today only."
            />
            <div className="muted" style={{ fontSize: 11, textAlign: 'right' }}>{draft.body.length} / 240</div>
          </div>

          <div className="grid-2">
            <div className="field">
              <label className="field-label">Audience</label>
              <select className="select" value={draft.target} onChange={(e) => setDraft({ ...draft, target: e.target.value })}>
                <option value="all">All users</option>
                <option value="active">Recent active</option>
                <option value="dormant">Dormant 30+ days</option>
              </select>
            </div>
            <div className="field">
              <label className="field-label">Image URL (optional)</label>
              <input
                className="input"
                value={draft.imageUrl}
                onChange={(e) => setDraft({ ...draft, imageUrl: e.target.value })}
                placeholder="https://…"
              />
            </div>
          </div>

          <div className="right" style={{ marginTop: 18 }}>
            <button className="btn primary" onClick={send} disabled={sending}>
              {sending ? 'Broadcasting…' : 'Send to ' + draft.target}
            </button>
          </div>
        </div>

        <div className="card">
          <h3 className="section-title">Phone preview</h3>
          <div
            style={{
              background: '#0F172A',
              padding: 18,
              borderRadius: 28,
              boxShadow: 'inset 0 0 0 1px rgba(255,255,255,0.08), 0 8px 24px rgba(0,0,0,0.18)'
            }}
          >
            <div
              style={{
                background: 'rgba(28, 28, 30, 0.94)',
                color: 'white',
                padding: 12,
                borderRadius: 18,
                fontSize: 13,
                lineHeight: 1.35
              }}
            >
              <div style={{ display: 'flex', alignItems: 'center', gap: 8, marginBottom: 6 }}>
                <div style={{ width: 22, height: 22, borderRadius: 6, background: 'var(--accent-green)', display: 'grid', placeItems: 'center', color: 'var(--dark-green)', fontWeight: 900, fontSize: 12 }}>G</div>
                <div style={{ fontWeight: 700, fontSize: 12 }}>GRAB</div>
                <div style={{ marginLeft: 'auto', fontSize: 11, opacity: 0.6 }}>now</div>
              </div>
              <div style={{ fontWeight: 700 }}>{draft.title || 'Notification title'}</div>
              <div style={{ opacity: 0.92, marginTop: 2 }}>{draft.body || 'Body preview shows here as you type.'}</div>
            </div>
          </div>
        </div>
      </div>

      <div className="spacer-12" />

      <div className="card">
        <h3 className="section-title">History · last 50</h3>
        {history.length === 0 ? (
          <div className="empty">Nothing sent yet.</div>
        ) : (
          history.map((n) => (
            <div className="event-row" key={n.id}>
              <span className="event-name">{n.target}</span>
              <div>
                <div style={{ fontWeight: 700 }}>{n.title}</div>
                <div className="muted">{n.body}</div>
              </div>
              <div className="event-time">{formatTime(n.sentAt)}</div>
            </div>
          ))
        )}
      </div>
    </>
  );
}

function formatTime(unixSec) {
  const d = new Date(unixSec * 1000);
  return d.toLocaleString();
}
