import { useEffect, useState } from 'react';
import { api } from '../api.js';

const DEMO_USER = 'admin-preview';

export default function Settings({ notify }) {
  const [userId, setUserId] = useState(DEMO_USER);
  const [settings, setSettings] = useState(null);
  const [saving, setSaving] = useState(false);

  async function load(id) {
    try {
      setSettings(await api.getSettings(id));
    } catch (e) {
      notify(e.message, 'error');
    }
  }

  useEffect(() => { load(userId); }, [userId]);

  const update = (patch) => async () => {
    setSaving(true);
    try {
      const updated = await api.updateSettings(userId, patch);
      setSettings(updated);
      notify('Settings saved');
    } catch (e) {
      notify(e.message, 'error');
    } finally {
      setSaving(false);
    }
  };

  if (!settings) {
    return (
      <>
        <div className="page-header">
          <div>
            <h1 className="page-title">Settings</h1>
            <p className="page-subtitle">Per-user app settings stored on the backend.</p>
          </div>
        </div>
        <div className="card empty">Loading…</div>
      </>
    );
  }

  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">Settings</h1>
          <p className="page-subtitle">Per-user app settings stored on the backend. The iOS app can pull these from <code>/api/settings/:userId</code>.</p>
        </div>
      </div>

      <div className="card">
        <h3 className="section-title">User</h3>
        <div className="field">
          <label className="field-label">User id</label>
          <input
            className="input"
            value={userId}
            onChange={(e) => setUserId(e.target.value)}
            onBlur={() => load(userId)}
            placeholder="phone-number-or-uuid"
          />
          <div className="muted" style={{ fontSize: 12 }}>
            Changing this loads (and creates, if needed) a settings row for another user.
          </div>
        </div>
      </div>

      <div className="card">
        <h3 className="section-title">Language</h3>
        <div style={{ display: 'flex', gap: 8 }}>
          {['ar', 'en'].map((lang) => (
            <button
              key={lang}
              className={`btn ${settings.language === lang ? 'primary' : ''}`}
              onClick={update({ language: lang })}
              disabled={saving}
            >
              {lang === 'ar' ? '🇩🇿 العربية' : '🇬🇧 English'}
            </button>
          ))}
        </div>
      </div>

      <div className="card">
        <h3 className="section-title">Notifications</h3>
        <ToggleRow
          label="Order notifications"
          description="Live status updates for the user's active order."
          checked={settings.orderNotifications}
          onChange={() => update({ order_notifications: !settings.orderNotifications })()}
        />
        <div className="spacer-12" />
        <ToggleRow
          label="Promotional offers"
          description="Promo pushes and sale alerts."
          checked={settings.promoNotifications}
          onChange={() => update({ promo_notifications: !settings.promoNotifications })()}
        />
      </div>

      <div className="card">
        <h3 className="section-title">Appearance</h3>
        <div style={{ display: 'flex', gap: 8 }}>
          {['auto', 'light', 'dark'].map((m) => (
            <button
              key={m}
              className={`btn ${settings.appearance === m ? 'primary' : ''}`}
              onClick={update({ appearance: m })}
              disabled={saving}
            >
              {m[0].toUpperCase() + m.slice(1)}
            </button>
          ))}
        </div>
      </div>

      <div className="muted" style={{ marginTop: 12, fontSize: 12 }}>
        Last saved · {settings.updatedAt ? new Date(settings.updatedAt * 1000).toLocaleString() : '—'}
      </div>
    </>
  );
}

function ToggleRow({ label, description, checked, onChange }) {
  return (
    <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 16 }}>
      <div>
        <div style={{ fontWeight: 800 }}>{label}</div>
        <div className="muted" style={{ fontSize: 12 }}>{description}</div>
      </div>
      <input type="checkbox" className="toggle" checked={checked} onChange={onChange} />
    </div>
  );
}
