# bookmyshow sql design

a BCNF-normalized MySQL 8.0 relational database schema for a movie-ticketing platform. it models cities, theatres, screens, physical seat layouts, movies, format variants, 7-day rolling schedules, bookings, and per-show seat states without double-booking or mismatched theatre/screen references.

ships with both a one-command Docker Compose MySQL 8.0 runner and a zero-dependency Python `sqlite3` mirror verifier (`scripts/verify_queries.py`).

## quick start

```bash
docker compose up -d
```

or verify locally with zero database setup:

```bash
python scripts/verify_queries.py
```

| command | purpose |
| :--- | :--- |
| `docker compose up -d` | starts MySQL 8.0 and auto-loads `schema.sql` and `seed.sql` |
| `python scripts/verify_queries.py` | runs P1, P2, 7-day rolling summary, seat availability, and FK audit on a local SQLite mirror |
| `mysql -u root -p < queries.sql` | runs all queries including `EXPLAIN` index proofs against MySQL |

## schema & integrity

10 InnoDB tables with surrogate primary keys, natural `UNIQUE` candidate keys, and `CHECK` constraints:

- **venue hierarchy:** `city` → `theatre` → `screen` → `seat_layout`
- **catalog:** `movie` → `language_format` (separates title metadata from `2D`, `3D`, `IMAX_2D` variants)
- **scheduling & inventory:** `movie_show`, `customer`, `booking`, `show_seat` (`AVAILABLE`, `LOCKED`, `BOOKED`)

`movie_show` carries `theatre_id` intentionally for fast reads, guarded by a **composite foreign key `(screen_id, theatre_id)`** referencing `screen(screen_id, theatre_id)`. a show can never point to a screen in another theatre.

```mermaid
erDiagram
  CITY ||--o{ THEATRE : "contains"
  THEATRE ||--o{ SCREEN : "has"
  SCREEN ||--o{ SEAT_LAYOUT : "defines"
  MOVIE ||--o{ LANGUAGE_FORMAT : "released_in"
  LANGUAGE_FORMAT ||--o{ MOVIE_SHOW : "scheduled_as"
  SCREEN ||--o{ MOVIE_SHOW : "hosts (screen_id, theatre_id)"
  MOVIE_SHOW ||--o{ SHOW_SEAT : "tracks"
  SEAT_LAYOUT ||--o{ SHOW_SEAT : "maps"
  CUSTOMER ||--o{ BOOKING : "places"
  BOOKING ||--o{ SHOW_SEAT : "reserves"
```

## indexing & performance

the core theatre-schedule query (P2) is backed by the composite B-tree index `idx_show_theatre_date_time (theatre_id, show_date, start_time)`. it filters directly on venue and date and returns rows in chronological display order without a filesort.

## verified dataset

| metric | count |
| :--- | :---: |
| normalized tables | 10 |
| cities / theatres / screens | 2 / 3 / 6 |
| physical seats (`seat_layout`) | 30 |
| movies / format variants | 4 / 7 |
| scheduled shows (7 consecutive dates) | 26 |
| customers / bookings / `show_seat` rows | 3 / 4 / 14 |
| foreign-key violations | 0 |

## files

| file | purpose |
| :--- | :--- |
| [schema.sql](./schema.sql) | MySQL 8.0+ InnoDB DDL with constraints, composite FKs, and indexes |
| [seed.sql](./seed.sql) | deterministic 7-day seed dataset (`2026-12-27` to `2027-01-02`) |
| [queries.sql](./queries.sql) | P1 counts, P2 schedule, 7-day summary, seat availability, and `EXPLAIN` |
| [DESIGN.md](./DESIGN.md) | full UNF → BCNF normalization proof and indexing rationale |
| [docker-compose.yml](./docker-compose.yml) | local MySQL 8.0 container setup |
| [scripts/verify_queries.py](./scripts/verify_queries.py) | stdlib Python SQLite mirror verifier |

## next

- scheduled TTL expiry cleanup for abandoned `LOCKED` seats
- monthly range partitioning on `movie_show`

## license

[MIT](./LICENSE)

---

<div align="center">
  <a href="https://github.com/iHarshalDawande">
    <img src="./assets/hrshl-mark.png" alt="hrshl." width="96" />
  </a>
</div>
