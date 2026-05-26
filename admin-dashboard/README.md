# Grab Admin Dashboard

React + Vite admin UI for the Grab backend. Manage restaurants, menus, push
notifications, and per-user settings, all wired to the backend over REST +
SSE for live updates.

## Quick start

In one terminal — start the backend:

```bash
cd backend
npm install
npm run seed
npm run dev      # http://localhost:4000
```

In another terminal — start the dashboard:

```bash
cd admin-dashboard
npm install
npm run dev      # http://localhost:5173
```

Vite proxies `/api` to the backend, so they share an origin in the browser.
Open multiple tabs to watch changes sync in real time.

## What's here

- **Restaurants** — grid of cards, click to edit storefront (logo, cover,
  open/close time, ratings, delivery fee, ETA) and the menu (add / remove
  items, toggle availability).
- **Push notifications** — composer with templates, audience targeting,
  live phone preview, and a recent-history log.
- **Settings** — per-user app settings (language, push categories,
  appearance). The user id field lets you switch between users.
- **Live activity** — every SSE event the dashboard receives, useful for
  watching the realtime fan-out as you make changes.

## Connect the iOS app

The iOS app does not yet consume this backend — that's a separate piece of
work. The endpoints it would talk to:

- `GET /api/restaurants` → drive Home / Search
- `GET /api/restaurants/:id` → drive RestaurantDetail
- `GET /api/settings/:userPhone` + `PUT` → drive AccountView's Settings
- `GET /api/events` → live-update the Home feed when a restaurant goes
  open/closed or its menu changes

Ping me when you want that wiring; the data shape is already defined.
