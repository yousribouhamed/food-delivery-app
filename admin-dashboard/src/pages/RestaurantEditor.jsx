import { useEffect, useState } from 'react';
import { api } from '../api.js';
import MenuEditor from './MenuEditor.jsx';

const EMPTY = {
  name: '',
  nameAr: '',
  logoUrl: '',
  coverUrl: '',
  rating: 4.5,
  reviewCount: 100,
  deliveryFee: 250,
  distanceKm: 1.4,
  etaMin: 25,
  isOpen: true,
  openTime: '09:00',
  closeTime: '23:00'
};

export default function RestaurantEditor({ initial, onClose, onSaved, notify }) {
  const [draft, setDraft] = useState(() => ({ ...EMPTY, ...(initial ?? {}) }));
  const [saving, setSaving] = useState(false);
  const isNew = !initial;

  // Lock background scroll while the editor is open.
  useEffect(() => {
    const prev = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => { document.body.style.overflow = prev; };
  }, []);

  const set = (key) => (e) => {
    const value = e.target.type === 'checkbox' ? e.target.checked : e.target.value;
    setDraft((d) => ({ ...d, [key]: value }));
  };

  const save = async () => {
    setSaving(true);
    try {
      const payload = toApi(draft);
      const saved = isNew
        ? await api.createRestaurant(payload)
        : await api.updateRestaurant(initial.id, payload);
      onSaved(saved);
    } catch (e) {
      notify(e.message, 'error');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div
      style={overlayStyle}
      onClick={(e) => { if (e.target === e.currentTarget) onClose(); }}
    >
      <div style={panelStyle}>
        <header style={headerStyle}>
          <div>
            <h2 style={{ margin: 0, fontSize: 20, fontWeight: 800 }}>
              {isNew ? 'New restaurant' : draft.name || 'Untitled'}
            </h2>
            <p className="muted" style={{ margin: '4px 0 0', fontSize: 13 }}>
              {isNew ? 'Set up the storefront. Menu can be added after the first save.' : 'Edit storefront details and menu items.'}
            </p>
          </div>
          <button className="btn ghost" onClick={onClose}>✕</button>
        </header>

        <div className="editor-grid">
          <div className="card">
            <h3 className="section-title">Storefront</h3>

            <div className="grid-2">
              <div className="field">
                <label className="field-label">Name (English)</label>
                <input className="input" value={draft.name} onChange={set('name')} placeholder="e.g. Pasta House" />
              </div>
              <div className="field">
                <label className="field-label">Name (Arabic)</label>
                <input className="input" value={draft.nameAr ?? ''} onChange={set('nameAr')} placeholder="بيت الباستا" />
              </div>
            </div>

            <div className="spacer-12" />

            <div className="grid-2">
              <div className="field">
                <label className="field-label">Logo URL</label>
                <input className="input" value={draft.logoUrl ?? ''} onChange={set('logoUrl')} placeholder="https://…" />
              </div>
              <div className="field">
                <label className="field-label">Cover URL</label>
                <input className="input" value={draft.coverUrl ?? ''} onChange={set('coverUrl')} placeholder="https://…" />
              </div>
            </div>

            <div className="spacer-12" />

            <div className="grid-2">
              <div className="field">
                <label className="field-label">Opens</label>
                <input className="input" type="time" value={draft.openTime} onChange={set('openTime')} />
              </div>
              <div className="field">
                <label className="field-label">Closes</label>
                <input className="input" type="time" value={draft.closeTime} onChange={set('closeTime')} />
              </div>
            </div>

            <div className="spacer-12" />

            <div className="grid-2">
              <div className="field">
                <label className="field-label">Delivery fee (DA)</label>
                <input className="input" type="number" min="0" step="50" value={draft.deliveryFee} onChange={set('deliveryFee')} />
              </div>
              <div className="field">
                <label className="field-label">ETA (minutes)</label>
                <input className="input" type="number" min="0" step="5" value={draft.etaMin} onChange={set('etaMin')} />
              </div>
            </div>

            <div className="spacer-12" />

            <div className="grid-2">
              <div className="field">
                <label className="field-label">Rating</label>
                <input className="input" type="number" min="0" max="5" step="0.1" value={draft.rating} onChange={set('rating')} />
              </div>
              <div className="field">
                <label className="field-label">Review count</label>
                <input className="input" type="number" min="0" value={draft.reviewCount} onChange={set('reviewCount')} />
              </div>
            </div>

            <div className="spacer-12" />

            <div className="field" style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' }}>
              <div>
                <div style={{ fontWeight: 800 }}>Open right now</div>
                <div className="muted" style={{ fontSize: 12 }}>Override the schedule and force-close the restaurant.</div>
              </div>
              <input type="checkbox" className="toggle" checked={!!draft.isOpen} onChange={set('isOpen')} />
            </div>
          </div>

          <div className="card">
            <h3 className="section-title">Preview</h3>
            <div
              style={{
                aspectRatio: '16/9',
                borderRadius: 14,
                background: draft.coverUrl
                  ? `url(${draft.coverUrl}) center/cover no-repeat`
                  : 'linear-gradient(135deg, #C4F5A6, #58E500)',
                marginBottom: 12,
                position: 'relative'
              }}
            >
              <span className={`status-pill ${draft.isOpen ? '' : 'closed'}`} style={{ position: 'absolute', top: 10, left: 10 }}>
                {draft.isOpen ? '● Open now' : '● Closed'}
              </span>
            </div>
            <div style={{ fontWeight: 800, fontSize: 15 }}>{draft.name || '—'}</div>
            <div className="muted" style={{ fontSize: 12, marginTop: 4 }}>
              ⭐ {Number(draft.rating).toFixed(1)} ({draft.reviewCount}) · {draft.etaMin} min · {draft.openTime}–{draft.closeTime}
            </div>
          </div>
        </div>

        {!isNew && (
          <>
            <div style={{ height: 20 }} />
            <MenuEditor restaurantId={initial.id} notify={notify} />
          </>
        )}

        <footer style={footerStyle}>
          <button className="btn" onClick={onClose} disabled={saving}>Cancel</button>
          <button className="btn primary" onClick={save} disabled={saving || !draft.name.trim()}>
            {saving ? 'Saving…' : isNew ? 'Create restaurant' : 'Save changes'}
          </button>
        </footer>
      </div>
    </div>
  );
}

function toApi(draft) {
  return {
    name: draft.name.trim(),
    name_ar: draft.nameAr?.trim() || null,
    logo_url: draft.logoUrl?.trim() || null,
    cover_url: draft.coverUrl?.trim() || null,
    rating: Number(draft.rating) || 0,
    review_count: Number(draft.reviewCount) || 0,
    delivery_fee: Number(draft.deliveryFee) || 0,
    distance_km: Number(draft.distanceKm) || 0,
    eta_min: Number(draft.etaMin) || 0,
    is_open: draft.isOpen ? 1 : 0,
    open_time: draft.openTime,
    close_time: draft.closeTime
  };
}

const overlayStyle = {
  position: 'fixed',
  inset: 0,
  background: 'rgba(15, 23, 42, 0.45)',
  zIndex: 100,
  display: 'flex',
  alignItems: 'flex-start',
  justifyContent: 'center',
  padding: '40px 24px',
  overflowY: 'auto'
};

const panelStyle = {
  background: 'var(--bg)',
  borderRadius: 22,
  width: '100%',
  maxWidth: 1080,
  padding: 24,
  boxShadow: '0 30px 80px rgba(0, 0, 0, 0.24)'
};

const headerStyle = {
  display: 'flex',
  alignItems: 'flex-start',
  justifyContent: 'space-between',
  gap: 12,
  marginBottom: 20
};

const footerStyle = {
  display: 'flex',
  justifyContent: 'flex-end',
  gap: 8,
  marginTop: 24,
  paddingTop: 16,
  borderTop: '1px solid var(--border)'
};
