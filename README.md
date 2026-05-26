# Grab — Food Delivery

Mono-repo for the Grab food-delivery app, its backend, and its admin dashboard.

```
.
├── GrabPixelPerfect/          iOS app (Swift / SwiftUI, iOS 26)
├── GrabPixelPerfect.xcodeproj
├── backend/                   Express + SQLite REST API + SSE
└── admin-dashboard/           React + Vite admin UI
```

## Running the stack

```bash
# Terminal 1 — backend
cd backend && npm install && npm run seed && npm run dev
# → http://localhost:4000

# Terminal 2 — admin dashboard
cd admin-dashboard && npm install && npm run dev
# → http://localhost:5173

# Terminal 3 — iOS app
open GrabPixelPerfect.xcodeproj   # build & run on a device or simulator
```

The dashboard proxies `/api` to the backend in dev, so they share an origin
in the browser. The iOS app does not yet consume the backend — that wiring is
a separate piece of work; see `admin-dashboard/README.md` for the endpoint
map it would use.
