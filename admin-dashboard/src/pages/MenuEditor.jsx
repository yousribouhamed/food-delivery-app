import { useEffect, useState } from 'react';
import { api } from '../api.js';

export default function MenuEditor({ restaurantId, notify }) {
  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [draft, setDraft] = useState(emptyDraft);

  async function reload() {
    try {
      setItems(await api.listMenu(restaurantId));
    } catch (e) {
      notify(e.message, 'error');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => { reload(); }, [restaurantId]);

  const update = (item, patch) => async () => {
    try {
      const updated = await api.updateMenuItem(item.id, patch);
      setItems((xs) => xs.map((x) => (x.id === updated.id ? updated : x)));
    } catch (e) {
      notify(e.message, 'error');
    }
  };

  const remove = (item) => async () => {
    if (!confirm(`Delete "${item.name}"?`)) return;
    try {
      await api.deleteMenuItem(item.id);
      setItems((xs) => xs.filter((x) => x.id !== item.id));
      notify('Menu item deleted');
    } catch (e) {
      notify(e.message, 'error');
    }
  };

  const addItem = async () => {
    if (!draft.name.trim()) {
      notify('Menu items need a name', 'error');
      return;
    }
    try {
      const created = await api.createMenuItem(restaurantId, {
        name: draft.name.trim(),
        name_ar: draft.nameAr?.trim() || null,
        description: draft.description?.trim() || null,
        price: Number(draft.price) || 0,
        image_url: draft.imageUrl?.trim() || null,
        is_available: 1,
        sort_order: items.length
      });
      setItems((xs) => [...xs, created]);
      setDraft(emptyDraft());
      notify('Menu item added');
    } catch (e) {
      notify(e.message, 'error');
    }
  };

  return (
    <div className="card">
      <h3 className="section-title">Menu</h3>

      {loading ? (
        <div className="empty">Loading menu…</div>
      ) : items.length === 0 ? (
        <div className="empty">
          <h3>No menu items yet</h3>
          Add the first dish below.
        </div>
      ) : (
        <div>
          {items.map((item) => (
            <div className="menu-item" key={item.id}>
              <div className="menu-item-thumb" style={item.imageUrl ? { backgroundImage: `url(${item.imageUrl})` } : null}>
                {!item.imageUrl && (item.name?.[0] ?? '?').toUpperCase()}
              </div>
              <div className="menu-item-body">
                <div className="menu-item-name">{item.name}</div>
                {item.description && <div className="menu-item-desc">{item.description}</div>}
              </div>
              <div className="menu-item-price">{item.price} DA</div>
              <div style={{ display: 'flex', gap: 8, alignItems: 'center' }}>
                <input
                  type="checkbox"
                  className="toggle"
                  checked={item.isAvailable}
                  onChange={update(item, { is_available: !item.isAvailable })}
                  title={item.isAvailable ? 'Available' : 'Hidden'}
                />
                <button className="btn danger" onClick={remove(item)}>✕</button>
              </div>
            </div>
          ))}
        </div>
      )}

      <div style={{ height: 16 }} />
      <div style={{ border: '1px dashed var(--border-strong)', borderRadius: 14, padding: 14 }}>
        <div style={{ fontWeight: 800, marginBottom: 10, fontSize: 13 }}>Add menu item</div>
        <div className="grid-2">
          <div className="field">
            <label className="field-label">Name</label>
            <input className="input" value={draft.name} onChange={(e) => setDraft({ ...draft, name: e.target.value })} placeholder="Margherita Pizza" />
          </div>
          <div className="field">
            <label className="field-label">Arabic name</label>
            <input className="input" value={draft.nameAr} onChange={(e) => setDraft({ ...draft, nameAr: e.target.value })} placeholder="بيتزا مارغريتا" />
          </div>
        </div>

        <div className="spacer-12" />

        <div className="field">
          <label className="field-label">Description</label>
          <input className="input" value={draft.description} onChange={(e) => setDraft({ ...draft, description: e.target.value })} placeholder="Tomato, mozzarella, basil" />
        </div>

        <div className="spacer-12" />

        <div className="grid-2">
          <div className="field">
            <label className="field-label">Price (DA)</label>
            <input className="input" type="number" min="0" step="50" value={draft.price} onChange={(e) => setDraft({ ...draft, price: e.target.value })} />
          </div>
          <div className="field">
            <label className="field-label">Image URL</label>
            <input className="input" value={draft.imageUrl} onChange={(e) => setDraft({ ...draft, imageUrl: e.target.value })} placeholder="https://…" />
          </div>
        </div>

        <div style={{ display: 'flex', justifyContent: 'flex-end', marginTop: 12 }}>
          <button className="btn primary" onClick={addItem}>+ Add item</button>
        </div>
      </div>
    </div>
  );
}

function emptyDraft() {
  return { name: '', nameAr: '', description: '', price: 0, imageUrl: '' };
}
