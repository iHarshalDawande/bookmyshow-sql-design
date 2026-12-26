# BookMyShow — Normalized MySQL 8.0 Database Design

![MySQL](https://img.shields.io/badge/MySQL-8.0%2B-4479A1?logo=mysql&logoColor=white)
![Normalization](https://img.shields.io/badge/Normalization-1NF%20%E2%86%92%20BCNF-117A4B)
![Verification](https://img.shields.io/badge/Queries-Verified%20Local-1858D6)

A production-oriented relational database architecture for a movie ticketing platform (BookMyShow) designed to serve **7-day rolling theatre schedules** with strict referential integrity, seat-level inventory tracking, and index-backed chronological show queries.

---

## Entity-Relationship Diagram

```mermaid
erDiagram
    CITY ||--o{ THEATRE : contains
    THEATRE ||--o{ SCREEN : operates
    SCREEN ||--o{ SEAT_LAYOUT : defines
    MOVIE ||--o{ LANGUAGE_FORMAT : released_as
    SCREEN ||--o{ MOVIE_SHOW : hosts
    LANGUAGE_FORMAT ||--o{ MOVIE_SHOW : screened_in
    CUSTOMER ||--o{ BOOKING : places
    MOVIE_SHOW ||--o{ BOOKING : receives
    MOVIE_SHOW ||--o{ SHOW_SEAT : tracks
    SEAT_LAYOUT ||--o{ SHOW_SEAT : instantiated_as
    BOOKING o|--o{ SHOW_SEAT : reserves

    CITY {
        int city_id PK
        varchar name
        varchar state
        char country_code
    }
    THEATRE {
        int theatre_id PK
        int city_id FK
        varchar name
        varchar address_line
        varchar postal_code
    }
    SCREEN {
        int screen_id PK
        int theatre_id FK
        varchar screen_name
        varchar sound_system
        smallint total_seats
    }
    SEAT_LAYOUT {
        int seat_id PK
        int screen_id FK
        char row_label
        smallint seat_number
        enum seat_category
    }
    MOVIE {
        int movie_id PK
        varchar title
        smallint duration_minutes
        enum certification
        date release_date
        varchar genre
    }
    LANGUAGE_FORMAT {
        int format_id PK
        int movie_id FK
        varchar language_name
        enum projection_format
    }
    MOVIE_SHOW {
        int show_id PK
        int theatre_id FK
        int screen_id FK
        int format_id FK
        date show_date
        time start_time
        time end_time
        decimal base_price_inr
        enum status
    }
    CUSTOMER {
        int customer_id PK
        varchar full_name
        varchar email UK
        varchar phone UK
    }
    BOOKING {
        int booking_id PK
        char booking_ref UK
        int customer_id FK
        int show_id FK
        decimal total_amount
        enum booking_status
    }
    SHOW_SEAT {
        int show_seat_id PK
        int show_id FK
        int seat_id FK
        int booking_id FK
        decimal seat_price_inr
        enum seat_status
    }
```

---

## Quick Start

### Option 1 — Run on Local MySQL 8.0+

```bash
mysql -u root -p < schema.sql
mysql -u root -p < seed.sql
mysql -u root -p < queries.sql
```

### Option 2 — Docker Compose (Zero Local MySQL Install)

```bash
docker compose up --build
```

Starts a fresh MySQL 8.0 container, loads `schema.sql` and `seed.sql` automatically via `/docker-entrypoint-initdb.d/`, and exposes port `3306`. Then run:

```bash
docker compose exec mysql mysql -u root -proot bookmyshow < queries.sql
```

### Option 3 — Zero-Dependency Python Verification (SQLite Mirror)

```bash
python scripts/verify_queries.py
```

Validates the exact table structure, 7-day seed dataset, P1 row counts, P2 core theatre/date schedule query, and seat availability calculations locally using Python's standard-library `sqlite3`.

---

## Core P2 Query Highlights

```sql
SELECT
  t.name AS theatre_name, c.name AS city, ms.show_date,
  ms.start_time, ms.end_time, m.title AS movie_title,
  lf.language_name, lf.projection_format, sc.screen_name,
  ms.base_price_inr, ms.status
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
```

Backed by the composite B-tree index `idx_show_theatre_date_time(theatre_id, show_date, start_time)` and protected against screen/theatre drift by the composite foreign key `(screen_id, theatre_id) → screen(screen_id, theatre_id)`.

---

## Repository Structure

```text
01-bookmyshow-sql-design/
├── schema.sql                # Pure MySQL 8.0+ DDL (constraints, cascades, composite indexes)
├── seed.sql                  # 2 cities, 3 theatres, 6 screens, 4 movies, 7 consecutive dates
├── queries.sql               # P1 row counts, P2 core query, 7-day summary, seat availability, EXPLAIN
├── DESIGN.md                 # Full 1NF → 2NF → 3NF → BCNF proof & indexing rationale
├── docker-compose.yml        # Fresh MySQL 8.0 instance with auto-init schema & seed
├── scripts/verify_queries.py # Zero-dependency stdlib SQLite verifier for quick local checks
└── README.md
```

See **[DESIGN.md](./DESIGN.md)** for the full normalization proof, functional dependencies, and indexing strategy.
