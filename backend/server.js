import express from 'express';
import cors from 'cors';
import morgan from 'morgan';
import { randomUUID } from 'crypto';
import { db } from './db.js';
import { sseHandler, broadcast, clientCount } from './sse.js';

const app = express();
app.use(cors());
app.use(express.json({ limit: '2mb' }));
app.use(morgan('dev'));

// MARK: Health
app.get('/api/health', (req, res) => {
  res.json({ ok: true, clients: clientCount(), ts: Date.now() });
});

// MARK: Restaurants

app.get('/api/restaurants', (req, res) => {
  const rows = db.prepare(`SELECT * FROM restaurants ORDER BY created_at DESC`).all();
  res.json(rows.map(rowToRestaurant));
});

app.get('/api/restaurants/:id', (req, res) => {
  const row = db.prepare(`SELECT * FROM restaurants WHERE id = ?`).get(req.params.id);
  if (!row) return res.status(404).json({ error: 'not_found' });
  const items = db
    .prepare(`SELECT * FROM menu_items WHERE restaurant_id = ? ORDER BY sort_order ASC, created_at ASC`)
    .all(row.id);
  res.json({ ...rowToRestaurant(row), menu: items.map(rowToMenuItem) });
});

app.post('/api/restaurants', (req, res) => {
  const id = randomUUID();
  const r = { id, ...defaultRestaurant(), ...sanitizeRestaurant(req.body) };
  db.prepare(`
    INSERT INTO restaurants
      (id, name, name_ar, logo_url, cover_url, rating, review_count, delivery_fee, distance_km, eta_min, is_open, open_time, close_time)
    VALUES (@id, @name, @name_ar, @logo_url, @cover_url, @rating, @review_count, @delivery_fee, @distance_km, @eta_min, @is_open, @open_time, @close_time)
  `).run(r);
  const row = db.prepare(`SELECT * FROM restaurants WHERE id = ?`).get(id);
  const restaurant = rowToRestaurant(row);
  broadcast('restaurant.created', { restaurant });
  res.status(201).json(restaurant);
});

app.put('/api/restaurants/:id', (req, res) => {
  const existing = db.prepare(`SELECT * FROM restaurants WHERE id = ?`).get(req.params.id);
  if (!existing) return res.status(404).json({ error: 'not_found' });
  const merged = { ...rowToRestaurant(existing), ...sanitizeRestaurant(req.body) };
  db.prepare(`
    UPDATE restaurants SET
      name=@name, name_ar=@name_ar, logo_url=@logo_url, cover_url=@cover_url,
      rating=@rating, review_count=@review_count, delivery_fee=@delivery_fee,
      distance_km=@distance_km, eta_min=@eta_min, is_open=@is_open,
      open_time=@open_time, close_time=@close_time,
      updated_at=strftime('%s','now')
    WHERE id=@id
  `).run({ id: req.params.id, ...merged, is_open: merged.is_open ? 1 : 0 });
  const row = db.prepare(`SELECT * FROM restaurants WHERE id = ?`).get(req.params.id);
  const restaurant = rowToRestaurant(row);
  broadcast('restaurant.updated', { restaurant });
  res.json(restaurant);
});

app.delete('/api/restaurants/:id', (req, res) => {
  const info = db.prepare(`DELETE FROM restaurants WHERE id = ?`).run(req.params.id);
  if (!info.changes) return res.status(404).json({ error: 'not_found' });
  broadcast('restaurant.deleted', { id: req.params.id });
  res.status(204).end();
});

// MARK: Menu items

app.get('/api/restaurants/:id/menu', (req, res) => {
  const items = db
    .prepare(`SELECT * FROM menu_items WHERE restaurant_id = ? ORDER BY sort_order ASC, created_at ASC`)
    .all(req.params.id);
  res.json(items.map(rowToMenuItem));
});

app.post('/api/restaurants/:id/menu', (req, res) => {
  const restaurant = db.prepare(`SELECT id FROM restaurants WHERE id = ?`).get(req.params.id);
  if (!restaurant) return res.status(404).json({ error: 'restaurant_not_found' });
  const id = randomUUID();
  const item = { id, restaurant_id: req.params.id, ...defaultMenuItem(), ...sanitizeMenuItem(req.body) };
  db.prepare(`
    INSERT INTO menu_items (id, restaurant_id, name, name_ar, description, description_ar, price, image_url, is_available, sort_order)
    VALUES (@id, @restaurant_id, @name, @name_ar, @description, @description_ar, @price, @image_url, @is_available, @sort_order)
  `).run(item);
  const row = db.prepare(`SELECT * FROM menu_items WHERE id = ?`).get(id);
  const out = rowToMenuItem(row);
  broadcast('menu.created', { restaurantId: req.params.id, item: out });
  res.status(201).json(out);
});

app.put('/api/menu/:id', (req, res) => {
  const existing = db.prepare(`SELECT * FROM menu_items WHERE id = ?`).get(req.params.id);
  if (!existing) return res.status(404).json({ error: 'not_found' });
  const merged = { ...rowToMenuItem(existing), ...sanitizeMenuItem(req.body) };
  db.prepare(`
    UPDATE menu_items SET
      name=@name, name_ar=@name_ar, description=@description, description_ar=@description_ar,
      price=@price, image_url=@image_url, is_available=@is_available, sort_order=@sort_order,
      updated_at=strftime('%s','now')
    WHERE id=@id
  `).run({ id: req.params.id, ...merged, is_available: merged.is_available ? 1 : 0 });
  const row = db.prepare(`SELECT * FROM menu_items WHERE id = ?`).get(req.params.id);
  const out = rowToMenuItem(row);
  broadcast('menu.updated', { restaurantId: existing.restaurant_id, item: out });
  res.json(out);
});

app.delete('/api/menu/:id', (req, res) => {
  const existing = db.prepare(`SELECT restaurant_id FROM menu_items WHERE id = ?`).get(req.params.id);
  if (!existing) return res.status(404).json({ error: 'not_found' });
  db.prepare(`DELETE FROM menu_items WHERE id = ?`).run(req.params.id);
  broadcast('menu.deleted', { restaurantId: existing.restaurant_id, id: req.params.id });
  res.status(204).end();
});

// MARK: Settings (per user)

app.get('/api/settings/:userId', (req, res) => {
  let row = db.prepare(`SELECT * FROM user_settings WHERE user_id = ?`).get(req.params.userId);
  if (!row) {
    db.prepare(`INSERT INTO user_settings (user_id) VALUES (?)`).run(req.params.userId);
    row = db.prepare(`SELECT * FROM user_settings WHERE user_id = ?`).get(req.params.userId);
  }
  res.json(rowToSettings(row));
});

app.put('/api/settings/:userId', (req, res) => {
  const allowed = ['language', 'order_notifications', 'promo_notifications', 'appearance'];
  const incoming = sanitizeSettings(req.body);
  const fields = Object.keys(incoming).filter((k) => allowed.includes(k));
  if (!fields.length) return res.status(400).json({ error: 'no_valid_fields' });

  db.prepare(`INSERT OR IGNORE INTO user_settings (user_id) VALUES (?)`).run(req.params.userId);
  const setClause = fields.map((f) => `${f}=@${f}`).join(', ');
  db.prepare(`UPDATE user_settings SET ${setClause}, updated_at=strftime('%s','now') WHERE user_id=@user_id`)
    .run({ user_id: req.params.userId, ...incoming });

  const row = db.prepare(`SELECT * FROM user_settings WHERE user_id = ?`).get(req.params.userId);
  const settings = rowToSettings(row);
  broadcast('settings.updated', { userId: req.params.userId, settings });
  res.json(settings);
});

// MARK: Notifications (admin-composed push)

app.get('/api/notifications', (req, res) => {
  const rows = db.prepare(`SELECT * FROM notifications ORDER BY sent_at DESC LIMIT 50`).all();
  res.json(rows.map(rowToNotification));
});

app.post('/api/notifications', (req, res) => {
  const { title, body, target = 'all', imageUrl = null } = req.body ?? {};
  if (!title || !body) return res.status(400).json({ error: 'title_and_body_required' });
  const info = db
    .prepare(`INSERT INTO notifications (title, body, target, image_url) VALUES (?, ?, ?, ?)`)
    .run(String(title).slice(0, 80), String(body).slice(0, 240), String(target).slice(0, 32), imageUrl);
  const row = db.prepare(`SELECT * FROM notifications WHERE id = ?`).get(info.lastInsertRowid);
  const notification = rowToNotification(row);
  broadcast('notification.sent', { notification });
  res.status(201).json(notification);
});

// MARK: Realtime stream

app.get('/api/events', sseHandler);

// MARK: Helpers

function defaultRestaurant() {
  return {
    name: 'New Restaurant',
    name_ar: 'مطعم جديد',
    logo_url: null,
    cover_url: null,
    rating: 4.5,
    review_count: 100,
    delivery_fee: 250,
    distance_km: 1.4,
    eta_min: 25,
    is_open: 1,
    open_time: '09:00',
    close_time: '23:00'
  };
}

function sanitizeRestaurant(body = {}) {
  const out = {};
  const passthrough = ['name', 'name_ar', 'logo_url', 'cover_url', 'open_time', 'close_time'];
  for (const k of passthrough) if (k in body) out[k] = body[k] == null ? null : String(body[k]);
  if ('rating' in body) out.rating = clamp(Number(body.rating), 0, 5);
  if ('review_count' in body) out.review_count = Math.max(0, Math.floor(Number(body.review_count) || 0));
  if ('delivery_fee' in body) out.delivery_fee = Math.max(0, Math.floor(Number(body.delivery_fee) || 0));
  if ('distance_km' in body) out.distance_km = Math.max(0, Number(body.distance_km) || 0);
  if ('eta_min' in body) out.eta_min = Math.max(0, Math.floor(Number(body.eta_min) || 0));
  if ('is_open' in body) out.is_open = body.is_open ? 1 : 0;
  return out;
}

function defaultMenuItem() {
  return {
    name: 'New item',
    name_ar: 'صنف جديد',
    description: null,
    description_ar: null,
    price: 0,
    image_url: null,
    is_available: 1,
    sort_order: 0
  };
}

function sanitizeMenuItem(body = {}) {
  const out = {};
  const passthrough = ['name', 'name_ar', 'description', 'description_ar', 'image_url'];
  for (const k of passthrough) if (k in body) out[k] = body[k] == null ? null : String(body[k]);
  if ('price' in body) out.price = Math.max(0, Math.floor(Number(body.price) || 0));
  if ('is_available' in body) out.is_available = body.is_available ? 1 : 0;
  if ('sort_order' in body) out.sort_order = Math.floor(Number(body.sort_order) || 0);
  return out;
}

function sanitizeSettings(body = {}) {
  const out = {};
  if ('language' in body) out.language = ['ar', 'en'].includes(body.language) ? body.language : 'ar';
  if ('order_notifications' in body) out.order_notifications = body.order_notifications ? 1 : 0;
  if ('promo_notifications' in body) out.promo_notifications = body.promo_notifications ? 1 : 0;
  if ('appearance' in body) out.appearance = ['auto', 'light', 'dark'].includes(body.appearance) ? body.appearance : 'auto';
  return out;
}

function clamp(n, min, max) { return Math.max(min, Math.min(max, n)); }

function rowToRestaurant(row) {
  return {
    id: row.id,
    name: row.name,
    nameAr: row.name_ar,
    logoUrl: row.logo_url,
    coverUrl: row.cover_url,
    rating: row.rating,
    reviewCount: row.review_count,
    deliveryFee: row.delivery_fee,
    distanceKm: row.distance_km,
    etaMin: row.eta_min,
    isOpen: !!row.is_open,
    openTime: row.open_time,
    closeTime: row.close_time,
    createdAt: row.created_at,
    updatedAt: row.updated_at
  };
}

function rowToMenuItem(row) {
  return {
    id: row.id,
    restaurantId: row.restaurant_id,
    name: row.name,
    nameAr: row.name_ar,
    description: row.description,
    descriptionAr: row.description_ar,
    price: row.price,
    imageUrl: row.image_url,
    isAvailable: !!row.is_available,
    sortOrder: row.sort_order,
    createdAt: row.created_at,
    updatedAt: row.updated_at
  };
}

function rowToSettings(row) {
  return {
    userId: row.user_id,
    language: row.language,
    orderNotifications: !!row.order_notifications,
    promoNotifications: !!row.promo_notifications,
    appearance: row.appearance,
    updatedAt: row.updated_at
  };
}

function rowToNotification(row) {
  return {
    id: row.id,
    title: row.title,
    body: row.body,
    target: row.target,
    imageUrl: row.image_url,
    sentAt: row.sent_at
  };
}

// MARK: Boot

const PORT = process.env.PORT ? Number(process.env.PORT) : 4000;
app.listen(PORT, () => {
  console.log(`Grab backend listening on http://localhost:${PORT}`);
  console.log(`Health: http://localhost:${PORT}/api/health`);
  console.log(`SSE:    http://localhost:${PORT}/api/events`);
});
