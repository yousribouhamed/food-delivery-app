import { useEffect, useState } from 'react';
import { api, useServerEvents } from '../api.js';
import RestaurantEditor from './RestaurantEditor.jsx';

export default function Restaurants({ notify }) {
  const [restaurants, setRestaurants] = useState([]);
  const [loading, setLoading] = useState(true);
  const [editing, setEditing] = useState(null); // restaurant object, or 'new'

  async function reload() {
    try {
      setRestaurants(await api.listRestaurants());
    } catch (e) {
      notify(e.message, 'error');
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => { reload(); }, []);

  // Live updates from any other client (or our own writes).
  useServerEvents(({ name, payload }) => {
    if (name === 'restaurant.created') {
      setRestaurants((rs) => upsert(rs, payload.restaurant));
    } else if (name === 'restaurant.updated') {
      setRestaurants((rs) => upsert(rs, payload.restaurant));
    } else if (name === 'restaurant.deleted') {
      setRestaurants((rs) => rs.filter((r) => r.id !== payload.id));
    }
  });

  const openNew = () => setEditing({ __new: true });
  const open = (restaurant) => setEditing(restaurant);
  const close = () => setEditing(null);

  return (
    <>
      <div className="page-header">
        <div>
          <h1 className="page-title">Restaurants</h1>
          <p className="page-subtitle">Manage cover, logo, opening hours, and menu items for every restaurant.</p>
        </div>
        <button className="btn primary" onClick={openNew}>+ Add restaurant</button>
      </div>

      {loading ? (
        <div className="card empty">Loading…</div>
      ) : restaurants.length === 0 ? (
        <div className="card empty">
          <h3>No restaurants yet</h3>
          Add your first one to seed the iOS app.
        </div>
      ) : (
        <div className="restaurant-grid">
          {restaurants.map((r) => (
            <RestaurantCard key={r.id} restaurant={r} onOpen={() => open(r)} onDeleted={() => reload()} notify={notify} />
          ))}
        </div>
      )}

      {editing && (
        <RestaurantEditor
          initial={editing.__new ? null : editing}
          onClose={close}
          onSaved={(updated) => {
            setRestaurants((rs) => upsert(rs, updated));
            close();
            notify(editing.__new ? 'Restaurant created' : 'Restaurant updated');
          }}
          notify={notify}
        />
      )}
    </>
  );
}

function upsert(list, restaurant) {
  const idx = list.findIndex((r) => r.id === restaurant.id);
  if (idx === -1) return [restaurant, ...list];
  const next = list.slice();
  next[idx] = restaurant;
  return next;
}

function RestaurantCard({ restaurant, onOpen, onDeleted, notify }) {
  const onDelete = async (e) => {
    e.stopPropagation();
    if (!confirm(`Delete "${restaurant.name}"? This also removes its menu.`)) return;
    try {
      await api.deleteRestaurant(restaurant.id);
      onDeleted();
      notify('Restaurant deleted');
    } catch (err) {
      notify(err.message, 'error');
    }
  };

  const cover = restaurant.coverUrl
    ? { backgroundImage: `url(${restaurant.coverUrl})` }
    : { background: 'linear-gradient(135deg, #C4F5A6, #58E500)' };

  return (
    <article className="restaurant-card">
      <div className="restaurant-cover" style={cover} onClick={onOpen} role="button" tabIndex={0}>
        <span className={`status-pill ${restaurant.isOpen ? '' : 'closed'}`}>
          {restaurant.isOpen ? '● Open now' : '● Closed'}
        </span>
      </div>
      <div className="restaurant-card-body" onClick={onOpen} role="button" tabIndex={0}>
        <div className="restaurant-card-title">{restaurant.name}</div>
        <div className="restaurant-card-meta">
          <span>⭐ {restaurant.rating.toFixed(1)} ({restaurant.reviewCount})</span>
          <span>·</span>
          <span>{restaurant.etaMin} min</span>
          <span>·</span>
          <span>{restaurant.openTime} – {restaurant.closeTime}</span>
        </div>
        {restaurant.nameAr && <div className="muted" style={{ fontSize: 12 }}>{restaurant.nameAr}</div>}
      </div>
      <div className="restaurant-card-actions">
        <button className="btn" onClick={onOpen}>Edit</button>
        <button className="btn danger" onClick={onDelete}>Delete</button>
      </div>
    </article>
  );
}
