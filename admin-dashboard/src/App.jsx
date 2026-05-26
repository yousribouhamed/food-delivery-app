import { useEffect, useMemo, useState } from 'react';
import { useServerEvents } from './api.js';
import Restaurants from './pages/Restaurants.jsx';
import Notifications from './pages/Notifications.jsx';
import Settings from './pages/Settings.jsx';
import Live from './pages/Live.jsx';

const PAGES = [
  { id: 'restaurants',   label: 'Restaurants',   icon: '🍽️' },
  { id: 'notifications', label: 'Notifications', icon: '🔔' },
  { id: 'settings',      label: 'Settings',      icon: '⚙️' },
  { id: 'live',          label: 'Live activity', icon: '📡' }
];

export default function App() {
  const [page, setPage] = useState(() => {
    const hash = window.location.hash.replace('#', '');
    return PAGES.find((p) => p.id === hash) ? hash : 'restaurants';
  });
  const [toast, setToast] = useState(null);
  const [eventLog, setEventLog] = useState([]);
  const [clients, setClients] = useState(0);

  // Maintain a global event log so the Live page can show a recent history
  // even if the user only just opened it.
  const sseStatus = useServerEvents(({ name, payload }) => {
    if (name === 'presence' || name === 'hello') {
      if (typeof payload.clients === 'number') setClients(payload.clients);
    }
    if (name === 'hello') return; // don't pollute the log with handshakes
    setEventLog((log) => [{ name, payload, ts: payload.ts ?? Date.now() }, ...log].slice(0, 200));
  });

  useEffect(() => {
    window.location.hash = page;
  }, [page]);

  const notify = (message, kind = 'success') => {
    setToast({ message, kind, key: Date.now() });
    setTimeout(() => setToast((t) => (t && t.key === toast?.key ? null : t)), 3200);
  };

  const sharedProps = { notify };

  const body = useMemo(() => {
    switch (page) {
      case 'restaurants':   return <Restaurants {...sharedProps} eventLog={eventLog} />;
      case 'notifications': return <Notifications {...sharedProps} />;
      case 'settings':      return <Settings {...sharedProps} />;
      case 'live':          return <Live eventLog={eventLog} clients={clients} status={sseStatus} />;
      default:              return null;
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [page, eventLog, clients, sseStatus]);

  return (
    <div className="shell">
      <aside className="sidebar">
        <div className="sidebar-brand">
          <div className="sidebar-brand-mark">G</div>
          <div className="sidebar-brand-text">
            Grab Admin
            <small>Food delivery control room</small>
          </div>
        </div>

        {PAGES.map((p) => (
          <button
            key={p.id}
            className={`sidebar-nav-item ${page === p.id ? 'active' : ''}`}
            onClick={() => setPage(p.id)}
          >
            <span className="icon">{p.icon}</span>
            {p.label}
          </button>
        ))}

        <div className="sidebar-footer">
          <span className={`status-dot ${sseStatus}`}></span>
          <div>
            <div style={{ fontWeight: 700, color: 'var(--text)' }}>
              {sseStatus === 'connected' ? 'Live' : sseStatus === 'connecting' ? 'Connecting…' : 'Offline'}
            </div>
            <div>{clients} client{clients === 1 ? '' : 's'} watching</div>
          </div>
        </div>
      </aside>

      <main className="main">{body}</main>

      {toast && (
        <div className={`toast ${toast.kind}`} key={toast.key}>
          {toast.kind === 'success' ? '✓' : '⚠'} {toast.message}
        </div>
      )}
    </div>
  );
}
