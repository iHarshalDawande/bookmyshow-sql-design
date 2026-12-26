# BookMyShow Relational Design & Normalization Proof

## 1. Problem Statement

Model a movie ticketing platform capable of serving a **7-day rolling schedule** for any selected theatre and date, listing all running movies, language/projection formats, screens, and show timings in chronological order — while also supporting physical seat layouts, per-show seat availability, and customer bookings without update, insertion, or deletion anomalies.

---

## 2. Entities & Keys

| Table | Primary Key | Natural / Candidate Key | Foreign Keys |
| :--- | :--- | :--- | :--- |
| `city` | `city_id` | `(name, state)` | — |
| `theatre` | `theatre_id` | `(city_id, name)` | `city_id → city` |
| `screen` | `screen_id` | `(theatre_id, screen_name)` | `theatre_id → theatre` |
| `seat_layout` | `seat_id` | `(screen_id, row_label, seat_number)` | `screen_id → screen` |
| `movie` | `movie_id` | `(title, release_date)` | — |
| `language_format` | `format_id` | `(movie_id, language_name, projection_format)` | `movie_id → movie` |
| `movie_show` | `show_id` | `(screen_id, show_date, start_time)` | `(screen_id, theatre_id) → screen`, `format_id → language_format` |
| `customer` | `customer_id` | `email`, `phone` | — |
| `booking` | `booking_id` | `booking_ref` | `customer_id → customer`, `show_id → movie_show` |
| `show_seat` | `show_seat_id` | `(show_id, seat_id)` | `show_id → movie_show`, `seat_id → seat_layout`, `booking_id → booking` |

---

## 3. Step-by-Step Normalization Proof (Unnormalized → BCNF)

### Unnormalized Form (UNF)
A single flat schedule/booking table would store repeating arrays and mixed concerns:

`UNF(theatre_name, city, state, screens[], movies[], languages[], formats[], show_dates[], show_timings[], seats[], customer_email, booking_ref, price)`

**Problems:** Repeating groups (`show_timings[]`, `seats[]`), massive redundancy across every show/seat, and severe insertion/update/deletion anomalies (e.g., cannot add a new movie or theatre before scheduling a show; renaming a movie requires updating thousands of booking rows).

---

### First Normal Form (1NF) — Atomic Values, No Repeating Groups
Flatten every repeating array so each cell holds a single atomic value and every row is uniquely identifiable:

- Separate `show_timings` into one row per `(screen, show_date, start_time)`.
- Separate `seats` into one row per `(show, row_label, seat_number)`.
- Eliminate CSV lists for languages/formats (one row per `(movie, language_name, projection_format)`).

**Check:** All attributes are scalar (`VARCHAR`, `INT`, `DATE`, `TIME`, `DECIMAL`, `ENUM`, `BOOLEAN`). **1NF satisfied.**

---

### Second Normal Form (2NF) — No Partial Dependencies on Composite Keys
In a flattened 1NF table with composite candidate key `(screen_id, show_date, start_time, seat_id)`:
- `duration_minutes`, `certification`, `genre` depend only on `movie_id` (partial dependency).
- `screen_name`, `sound_system`, `total_seats` depend only on `screen_id`.
- `row_label`, `seat_number`, `seat_category` depend only on `seat_id`.
- `base_price_inr`, `status` depend only on `(screen_id, show_date, start_time)` (`show_id`).

**Resolution:** Extract `movie`, `language_format`, `screen`, `seat_layout`, `movie_show`, and `show_seat` so every non-key attribute depends on the **whole** candidate key of its table. **2NF satisfied.**

---

### Third Normal Form (3NF) — No Transitive Dependencies
Within the 2NF tables, check for `Key → A → B` where `A` is not a candidate key:
- In `theatre`, `city_id → name, state, country_code` would be transitive.
  - **Resolution:** Extract `city(city_id, name, state, country_code)`.
- In `movie_show`, `format_id → movie_id → title, duration_minutes, certification`.
  - **Resolution:** Keep `movie` separate from `language_format`, and `movie_show` references only `format_id`.
- In `booking`, `customer_id → full_name, email, phone`.
  - **Resolution:** Extract `customer`.

**Check:** No non-prime attribute transitively depends on any primary key. **3NF satisfied.**

---

### Boyce-Codd Normal Form (BCNF) — Every Determinant Is a Superkey
For every non-trivial functional dependency `X → Y`, `X` must be a superkey:

| Table | Functional Dependencies | Superkey Check |
| :--- | :--- | :--- |
| `city` | `city_id → all`, `(name, state) → all` | Both determinants are candidate keys. |
| `theatre` | `theatre_id → all`, `(city_id, name) → all` | Both determinants are candidate keys. |
| `screen` | `screen_id → all`, `(theatre_id, screen_name) → all`, `(screen_id, theatre_id) → all` | All determinants are superkeys. |
| `seat_layout` | `seat_id → all`, `(screen_id, row_label, seat_number) → all` | Both are candidate keys. |
| `movie` | `movie_id → all`, `(title, release_date) → all` | Both are candidate keys. |
| `language_format` | `format_id → all`, `(movie_id, language_name, projection_format) → all` | Both are candidate keys. |
| `customer` | `customer_id → all`, `email → all`, `phone → all` | All are candidate keys. |
| `booking` | `booking_id → all`, `booking_ref → all` | Both are candidate keys. |
| `show_seat` | `show_seat_id → all`, `(show_id, seat_id) → all` | Both are candidate keys. |

#### Deliberate Physical Design Note on `movie_show.theatre_id`
Pure BCNF would omit `theatre_id` from `movie_show` because `screen_id → theatre_id`. However, the hot-path **P2 query** filters by `(theatre_id, show_date)` and sorts by `start_time`.
- Including `theatre_id` directly in `movie_show` enables a single covering B-tree index **`idx_show_theatre_date_time(theatre_id, show_date, start_time)`**, eliminating an extra `screen → theatre` join filter scan at read time.
- **Anomaly prevention:** A composite foreign key `FOREIGN KEY (screen_id, theatre_id) REFERENCES screen (screen_id, theatre_id)` guarantees at the database engine level that `movie_show.theatre_id` can **never** contradict `screen.theatre_id`.

---

## 4. Indexing Strategy

| Index | Table | Columns | Query Served |
| :--- | :--- | :--- | :--- |
| `idx_show_theatre_date_time` | `movie_show` | `(theatre_id, show_date, start_time)` | **P2 Core Query** & 7-day rolling schedule (avoids filesort on `start_time`) |
| `idx_show_format_date` | `movie_show` | `(format_id, show_date)` | Movie-first lookup ("Where is Interstellar IMAX playing today?") |
| `idx_show_seat_availability` | `show_seat` | `(show_id, seat_status)` | Fast count/selection of `AVAILABLE` seats per show |
| `idx_booking_customer_date` | `booking` | `(customer_id, booked_at)` | Customer booking history ordered by recency |
| `idx_booking_show_status` | `booking` | `(show_id, booking_status)` | Revenue and reconciliation per show |
