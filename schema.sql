-- BookMyShow Relational Database Schema (MySQL 8.0+)
-- Normalized through BCNF for 7-day rolling theatre schedule queries and seat-level bookings.

DROP DATABASE IF EXISTS bookmyshow;
CREATE DATABASE bookmyshow
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;
USE bookmyshow;

-- 1. Geography
CREATE TABLE city (
  city_id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name          VARCHAR(100) NOT NULL,
  state         VARCHAR(100) NOT NULL,
  country_code  CHAR(2)      NOT NULL DEFAULT 'IN',
  created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_city_name_state UNIQUE (name, state)
) ENGINE=InnoDB;

-- 2. Theatres & Screens
CREATE TABLE theatre (
  theatre_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  city_id       INT UNSIGNED NOT NULL,
  name          VARCHAR(150) NOT NULL,
  address_line  VARCHAR(255) NOT NULL,
  postal_code   VARCHAR(12)  NOT NULL,
  is_active     BOOLEAN      NOT NULL DEFAULT TRUE,
  created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_theatre_city_name UNIQUE (city_id, name),
  CONSTRAINT fk_theatre_city FOREIGN KEY (city_id)
    REFERENCES city (city_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE TABLE screen (
  screen_id       INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  theatre_id      INT UNSIGNED NOT NULL,
  screen_name     VARCHAR(50)  NOT NULL,
  sound_system    VARCHAR(60)  NOT NULL DEFAULT 'Dolby Atmos',
  total_seats     SMALLINT UNSIGNED NOT NULL,
  CONSTRAINT chk_screen_seats CHECK (total_seats > 0),
  CONSTRAINT uq_screen_theatre_name UNIQUE (theatre_id, screen_name),
  CONSTRAINT fk_screen_theatre FOREIGN KEY (theatre_id)
    REFERENCES theatre (theatre_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB;

-- 3. Physical Seat Layout (per screen)
CREATE TABLE seat_layout (
  seat_id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  screen_id       INT UNSIGNED NOT NULL,
  row_label       CHAR(2)      NOT NULL,
  seat_number     SMALLINT UNSIGNED NOT NULL,
  seat_category   ENUM('SILVER', 'GOLD', 'PLATINUM', 'RECLINER') NOT NULL DEFAULT 'GOLD',
  is_accessible   BOOLEAN      NOT NULL DEFAULT FALSE,
  CONSTRAINT chk_seat_number CHECK (seat_number > 0),
  CONSTRAINT uq_screen_seat UNIQUE (screen_id, row_label, seat_number),
  CONSTRAINT fk_seat_screen FOREIGN KEY (screen_id)
    REFERENCES screen (screen_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB;

-- 4. Movies & Language/Format Variants (BCNF separation from Show)
CREATE TABLE movie (
  movie_id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  title             VARCHAR(200) NOT NULL,
  duration_minutes  SMALLINT UNSIGNED NOT NULL,
  certification     ENUM('U', 'UA', 'A', 'S') NOT NULL DEFAULT 'UA',
  release_date      DATE         NOT NULL,
  genre             VARCHAR(100) NOT NULL,
  synopsis          TEXT         NULL,
  CONSTRAINT chk_movie_duration CHECK (duration_minutes > 0),
  CONSTRAINT uq_movie_title_release UNIQUE (title, release_date)
) ENGINE=InnoDB;

CREATE TABLE language_format (
  format_id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  movie_id          INT UNSIGNED NOT NULL,
  language_name     VARCHAR(50)  NOT NULL,
  projection_format ENUM('2D', '3D', 'IMAX_2D', 'IMAX_3D', '4DX') NOT NULL DEFAULT '2D',
  CONSTRAINT uq_movie_lang_format UNIQUE (movie_id, language_name, projection_format),
  CONSTRAINT fk_format_movie FOREIGN KEY (movie_id)
    REFERENCES movie (movie_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB;

-- 5. Scheduled Shows
-- theatre_id is intentionally indexed together with show_date for the core P2 schedule query;
-- to preserve strict BCNF without transitive dependency (screen_id -> theatre_id),
-- we keep the composite foreign key (screen_id, theatre_id) referencing screen(screen_id, theatre_id).
ALTER TABLE screen
  ADD CONSTRAINT uq_screen_id_theatre UNIQUE (screen_id, theatre_id);

CREATE TABLE movie_show (
  show_id         INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  theatre_id      INT UNSIGNED NOT NULL,
  screen_id       INT UNSIGNED NOT NULL,
  format_id       INT UNSIGNED NOT NULL,
  show_date       DATE         NOT NULL,
  start_time      TIME         NOT NULL,
  end_time        TIME         NOT NULL,
  base_price_inr  DECIMAL(8,2) NOT NULL,
  status          ENUM('SCHEDULED', 'HOUSEFULL', 'CANCELLED', 'COMPLETED') NOT NULL DEFAULT 'SCHEDULED',
  created_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_show_price CHECK (base_price_inr >= 0),
  CONSTRAINT chk_show_times CHECK (end_time > start_time),
  CONSTRAINT uq_screen_date_start UNIQUE (screen_id, show_date, start_time),
  CONSTRAINT fk_show_screen_theatre FOREIGN KEY (screen_id, theatre_id)
    REFERENCES screen (screen_id, theatre_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT fk_show_format FOREIGN KEY (format_id)
    REFERENCES language_format (format_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  -- Core composite index for P2: 7-day rolling schedule by theatre and date, ordered by start_time
  INDEX idx_show_theatre_date_time (theatre_id, show_date, start_time),
  INDEX idx_show_format_date (format_id, show_date)
) ENGINE=InnoDB;

-- 6. Customers & Bookings
CREATE TABLE customer (
  customer_id     INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  full_name       VARCHAR(120) NOT NULL,
  email           VARCHAR(190) NOT NULL,
  phone           VARCHAR(20)  NOT NULL,
  created_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_customer_email UNIQUE (email),
  CONSTRAINT uq_customer_phone UNIQUE (phone)
) ENGINE=InnoDB;

CREATE TABLE booking (
  booking_id      INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  booking_ref     CHAR(12)     NOT NULL,
  customer_id     INT UNSIGNED NOT NULL,
  show_id         INT UNSIGNED NOT NULL,
  total_amount    DECIMAL(10,2) NOT NULL,
  booking_status  ENUM('PENDING', 'CONFIRMED', 'CANCELLED', 'REFUNDED') NOT NULL DEFAULT 'PENDING',
  booked_at       TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT chk_booking_total CHECK (total_amount >= 0),
  CONSTRAINT uq_booking_ref UNIQUE (booking_ref),
  CONSTRAINT fk_booking_customer FOREIGN KEY (customer_id)
    REFERENCES customer (customer_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  CONSTRAINT fk_booking_show FOREIGN KEY (show_id)
    REFERENCES movie_show (show_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  INDEX idx_booking_customer_date (customer_id, booked_at),
  INDEX idx_booking_show_status (show_id, booking_status)
) ENGINE=InnoDB;

-- 7. Per-Show Seat Inventory & Booking Mapping
CREATE TABLE show_seat (
  show_seat_id    INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  show_id         INT UNSIGNED NOT NULL,
  seat_id         INT UNSIGNED NOT NULL,
  booking_id      INT UNSIGNED NULL,
  seat_price_inr  DECIMAL(8,2) NOT NULL,
  seat_status     ENUM('AVAILABLE', 'LOCKED', 'BOOKED') NOT NULL DEFAULT 'AVAILABLE',
  locked_until    DATETIME     NULL,
  CONSTRAINT chk_show_seat_price CHECK (seat_price_inr >= 0),
  CONSTRAINT uq_show_seat UNIQUE (show_id, seat_id),
  CONSTRAINT fk_show_seat_show FOREIGN KEY (show_id)
    REFERENCES movie_show (show_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT fk_show_seat_seat FOREIGN KEY (seat_id)
    REFERENCES seat_layout (seat_id)
    ON DELETE RESTRICT
    ON UPDATE CASCADE,
  CONSTRAINT fk_show_seat_booking FOREIGN KEY (booking_id)
    REFERENCES booking (booking_id)
    ON DELETE SET NULL
    ON UPDATE CASCADE,
  INDEX idx_show_seat_availability (show_id, seat_status)
) ENGINE=InnoDB;
