import { useEffect, useRef, useState } from 'react';

const BASE = '/api';

async function request(path, { method = 'GET', body, headers } = {}) {
  const res = await fetch(`${BASE}${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(headers ?? {}) },
    body: body == null ? undefined : JSON.stringify(body)
  });
  if (!res.ok) {
    const text = await res.text().catch(() => '');
    throw new Error(`${method} ${path} → ${res.status}: ${text}`);
  }
  if (res.status === 204) return null;
  return res.json();
}

export const api = {
  health: () => request('/health'),

  listRestaurants: () => request('/restaurants'),
  getRestaurant: (id) => request(`/restaurants/${id}`),
  createRestaurant: (data) => request('/restaurants', { method: 'POST', body: data }),
  updateRestaurant: (id, data) => request(`/restaurants/${id}`, { method: 'PUT', body: data }),
  deleteRestaurant: (id) => request(`/restaurants/${id}`, { method: 'DELETE' }),

  listMenu: (restaurantId) => request(`/restaurants/${restaurantId}/menu`),
  createMenuItem: (restaurantId, data) =>
    request(`/restaurants/${restaurantId}/menu`, { method: 'POST', body: data }),
  updateMenuItem: (id, data) => request(`/menu/${id}`, { method: 'PUT', body: data }),
  deleteMenuItem: (id) => request(`/menu/${id}`, { method: 'DELETE' }),

  getSettings: (userId) => request(`/settings/${userId}`),
  updateSettings: (userId, data) => request(`/settings/${userId}`, { method: 'PUT', body: data }),

  listNotifications: () => request('/notifications'),
  sendNotification: (data) => request('/notifications', { method: 'POST', body: data })
};

/// Subscribes to /api/events SSE stream and invokes `onEvent({name, payload})`
/// for every event. Reconnects automatically on disconnect.
export function useServerEvents(onEvent) {
  const handlerRef = useRef(onEvent);
  handlerRef.current = onEvent;

  const [status, setStatus] = useState('connecting');

  useEffect(() => {
    const es = new EventSource(`${BASE}/events`);
    es.onopen = () => setStatus('connected');
    es.onerror = () => setStatus('disconnected');

    const events = [
      'hello',
      'presence',
      'restaurant.created',
      'restaurant.updated',
      'restaurant.deleted',
      'menu.created',
      'menu.updated',
      'menu.deleted',
      'settings.updated',
      'notification.sent'
    ];

    const listeners = events.map((name) => {
      const fn = (e) => {
        try {
          const payload = JSON.parse(e.data);
          handlerRef.current?.({ name, payload });
        } catch {}
      };
      es.addEventListener(name, fn);
      return [name, fn];
    });

    return () => {
      for (const [name, fn] of listeners) es.removeEventListener(name, fn);
      es.close();
    };
  }, []);

  return status;
}
