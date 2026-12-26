-- BookMyShow Verification & Core Queries (MySQL 8.0+)

USE bookmyshow;

-- ============================================================
-- P1 Verification: Table Row Counts
-- ============================================================
SELECT 'city'            AS table_name, COUNT(*) AS row_count FROM city
UNION ALL SELECT 'theatre',         COUNT(*) FROM theatre
UNION ALL SELECT 'screen',          COUNT(*) FROM screen
UNION ALL SELECT 'seat_layout',     COUNT(*) FROM seat_layout
UNION ALL SELECT 'movie',           COUNT(*) FROM movie
UNION ALL SELECT 'language_format', COUNT(*) FROM language_format
UNION ALL SELECT 'movie_show',      COUNT(*) FROM movie_show
UNION ALL SELECT 'customer',        COUNT(*) FROM customer
UNION ALL SELECT 'booking',         COUNT(*) FROM booking
UNION ALL SELECT 'show_seat',       COUNT(*) FROM show_seat;

-- ============================================================
-- P2 Core Query: All movies, formats, screens & show timings
-- for a given theatre and date, ordered chronologically.
-- Uses composite index: idx_show_theatre_date_time (theatre_id, show_date, start_time)
-- ============================================================
SET @target_theatre_id = 1;
SET @target_show_date  = '2026-12-27';

SELECT
  t.name                  AS theatre_name,
  c.name                  AS city,
  ms.show_date,
  ms.start_time,
  ms.end_time,
  m.title                 AS movie_title,
  m.certification,
  m.duration_minutes,
  lf.language_name,
  lf.projection_format,
  sc.screen_name,
  sc.sound_system,
  ms.base_price_inr,
  ms.status
FROM movie_show ms
INNER JOIN theatre t          ON t.theatre_id = ms.theatre_id
INNER JOIN city c             ON c.city_id    = t.city_id
INNER JOIN screen sc          ON sc.screen_id = ms.screen_id
INNER JOIN language_format lf ON lf.format_id = ms.format_id
INNER JOIN movie m            ON m.movie_id   = lf.movie_id
WHERE ms.theatre_id = @target_theatre_id
  AND ms.show_date  = @target_show_date
  AND ms.status    <> 'CANCELLED'
ORDER BY ms.start_time ASC, m.title ASC;

-- ============================================================
-- Bonus Query 1: 7-Day Rolling Schedule Summary for a Theatre
-- ============================================================
SELECT
  ms.show_date,
  COUNT(*)                          AS total_shows,
  COUNT(DISTINCT lf.movie_id)       AS distinct_movies,
  MIN(ms.start_time)                AS first_show,
  MAX(ms.start_time)                AS last_show,
  MIN(ms.base_price_inr)            AS min_price_inr,
  MAX(ms.base_price_inr)            AS max_price_inr
FROM movie_show ms
INNER JOIN language_format lf ON lf.format_id = ms.format_id
WHERE ms.theatre_id = @target_theatre_id
  AND ms.show_date BETWEEN @target_show_date AND DATE_ADD(@target_show_date, INTERVAL 6 DAY)
  AND ms.status <> 'CANCELLED'
GROUP BY ms.show_date
ORDER BY ms.show_date ASC;

-- ============================================================
-- Bonus Query 2: Live Seat Availability per Show
-- ============================================================
SELECT
  ms.show_id,
  m.title                                                          AS movie_title,
  ms.show_date,
  ms.start_time,
  sc.screen_name,
  SUM(CASE WHEN ss.seat_status = 'AVAILABLE' THEN 1 ELSE 0 END)   AS available_seats,
  SUM(CASE WHEN ss.seat_status = 'LOCKED'    THEN 1 ELSE 0 END)   AS locked_seats,
  SUM(CASE WHEN ss.seat_status = 'BOOKED'    THEN 1 ELSE 0 END)   AS booked_seats,
  COUNT(ss.show_seat_id)                                           AS tracked_seats
FROM movie_show ms
INNER JOIN language_format lf ON lf.format_id = ms.format_id
INNER JOIN movie m            ON m.movie_id   = lf.movie_id
INNER JOIN screen sc          ON sc.screen_id = ms.screen_id
INNER JOIN show_seat ss       ON ss.show_id   = ms.show_id
WHERE ms.theatre_id = @target_theatre_id
GROUP BY ms.show_id, m.title, ms.show_date, ms.start_time, sc.screen_name
ORDER BY ms.show_date ASC, ms.start_time ASC;

-- ============================================================
-- Bonus Query 3: Query Plan Proof (Composite Index Usage)
-- ============================================================
EXPLAIN
SELECT ms.show_id, ms.start_time, ms.format_id
FROM movie_show ms
WHERE ms.theatre_id = 1
  AND ms.show_date = '2026-12-27'
ORDER BY ms.start_time ASC;
