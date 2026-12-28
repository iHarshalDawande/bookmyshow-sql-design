<div align="center">

# BookMyShow — Relational Database Design

**A BCNF-normalized MySQL 8.0 blueprint for movie ticketing, 7-day rolling schedules, and zero-drift seat inventory.**

[![CI](https://github.com/iHarshalDawande/bookmyshow-sql-design/actions/workflows/ci.yml/badge.svg)](https://github.com/iHarshalDawande/bookmyshow-sql-design/actions/workflows/ci.yml)
![License: MIT](https://img.shields.io/badge/License-MIT-0f766e?style=flat-square)
![Last Commit](https://img.shields.io/github/last-commit/iHarshalDawande/bookmyshow-sql-design?style=flat-square&color=1d4ed8)
![MySQL 8.0](https://img.shields.io/badge/MySQL-8.0%2B-4479A1?style=flat-square&logo=mysql&logoColor=white)
![Normalization](https://img.shields.io/badge/Normalization-BCNF-0f766e?style=flat-square)

[ER Diagram](#entity-relationship-diagram) · [Normalization](#bcnf-normalization-progression) · [Quick Start](#quick-start) · [Files](#repository-file-index)

</div>

<br/>

<details>
<summary><strong>Design rationale, trade-offs & what's next</strong></summary>

<br/>

- **Why this shape:** Ticketing databases live at the intersection of heavy read traffic (show schedules) and strict integrity (never selling the same seat twice or attaching a show to the wrong theatre).
- **Key trade-off:** `movie_show` carries `theatre_id` intentionally for hot-path lookups, guarded by a **composite foreign key `(screen_id, theatre_id)`** so read performance never compromises correctness. Payment gateway tables were kept out of scope to keep the scheduling and seat-inventory model focused.
- **What's next:** A TTL expiry job for abandoned `LOCKED` seats and monthly range partitioning on `movie_show`.

</details>

---

## Executive TL;DR

- **BCNF-normalized schema across 10 InnoDB tables** eliminating repeating groups, partial dependencies, and transitive anomalies across geography, venue topology, movie variants, schedules, and bookings.
- **Zero-drift composite foreign key:** `movie_show` carries `theatre_id` intentionally for hot-path reads while enforcing `FOREIGN KEY (screen_id, theatre_id) REFERENCES screen(screen_id, theatre_id)` at the storage engine level so a show can never reference a screen from another theatre.
- **Zero-filesort chronological schedule queries:** The composite B-tree index `idx_show_theatre_date_time (theatre_id, show_date, start_time)` powers the core theatre/date schedule lookup (P2) directly in display order.
- **Dual-path reproducibility:** Ships with both a one-command **Docker Compose** MySQL 8.0 environment and a zero-dependency **Python `sqlite3` mirror** verifier (`scripts/verify_queries.py`).

### Verified Dataset & Integrity Metrics

Validated via `python scripts/verify_queries.py` (standard-library SQLite mirror with `PRAGMA foreign_keys = ON`):

| Metric | Value | Notes |
| :--- | :---: | :--- |
| Normalized Tables | **10** | `city`, `theatre`, `screen`, `seat_layout`, `movie`, `language_format`, `movie_show`, `customer`, `booking`, `show_seat` |
| Cities | **2** | Seeded metro markets |
| Theatres | **3** | Multi-venue coverage across both cities |
| Screens | **6** | Including IMAX & Dolby Atmos auditoriums |
| Physical Seats | **30** | `seat_layout` rows across screens |
| Movies / Format Variants | **4 / 7** | Separated into `movie` & `language_format` (2D, 3D, IMAX_2D) |
| Scheduled Shows | **26** | Spanning **7 consecutive dates** (`2026-12-27` to `2027-01-02`) |
| Customers / Bookings | **3 / 4** | With `booking_ref` natural candidate keys |
| Tracked `show_seat` Rows | **14** | Per-show states: `AVAILABLE`, `LOCKED`, `BOOKED` |
| Foreign-Key Violations | **0** | Verified with strict FK enforcement enabled |

---

## Entity-Relationship Diagram

The schema models **10 core tables** with strict surrogate primary keys, natural candidate key `UNIQUE` constraints, and the composite foreign key `(screen_id, theatre_id)` linking `movie_show` to `screen`.

```mermaid
erDiagram
    %% Core venue hierarchy -> scheduling -> seat-level booking inventory
    CITY ||--o{ THEATRE : "contains"
    THEATRE ||--o{ SCREEN : "operates"
    SCREEN ||--o{ SEAT_LAYOUT : "defines"
    MOVIE ||--o{ LANGUAGE_FORMAT : "released as"
    SCREEN ||--o{ MOVIE_SHOW : "hosts (screen_id, theatre_id)"
    LANGUAGE_FORMAT ||--o{ MOVIE_SHOW : "screened in"
    CUSTOMER ||--o{ BOOKING : "places"
    MOVIE_SHOW ||--o{ BOOKING : "receives"
    MOVIE_SHOW ||--o{ SHOW_SEAT : "tracks"
    SEAT_LAYOUT ||--o{ SHOW_SEAT : "instantiated as"
    BOOKING o|--o{ SHOW_SEAT : "reserves"

    CITY {
        int city_id PK
        varchar name UK
        varchar state UK
        char country_code
    }
    THEATRE {
        int theatre_id PK
        int city_id FK
        varchar name UK
        varchar address_line
        varchar postal_code
    }
    SCREEN {
        int screen_id PK
        int theatre_id FK
        varchar screen_name UK
        varchar sound_system
        smallint total_seats
    }
    SEAT_LAYOUT {
        int seat_id PK
        int screen_id FK
        char row_label UK
        smallint seat_number UK
        enum seat_category
    }
    MOVIE {
        int movie_id PK
        varchar title UK
        smallint duration_minutes
        enum certification
        date release_date UK
        varchar genre
    }
    LANGUAGE_FORMAT {
        int format_id PK
        int movie_id FK
        varchar language_name UK
        enum projection_format UK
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

> **Composite Key Guard:** `screen` exposes `UNIQUE (screen_id, theatre_id)` (`uq_screen_id_theatre`), referenced by `movie_show`'s `fk_show_screen_theatre (screen_id, theatre_id)`. This enforces cross-table consistency between a show's theatre and its assigned screen.

---

## BCNF Normalization Progression

Starting from a single denormalized schedule/booking relation, each normal form step removes specific update, insertion, and deletion anomalies by factoring out repeating groups, partial dependencies, and transitive dependencies.

```mermaid
flowchart LR
    %% Left-to-right progression showing exact dependencies factored out at each stage
    UNF["UNF: Flat Table (Repeating arrays: timings, seats, languages)"]
    NF1["1NF: Atomic Rows (One row per show, format, and seat)"]
    NF2["2NF: Remove Partial Deps (Extract movie, screen, seat_layout, movie_show)"]
    NF3["3NF: Remove Transitive Deps (Extract city, language_format, customer)"]
    BCNF["BCNF: All Determinants Superkeys (movie_show + composite FK guard)"]

    P_DEP["Partial deps split: movie_id, screen_id, seat_id"]
    T_DEP["Transitive deps split: city_id to state, format_id to movie_id, customer_id to email"]
    GUARD["Integrity guard: FK (screen_id, theatre_id) to screen (screen_id, theatre_id)"]

    UNF -->|"Flatten repeating groups"| NF1
    NF1 -->|"Full key dependency"| NF2
    NF2 -.->|"Eliminated"| P_DEP
    NF2 -->|"Break non-key chains"| NF3
    NF3 -.->|"Eliminated"| T_DEP
    NF3 -->|"Verify superkeys"| BCNF
    BCNF --- GUARD
```

See [DESIGN.md](./DESIGN.md) for the complete functional-dependency table and superkey verification for every entity.

---

## Query Execution & Covering Index Flow

The hot-path **P2 query** retrieves all non-cancelled shows for a given `(theatre_id, show_date)` sorted chronologically by `start_time`. The composite B-tree index `idx_show_theatre_date_time (theatre_id, show_date, start_time)` narrows the scan to one theatre/day slice already ordered on disk, avoiding full-table scans and filesorts.

```mermaid
flowchart TD
    %% Contrasts indexed P2 execution path against unindexed full-scan fallback
    REQ["P2 Request: theatre_id = 1, show_date = '2026-12-27'"]
    IDX["Composite B-Tree Index: idx_show_theatre_date_time (theatre_id, show_date, start_time)"]
    SEEK["Range Seek: Only matching theatre + date leaf entries"]
    ORDER["Pre-Sorted Stream: start_time ASC (zero filesort)"]
    FILTER["Status Filter: status <> 'CANCELLED'"]
    COV["Index-Only Path: show_id, start_time, format_id (EXPLAIN proof)"]
    JOIN["PK Joins: theatre, city, screen, language_format, movie"]
    OUT["Chronological Schedule Output (ORDER BY start_time ASC, title ASC)"]

    SLOW["Unindexed Fallback: Full Table Scan + Using filesort"]

    REQ --> IDX
    REQ -.->|"Without composite index"| SLOW
    IDX --> SEEK
    SEEK --> ORDER
    ORDER --> COV
    ORDER --> FILTER
    FILTER --> JOIN
    JOIN --> OUT
```

---

## Core P2 Query

```sql
SELECT
  t.name AS theatre_name, c.name AS city, ms.show_date,
  ms.start_time, ms.end_time, m.title AS movie_title,
  m.certification, m.duration_minutes,
  lf.language_name, lf.projection_format,
  sc.screen_name, sc.sound_system,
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

### Indexing Strategy Summary

| Index | Table | Columns | Query Served |
| :--- | :--- | :--- | :--- |
| `idx_show_theatre_date_time` | `movie_show` | `(theatre_id, show_date, start_time)` | P2 core query & 7-day rolling schedule (no filesort on `start_time`) |
| `idx_show_format_date` | `movie_show` | `(format_id, show_date)` | Movie/format-first lookup across theatres |
| `idx_show_seat_availability` | `show_seat` | `(show_id, seat_status)` | Fast per-show `AVAILABLE` / `LOCKED` / `BOOKED` counts |
| `idx_booking_customer_date` | `booking` | `(customer_id, booked_at)` | Customer booking history ordered by recency |
| `idx_booking_show_status` | `booking` | `(show_id, booking_status)` | Show-level reconciliation & revenue reporting |

---

## Quick Start

### Option 1 — Docker Compose (Recommended, Zero Local MySQL Setup)

```bash
docker compose up --build
```

Spins up a fresh **MySQL 8.0** instance, automatically loads `schema.sql` and `seed.sql` via `/docker-entrypoint-initdb.d/`, and exposes port `3306`. Execute the full query suite:

```bash
docker compose exec mysql mysql -u root -proot bookmyshow < queries.sql
```

### Option 2 — Local Python Verification (Zero-Dependency SQLite Mirror)

```bash
python scripts/verify_queries.py
```

Rebuilds the schema in memory with `PRAGMA foreign_keys = ON`, loads the 7-day dataset, and verifies:
- P1 row counts across all 10 tables
- P2 chronological theatre/date schedule query (Theatre 1 on `2026-12-27`)
- 7-day rolling schedule window (`2026-12-27` to `2027-01-02`)
- Per-show seat availability breakdown (`AVAILABLE`, `LOCKED`, `BOOKED`)

### Option 3 — Local MySQL 8.0+

```bash
mysql -u root -p < schema.sql
mysql -u root -p < seed.sql
mysql -u root -p < queries.sql
```

---

## Repository File Index

| File | Description |
| :--- | :--- |
| [schema.sql](./schema.sql) | Pure MySQL 8.0+ InnoDB DDL: 10 normalized tables, `CHECK`/`UNIQUE` constraints, cascading & composite FKs, 5 secondary indexes |
| [seed.sql](./seed.sql) | Deterministic 7-day seed dataset: 2 cities, 3 theatres, 6 screens, 30 seats, 4 movies, 7 format variants, 26 shows, 3 customers, 4 bookings, 14 `show_seat` rows |
| [queries.sql](./queries.sql) | P1 row-count audit, P2 core theatre/date schedule query, 7-day rolling summary, live seat availability, and `EXPLAIN` index-usage proof |
| [DESIGN.md](./DESIGN.md) | Full entity-key matrix, step-by-step UNF to BCNF normalization proof, composite FK rationale, and indexing strategy |
| [docker-compose.yml](./docker-compose.yml) | Reproducible MySQL 8.0 container with automatic schema and seed initialization |
| [scripts/verify_queries.py](./scripts/verify_queries.py) | Zero-dependency Python standard-library `sqlite3` mirror for instant local verification |
| [README.md](./README.md) | Architecture overview, Mermaid diagrams, verified metrics, and quick-start guide |

---

<div align="center">
  <a href="https://github.com/iHarshalDawande">
    <img src="./assets/hrshl-mark.png" alt="hrshl." width="110" />
  </a>
  <br/>
  <sub>Built by <a href="https://github.com/iHarshalDawande">Harshal Dawande</a> · <a href="https://github.com/iHarshalDawande/portfolio-showcase-site">Portfolio</a> · MIT License</sub>
</div>
