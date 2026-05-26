/// Idempotent seed — populates restaurants and menu items that mirror the
/// sample data in the iOS app (ContentView.swift / RestaurantDetailView.swift).
/// Safe to re-run; skips inserts when a record with the same id already exists.

import { randomUUID } from 'crypto';
import { db } from './db.js';

const restaurants = [
  {
    id: 'pasta-house-hydra',
    name: 'Pasta House — Hydra',
    name_ar: 'بيت الباستا — حيدرة',
    logo_url: null,
    cover_url: 'https://images.unsplash.com/photo-1551183053-bf91a1d81141?w=800',
    rating: 4.6,
    review_count: 312,
    delivery_fee: 250,
    distance_km: 1.4,
    eta_min: 25,
    is_open: 1,
    open_time: '11:00',
    close_time: '23:30'
  },
  {
    id: 'avenger-burger',
    name: 'Avenger Burger — Pantai Chenang',
    name_ar: 'أفنجر برغر — بانتاي تشينانغ',
    logo_url: null,
    cover_url: 'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?w=800',
    rating: 4.4,
    review_count: 198,
    delivery_fee: 200,
    distance_km: 2.1,
    eta_min: 30,
    is_open: 1,
    open_time: '10:00',
    close_time: '23:00'
  },
  {
    id: 'pizza-hut-bab-ezzouar',
    name: 'Pizza Hut — Bab Ezzouar',
    name_ar: 'بيتزا هت — باب الزوار',
    logo_url: null,
    cover_url: 'https://images.unsplash.com/photo-1513104890138-7c749659a591?w=800',
    rating: 4.2,
    review_count: 540,
    delivery_fee: 300,
    distance_km: 3.2,
    eta_min: 35,
    is_open: 1,
    open_time: '11:00',
    close_time: '23:00'
  },
  {
    id: 'halwiyat-mahdi',
    name: 'Halwiyat Al Mahdi — Sidi Yahia',
    name_ar: 'حلويات المهدي — سيدي يحيى',
    logo_url: null,
    cover_url: 'https://images.unsplash.com/photo-1565958011703-44f9829ba187?w=800',
    rating: 4.8,
    review_count: 821,
    delivery_fee: 150,
    distance_km: 0.8,
    eta_min: 15,
    is_open: 1,
    open_time: '07:00',
    close_time: '23:00'
  },
  {
    id: 'kfc-alger-centre',
    name: 'KFC — Alger Centre',
    name_ar: 'كنتاكي — الجزائر الوسطى',
    logo_url: null,
    cover_url: 'https://images.unsplash.com/photo-1626082927389-6cd097cdc6ec?w=800',
    rating: 4.0,
    review_count: 1024,
    delivery_fee: 200,
    distance_km: 1.9,
    eta_min: 25,
    is_open: 1,
    open_time: '10:00',
    close_time: '02:00'
  }
];

const menuByRestaurant = {
  'pasta-house-hydra': [
    { name: 'Pasta Carbonara', name_ar: 'باستا كاربونارا', price: 1200, sort_order: 0, description: 'Creamy pancetta + parmesan', description_ar: 'كريمة وبانشيتا وبارميزان' },
    { name: 'Margherita Pizza', name_ar: 'بيتزا مارغريتا', price: 1100, sort_order: 1, description: 'Tomato, mozzarella, basil', description_ar: 'طماطم، موزاريلا، حبق' },
    { name: 'Caesar Salad', name_ar: 'سلطة سيزر', price: 700, sort_order: 2, description: 'Romaine, croutons, parmesan', description_ar: 'خس روماني، خبز محمص، بارميزان' }
  ],
  'avenger-burger': [
    { name: 'Avenger Double', name_ar: 'أفنجر دوبل', price: 950, sort_order: 0, description: 'Two patties, cheddar, special sauce', description_ar: 'قطعتان لحم، شيدر، صلصة خاصة' },
    { name: 'Classic Cheeseburger', name_ar: 'تشيز برغر كلاسيك', price: 700, sort_order: 1, description: 'Beef, cheddar, pickles', description_ar: 'لحم بقري، شيدر، مخلل' },
    { name: 'Crispy Fries', name_ar: 'بطاطس مقرمشة', price: 250, sort_order: 2, description: 'Golden, salted', description_ar: 'ذهبية مملحة' }
  ],
  'pizza-hut-bab-ezzouar': [
    { name: 'Pepperoni Pizza (L)', name_ar: 'بيتزا بيبروني كبير', price: 1600, sort_order: 0, description: 'Loaded pepperoni', description_ar: 'بيبروني وافر' },
    { name: 'Chicken Supreme', name_ar: 'دجاج سوبريم', price: 1500, sort_order: 1, description: 'Chicken, peppers, onions', description_ar: 'دجاج، فلفل، بصل' },
    { name: 'Garlic Bread', name_ar: 'خبز بالثوم', price: 350, sort_order: 2, description: 'Crispy, herb-buttered', description_ar: 'مقرمش بزبدة الأعشاب' }
  ],
  'halwiyat-mahdi': [
    { name: 'Baklava (8 pcs)', name_ar: 'بقلاوة (8 قطع)', price: 800, sort_order: 0, description: 'Pistachio, honey syrup', description_ar: 'فستق وعسل' },
    { name: 'Kunafa Slice', name_ar: 'كنافة', price: 450, sort_order: 1, description: 'Cheese, semolina, syrup', description_ar: 'جبن، سميد، شيرة' },
    { name: 'Maamoul (6 pcs)', name_ar: 'معمول (6 قطع)', price: 600, sort_order: 2, description: 'Date-stuffed cookies', description_ar: 'بسكويت بالتمر' }
  ],
  'kfc-alger-centre': [
    { name: 'Zinger Burger', name_ar: 'برغر زنجر', price: 650, sort_order: 0, description: 'Crispy chicken, spicy mayo', description_ar: 'دجاج مقرمش، مايونيز حار' },
    { name: '8-Piece Bucket', name_ar: 'دلو 8 قطع', price: 1800, sort_order: 1, description: 'Original Recipe chicken', description_ar: 'دجاج الوصفة الأصلية' },
    { name: 'Coleslaw', name_ar: 'كول سلو', price: 200, sort_order: 2, description: 'Creamy cabbage slaw', description_ar: 'سلطة ملفوف بالكريمة' }
  ]
};

const insertRestaurant = db.prepare(`
  INSERT OR IGNORE INTO restaurants
    (id, name, name_ar, logo_url, cover_url, rating, review_count, delivery_fee, distance_km, eta_min, is_open, open_time, close_time)
  VALUES (@id, @name, @name_ar, @logo_url, @cover_url, @rating, @review_count, @delivery_fee, @distance_km, @eta_min, @is_open, @open_time, @close_time)
`);

const insertMenu = db.prepare(`
  INSERT OR IGNORE INTO menu_items
    (id, restaurant_id, name, name_ar, description, description_ar, price, image_url, is_available, sort_order)
  VALUES (@id, @restaurant_id, @name, @name_ar, @description, @description_ar, @price, @image_url, @is_available, @sort_order)
`);

const seedTx = db.transaction(() => {
  for (const r of restaurants) {
    insertRestaurant.run(r);
    const items = menuByRestaurant[r.id] ?? [];
    for (const item of items) {
      insertMenu.run({
        id: `${r.id}-${item.sort_order}`,
        restaurant_id: r.id,
        image_url: null,
        is_available: 1,
        ...item
      });
    }
  }
});

seedTx();

const count = db.prepare(`SELECT COUNT(*) as n FROM restaurants`).get().n;
const items = db.prepare(`SELECT COUNT(*) as n FROM menu_items`).get().n;
console.log(`Seed complete — restaurants: ${count}, menu items: ${items}`);
