-- BookMyShow Seed Data (MySQL 8.0+)
-- Covers 2 cities, 3 theatres, 6 screens, 4 movies across multiple formats, and 7 consecutive dates.

USE bookmyshow;

-- 1. Cities
INSERT INTO city (city_id, name, state, country_code) VALUES
  (1, 'Nagpur',    'Maharashtra', 'IN'),
  (2, 'Bengaluru', 'Karnataka',   'IN');

-- 2. Theatres
INSERT INTO theatre (theatre_id, city_id, name, address_line, postal_code) VALUES
  (1, 1, 'PVR ICON VR Mall',       'Untkhana Road, Medical Square', '440003'),
  (2, 1, 'INOX Jaswant Tuli Mall', 'Kamptee Road, Indora',          '440014'),
  (3, 2, 'PVR Orion Mall',         'Dr Rajkumar Road, Rajajinagar', '560055');

-- 3. Screens
INSERT INTO screen (screen_id, theatre_id, screen_name, sound_system, total_seats) VALUES
  (1, 1, 'Audi 1 (IMAX)', 'IMAX Laser 12-ch', 6),
  (2, 1, 'Audi 2',        'Dolby Atmos',      6),
  (3, 2, 'Screen 1',      'Dolby 7.1',        4),
  (4, 2, 'Screen 2',      'Dolby Atmos',      4),
  (5, 3, 'Audi 1 (4DX)',  'Dolby Atmos',      6),
  (6, 3, 'Audi 2',        'Dolby 7.1',        4);

-- 4. Seat Layouts (compact representative layouts per screen)
INSERT INTO seat_layout (seat_id, screen_id, row_label, seat_number, seat_category, is_accessible) VALUES
  -- Screen 1 (PVR ICON VR Mall - Audi 1)
  (1,  1, 'A', 1, 'SILVER',   TRUE),
  (2,  1, 'A', 2, 'SILVER',   FALSE),
  (3,  1, 'B', 1, 'GOLD',     FALSE),
  (4,  1, 'B', 2, 'GOLD',     FALSE),
  (5,  1, 'C', 1, 'RECLINER', FALSE),
  (6,  1, 'C', 2, 'RECLINER', FALSE),
  -- Screen 2 (PVR ICON VR Mall - Audi 2)
  (7,  2, 'A', 1, 'SILVER',   TRUE),
  (8,  2, 'A', 2, 'SILVER',   FALSE),
  (9,  2, 'B', 1, 'GOLD',     FALSE),
  (10, 2, 'B', 2, 'GOLD',     FALSE),
  (11, 2, 'C', 1, 'PLATINUM', FALSE),
  (12, 2, 'C', 2, 'PLATINUM', FALSE),
  -- Screen 3 (INOX Jaswant Tuli Mall - Screen 1)
  (13, 3, 'A', 1, 'SILVER',   TRUE),
  (14, 3, 'A', 2, 'SILVER',   FALSE),
  (15, 3, 'B', 1, 'GOLD',     FALSE),
  (16, 3, 'B', 2, 'GOLD',     FALSE),
  -- Screen 4 (INOX Jaswant Tuli Mall - Screen 2)
  (17, 4, 'A', 1, 'GOLD',     FALSE),
  (18, 4, 'A', 2, 'GOLD',     FALSE),
  (19, 4, 'B', 1, 'PLATINUM', FALSE),
  (20, 4, 'B', 2, 'PLATINUM', FALSE),
  -- Screen 5 (PVR Orion Mall - Audi 1)
  (21, 5, 'A', 1, 'GOLD',     TRUE),
  (22, 5, 'A', 2, 'GOLD',     FALSE),
  (23, 5, 'B', 1, 'PLATINUM', FALSE),
  (24, 5, 'B', 2, 'PLATINUM', FALSE),
  (25, 5, 'C', 1, 'RECLINER', FALSE),
  (26, 5, 'C', 2, 'RECLINER', FALSE),
  -- Screen 6 (PVR Orion Mall - Audi 2)
  (27, 6, 'A', 1, 'SILVER',   FALSE),
  (28, 6, 'A', 2, 'SILVER',   FALSE),
  (29, 6, 'B', 1, 'GOLD',     FALSE),
  (30, 6, 'B', 2, 'GOLD',     FALSE);

-- 5. Movies
INSERT INTO movie (movie_id, title, duration_minutes, certification, release_date, genre, synopsis) VALUES
  (1, 'Interstellar: Re-Release', 169, 'UA', '2026-12-01', 'Sci-Fi',   'A team of explorers travels through a wormhole to secure humanity future.'),
  (2, 'Deccan Heist',             142, 'UA', '2026-12-10', 'Thriller', 'An ensemble heist unfolds across old railway tunnels and modern vaults.'),
  (3, 'Monsoon Notes',            124, 'U',  '2026-12-12', 'Drama',    'Two rival radio hosts reconnect during an unusually long monsoon.'),
  (4, 'Neon Horizon',             138, 'A',  '2026-12-18', 'Action',   'A rogue courier uncovers a surveillance cartel inside a coastal megacity.');

-- 6. Language & Format Variants
INSERT INTO language_format (format_id, movie_id, language_name, projection_format) VALUES
  (1, 1, 'English', 'IMAX_2D'),
  (2, 1, 'English', '2D'),
  (3, 2, 'Hindi',   '2D'),
  (4, 2, 'Marathi', '2D'),
  (5, 3, 'Hindi',   '2D'),
  (6, 4, 'English', '4DX'),
  (7, 4, 'English', '3D');

-- 7. 7-Day Rolling Show Schedule (2026-12-27 to 2027-01-02)
INSERT INTO movie_show (show_id, theatre_id, screen_id, format_id, show_date, start_time, end_time, base_price_inr, status) VALUES
  -- Day 1: 2026-12-27
  (1,  1, 1, 1, '2026-12-27', '09:30:00', '12:20:00', 420.00, 'SCHEDULED'),
  (2,  1, 2, 3, '2026-12-27', '11:00:00', '13:25:00', 260.00, 'SCHEDULED'),
  (3,  1, 1, 7, '2026-12-27', '14:15:00', '16:35:00', 380.00, 'SCHEDULED'),
  (4,  1, 2, 5, '2026-12-27', '18:00:00', '20:05:00', 240.00, 'SCHEDULED'),
  (5,  1, 1, 1, '2026-12-27', '21:15:00', '23:55:00', 450.00, 'SCHEDULED'),
  (6,  2, 3, 4, '2026-12-27', '12:30:00', '14:55:00', 210.00, 'SCHEDULED'),
  (7,  3, 5, 6, '2026-12-27', '16:00:00', '18:20:00', 590.00, 'SCHEDULED'),

  -- Day 2: 2026-12-28
  (8,  1, 1, 1, '2026-12-28', '10:00:00', '12:50:00', 420.00, 'SCHEDULED'),
  (9,  1, 2, 3, '2026-12-28', '13:30:00', '15:55:00', 260.00, 'SCHEDULED'),
  (10, 1, 1, 7, '2026-12-28', '19:00:00', '21:20:00', 380.00, 'SCHEDULED'),
  (11, 2, 4, 2, '2026-12-28', '15:00:00', '17:50:00', 280.00, 'SCHEDULED'),

  -- Day 3: 2026-12-29
  (12, 1, 1, 1, '2026-12-29', '10:30:00', '13:20:00', 400.00, 'SCHEDULED'),
  (13, 1, 2, 5, '2026-12-29', '16:15:00', '18:20:00', 230.00, 'SCHEDULED'),
  (14, 3, 6, 3, '2026-12-29', '20:00:00', '22:25:00', 310.00, 'SCHEDULED'),

  -- Day 4: 2026-12-30
  (15, 1, 2, 3, '2026-12-30', '11:45:00', '14:10:00', 260.00, 'SCHEDULED'),
  (16, 1, 1, 7, '2026-12-30', '17:30:00', '19:50:00', 380.00, 'SCHEDULED'),
  (17, 2, 3, 4, '2026-12-30', '18:45:00', '21:10:00', 220.00, 'SCHEDULED'),

  -- Day 5: 2026-12-31
  (18, 1, 1, 1, '2026-12-31', '13:00:00', '15:50:00', 490.00, 'HOUSEFULL'),
  (19, 1, 2, 3, '2026-12-31', '20:30:00', '22:55:00', 340.00, 'SCHEDULED'),
  (20, 3, 5, 6, '2026-12-31', '19:15:00', '21:35:00', 650.00, 'SCHEDULED'),

  -- Day 6: 2027-01-01
  (21, 1, 1, 1, '2027-01-01', '10:15:00', '13:05:00', 480.00, 'SCHEDULED'),
  (22, 1, 2, 5, '2027-01-01', '14:00:00', '16:05:00', 290.00, 'SCHEDULED'),
  (23, 2, 4, 7, '2027-01-01', '17:00:00', '19:20:00', 350.00, 'SCHEDULED'),

  -- Day 7: 2027-01-02
  (24, 1, 1, 7, '2027-01-02', '12:00:00', '14:20:00', 390.00, 'SCHEDULED'),
  (25, 1, 2, 3, '2027-01-02', '18:30:00', '20:55:00', 280.00, 'SCHEDULED'),
  (26, 3, 6, 2, '2027-01-02', '15:30:00', '18:20:00', 330.00, 'SCHEDULED');

-- 8. Customers
INSERT INTO customer (customer_id, full_name, email, phone) VALUES
  (1, 'Aisha Rao',    'aisha.rao@example.com',    '+919820111001'),
  (2, 'Rahul Mehta',  'rahul.mehta@example.com',  '+919820111002'),
  (3, 'Nisha Verma',  'nisha.verma@example.com',  '+919820111003');

-- 9. Bookings
INSERT INTO booking (booking_id, booking_ref, customer_id, show_id, total_amount, booking_status) VALUES
  (1, 'BMS2026A0001', 1, 1,  940.00, 'CONFIRMED'),
  (2, 'BMS2026A0002', 2, 1,  420.00, 'CONFIRMED'),
  (3, 'BMS2026A0003', 3, 2,  520.00, 'CONFIRMED'),
  (4, 'BMS2026A0004', 1, 18, 1200.00, 'CONFIRMED');

-- 10. Per-Show Seat Inventory (populated for key demo shows)
INSERT INTO show_seat (show_id, seat_id, booking_id, seat_price_inr, seat_status) VALUES
  -- Show 1 (PVR ICON VR Mall - Audi 1)
  (1, 1, NULL, 320.00, 'AVAILABLE'),
  (1, 2, 2,    320.00, 'BOOKED'),
  (1, 3, 1,    420.00, 'BOOKED'),
  (1, 4, 1,    520.00, 'BOOKED'),
  (1, 5, NULL, 650.00, 'LOCKED'),
  (1, 6, NULL, 650.00, 'AVAILABLE'),
  -- Show 2 (PVR ICON VR Mall - Audi 2)
  (2, 7,  NULL, 200.00, 'AVAILABLE'),
  (2, 8,  NULL, 200.00, 'AVAILABLE'),
  (2, 9,  3,    260.00, 'BOOKED'),
  (2, 10, 3,    260.00, 'BOOKED'),
  (2, 11, NULL, 340.00, 'AVAILABLE'),
  (2, 12, NULL, 340.00, 'AVAILABLE'),
  -- Show 18 (Housefull demo)
  (18, 3, 4, 600.00, 'BOOKED'),
  (18, 4, 4, 600.00, 'BOOKED');
