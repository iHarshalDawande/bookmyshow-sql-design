#!/usr/bin/env python3
"""Zero-dependency local verifier for BookMyShow schema, seed data, and core P2 queries.

Mirrors the MySQL 8.0 schema and seed rows in an in-memory SQLite database so anyone
without a running MySQL server can verify row counts, referential integrity, and the
P2 theatre/date show-listing query cleanly.
"""
import re
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def extract_inserts(sql_text: str) -> list[str]:
    statements: list[str] = []
    for chunk in sql_text.split(";"):
        lines = [line for line in chunk.splitlines() if not line.strip().startswith("--")]
        stmt = "\n".join(lines).strip()
        if stmt.upper().startswith("INSERT INTO"):
            statements.append(stmt)
    return statements


def init_sqlite_mirror(conn: sqlite3.Connection) -> None:
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.executescript(
        """
        CREATE TABLE city (
          city_id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          state TEXT NOT NULL,
          country_code TEXT NOT NULL DEFAULT 'IN',
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          UNIQUE (name, state)
        );
        CREATE TABLE theatre (
          theatre_id INTEGER PRIMARY KEY AUTOINCREMENT,
          city_id INTEGER NOT NULL REFERENCES city(city_id) ON DELETE RESTRICT,
          name TEXT NOT NULL,
          address_line TEXT NOT NULL,
          postal_code TEXT NOT NULL,
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          UNIQUE (city_id, name)
        );
        CREATE TABLE screen (
          screen_id INTEGER PRIMARY KEY AUTOINCREMENT,
          theatre_id INTEGER NOT NULL REFERENCES theatre(theatre_id) ON DELETE CASCADE,
          screen_name TEXT NOT NULL,
          sound_system TEXT NOT NULL DEFAULT 'Dolby Atmos',
          total_seats INTEGER NOT NULL CHECK (total_seats > 0),
          UNIQUE (theatre_id, screen_name),
          UNIQUE (screen_id, theatre_id)
        );
        CREATE TABLE seat_layout (
          seat_id INTEGER PRIMARY KEY AUTOINCREMENT,
          screen_id INTEGER NOT NULL REFERENCES screen(screen_id) ON DELETE CASCADE,
          row_label TEXT NOT NULL,
          seat_number INTEGER NOT NULL CHECK (seat_number > 0),
          seat_category TEXT NOT NULL DEFAULT 'GOLD',
          is_accessible INTEGER NOT NULL DEFAULT 0,
          UNIQUE (screen_id, row_label, seat_number)
        );
        CREATE TABLE movie (
          movie_id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          duration_minutes INTEGER NOT NULL CHECK (duration_minutes > 0),
          certification TEXT NOT NULL DEFAULT 'UA',
          release_date TEXT NOT NULL,
          genre TEXT NOT NULL,
          synopsis TEXT,
          UNIQUE (title, release_date)
        );
        CREATE TABLE language_format (
          format_id INTEGER PRIMARY KEY AUTOINCREMENT,
          movie_id INTEGER NOT NULL REFERENCES movie(movie_id) ON DELETE CASCADE,
          language_name TEXT NOT NULL,
          projection_format TEXT NOT NULL DEFAULT '2D',
          UNIQUE (movie_id, language_name, projection_format)
        );
        CREATE TABLE movie_show (
          show_id INTEGER PRIMARY KEY AUTOINCREMENT,
          theatre_id INTEGER NOT NULL,
          screen_id INTEGER NOT NULL,
          format_id INTEGER NOT NULL REFERENCES language_format(format_id) ON DELETE RESTRICT,
          show_date TEXT NOT NULL,
          start_time TEXT NOT NULL,
          end_time TEXT NOT NULL,
          base_price_inr REAL NOT NULL CHECK (base_price_inr >= 0),
          status TEXT NOT NULL DEFAULT 'SCHEDULED',
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          CHECK (end_time > start_time),
          UNIQUE (screen_id, show_date, start_time),
          FOREIGN KEY (screen_id, theatre_id) REFERENCES screen (screen_id, theatre_id) ON DELETE CASCADE
        );
        CREATE INDEX idx_show_theatre_date_time ON movie_show (theatre_id, show_date, start_time);
        CREATE TABLE customer (
          customer_id INTEGER PRIMARY KEY AUTOINCREMENT,
          full_name TEXT NOT NULL,
          email TEXT NOT NULL UNIQUE,
          phone TEXT NOT NULL UNIQUE,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE booking (
          booking_id INTEGER PRIMARY KEY AUTOINCREMENT,
          booking_ref TEXT NOT NULL UNIQUE,
          customer_id INTEGER NOT NULL REFERENCES customer(customer_id) ON DELETE RESTRICT,
          show_id INTEGER NOT NULL REFERENCES movie_show(show_id) ON DELETE RESTRICT,
          total_amount REAL NOT NULL CHECK (total_amount >= 0),
          booking_status TEXT NOT NULL DEFAULT 'PENDING',
          booked_at TEXT DEFAULT CURRENT_TIMESTAMP
        );
        CREATE TABLE show_seat (
          show_seat_id INTEGER PRIMARY KEY AUTOINCREMENT,
          show_id INTEGER NOT NULL REFERENCES movie_show(show_id) ON DELETE CASCADE,
          seat_id INTEGER NOT NULL REFERENCES seat_layout(seat_id) ON DELETE RESTRICT,
          booking_id INTEGER REFERENCES booking(booking_id) ON DELETE SET NULL,
          seat_price_inr REAL NOT NULL CHECK (seat_price_inr >= 0),
          seat_status TEXT NOT NULL DEFAULT 'AVAILABLE',
          locked_until TEXT,
          UNIQUE (show_id, seat_id)
        );
        """
    )


def main() -> int:
    conn = sqlite3.connect(":memory:")
    init_sqlite_mirror(conn)

    seed_sql = (ROOT / "seed.sql").read_text(encoding="utf-8")
    for stmt in extract_inserts(seed_sql):
        # Convert MySQL boolean literals TRUE/FALSE for SQLite mirror
        sqlite_stmt = re.sub(r"\bTRUE\b", "1", stmt, flags=re.IGNORECASE)
        sqlite_stmt = re.sub(r"\bFALSE\b", "0", sqlite_stmt, flags=re.IGNORECASE)
        conn.execute(sqlite_stmt)
    conn.commit()

    # Check foreign keys explicitly
    fk_violations = conn.execute("PRAGMA foreign_key_check;").fetchall()
    assert not fk_violations, f"Foreign key violations found: {fk_violations}"

    print("=== P1 Verification: Row Counts ===")
    tables = ["city", "theatre", "screen", "seat_layout", "movie", "language_format", "movie_show", "customer", "booking", "show_seat"]
    for t in tables:
        cnt = conn.execute(f"SELECT COUNT(*) FROM {t}").fetchone()[0]
        print(f"  {t:<16} {cnt:>3}")

    print("\n=== P2 Core Query: Theatre 1 on 2026-12-27 ===")
    rows = conn.execute(
        """
        SELECT ms.start_time, ms.end_time, m.title, lf.language_name, lf.projection_format, sc.screen_name, ms.base_price_inr, ms.status
        FROM movie_show ms
        JOIN screen sc ON sc.screen_id = ms.screen_id
        JOIN language_format lf ON lf.format_id = ms.format_id
        JOIN movie m ON m.movie_id = lf.movie_id
        WHERE ms.theatre_id = ? AND ms.show_date = ? AND ms.status <> 'CANCELLED'
        ORDER BY ms.start_time ASC, m.title ASC
        """,
        (1, "2026-12-27"),
    ).fetchall()
    assert len(rows) == 5, f"Expected 5 shows on 2026-12-27 for theatre 1, got {len(rows)}"
    for r in rows:
        print(f"  {r[0]} - {r[1]} | {r[2]:<24} | {r[3]:<7} {r[4]:<7} | {r[5]:<14} | INR {r[6]:.0f} | {r[7]}")

    print("\n=== 7-Day Rolling Window Check (Theatre 1) ===")
    day_rows = conn.execute(
        """
        SELECT show_date, COUNT(*) FROM movie_show
        WHERE theatre_id = 1
        GROUP BY show_date
        ORDER BY show_date ASC
        """
    ).fetchall()
    assert len(day_rows) == 7, f"Expected 7 consecutive dates, got {len(day_rows)}"
    for d, cnt in day_rows:
        print(f"  {d}: {cnt} shows")

    print("\n=== Seat Availability Check (Show 1) ===")
    avail = conn.execute(
        """
        SELECT seat_status, COUNT(*) FROM show_seat WHERE show_id = 1 GROUP BY seat_status ORDER BY seat_status
        """
    ).fetchall()
    print("  " + ", ".join(f"{s}={c}" for s, c in avail))

    print("\nAll BookMyShow schema, seed, FK, and query checks passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
