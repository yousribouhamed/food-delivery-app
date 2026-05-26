# Grab Backend

Express + SQLite backend for the Grab food-delivery app. Serves the React admin
dashboard and (eventually) the iOS app.

## Quick start

```bash
cd backend
npm install
npm run seed     # one-time, seeds restaurants & menu items
npm run dev      # starts on http://localhost:4000
```

Health check: `curl http://localhost:4000/api/health`

## API

| Method | Path                              | Purpose                            |
| ------ | --------------------------------- | ---------------------------------- |
| GET    | `/api/health`                     | Liveness + connected SSE clients   |
| GET    | `/api/restaurants`                | List all restaurants               |
| GET    | `/api/restaurants/:id`            | One restaurant with its menu       |
| POST   | `/api/restaurants`                | Create restaurant                  |
| PUT    | `/api/restaurants/:id`            | Update restaurant                  |
| DELETE | `/api/restaurants/:id`            | Delete restaurant + its menu       |
| GET    | `/api/restaurants/:id/menu`       | List menu items for a restaurant   |
| POST   | `/api/restaurants/:id/menu`       | Add menu item                      |
| PUT    | `/api/menu/:id`                   | Update menu item                   |
| DELETE | `/api/menu/:id`                   | Delete menu item                   |
| GET    | `/api/settings/:userId`           | Read user settings (auto-creates)  |
| PUT    | `/api/settings/:userId`           | Update user settings               |
| GET    | `/api/notifications`              | Recent push history                |
| POST   | `/api/notifications`              | Compose & broadcast a push         |
| GET    | `/api/events`                     | Server-Sent Events stream          |

Every write broadcasts an SSE event so connected dashboards (and the iOS app, once wired) update in real time. Event names: `restaurant.created`, `restaurant.updated`, `restaurant.deleted`, `menu.created`, `menu.updated`, `menu.deleted`, `settings.updated`, `notification.sent`, `presence`.

## Storage

SQLite file at `backend/data/grab.db`. Schema lives in `db.js`. Delete the
folder to reset; re-run `npm run seed`.

## Configuration

| Env       | Default | Notes                          |
| --------- | ------- | ------------------------------ |
| `PORT`    | 4000    | HTTP listen port               |
