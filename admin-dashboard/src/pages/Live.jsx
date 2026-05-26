export default function Live({ eventLog, clients, status }) {
  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">Live activity</h1>
          <p className="page-subtitle">
            Every write to the backend fans out over Server-Sent Events. Open multiple browser tabs (or the iOS app, once wired) to watch them sync.
          </p>
        </div>
      </div>

      <div className="card">
        <h3 className="section-title">Stream status</h3>
        <div style={{ display: 'flex', gap: 18, alignItems: 'center' }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
            <span className={`status-dot ${status}`}></span>
            <div>
              <div style={{ fontWeight: 800 }}>
                {status === 'connected' ? 'Connected' : status === 'connecting' ? 'Connecting…' : 'Offline'}
              </div>
              <div className="muted" style={{ fontSize: 12 }}>{status === 'connected' ? 'Listening to /api/events' : 'Reconnect attempts run automatically.'}</div>
            </div>
          </div>

          <div style={{ height: 36, width: 1, background: 'var(--border)' }} />

          <div>
            <div style={{ fontWeight: 800 }}>{clients} client{clients === 1 ? '' : 's'}</div>
            <div className="muted" style={{ fontSize: 12 }}>Total SSE subscribers right now.</div>
          </div>
        </div>
      </div>

      <div className="card">
        <h3 className="section-title">Recent events · last 200</h3>
        {eventLog.length === 0 ? (
          <div className="empty">
            <h3>Nothing yet</h3>
            Create a restaurant or send a notification to see events stream in.
          </div>
        ) : (
          eventLog.map((entry, idx) => (
            <div className="event-row" key={`${entry.ts}-${idx}`}>
              <span className="event-name">{entry.name}</span>
              <div className="event-payload">{JSON.stringify(entry.payload)}</div>
              <div className="event-time">{formatTime(entry.ts)}</div>
            </div>
          ))
        )}
      </div>
    </>
  );
}

function formatTime(ms) {
  const d = new Date(ms);
  return d.toLocaleTimeString(undefined, { hour12: false }) + '.' + String(d.getMilliseconds()).padStart(3, '0');
}
