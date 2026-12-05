-- PART 2 | SETUP
-- Buat schema dan tabel kosong.

CREATE SCHEMA bronze;
CREATE SCHEMA silver;
CREATE SCHEMA gold;

-- 1. Bronze: data raw hasil scraping.
CREATE TABLE bronze.books_raw (
    upc TEXT,
    title TEXT,
    category TEXT,
    price_text TEXT,
    rating_label TEXT,
    availability_text TEXT,
    image_url TEXT,
    book_url TEXT,
    scrape_date TEXT
);

-- 2. Silver: staging untuk data yang sudah dibersihkan.
-- Primary key memastikan satu buku hanya memiliki satu baris per tanggal scraping.
CREATE TABLE silver.books_clean (
    upc TEXT NOT NULL,
    title TEXT NOT NULL,
    category TEXT NOT NULL,
    price_gbp NUMERIC(10, 2) NOT NULL CHECK (price_gbp > 0),
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    stock_status TEXT NOT NULL CHECK (stock_status IN ('In stock', 'Out of stock')),
    stock_quantity INTEGER NOT NULL CHECK (stock_quantity >= 0),
    image_url TEXT NOT NULL,
    book_url TEXT NOT NULL,
    scrape_date DATE NOT NULL,
    PRIMARY KEY (upc, scrape_date),
    UNIQUE (book_url, scrape_date),
    -- Status stok harus sesuai dengan jumlah stok.
    CHECK (
        (stock_status = 'In stock' AND stock_quantity > 0)
        OR (stock_status = 'Out of stock' AND stock_quantity = 0)
    )
);

-- 3. Gold: data mart berbentuk Star Schema (empat dimensi).
-- SERIAL mengisi surrogate key secara otomatis ketika data dimasukkan.

CREATE TABLE gold.dim_book (
    book_key SERIAL PRIMARY KEY,
    upc TEXT NOT NULL UNIQUE,
    title TEXT NOT NULL,
    image_url TEXT NOT NULL,
    book_url TEXT NOT NULL UNIQUE
);

CREATE TABLE gold.dim_category (
    category_key SERIAL PRIMARY KEY,
    category_name TEXT NOT NULL UNIQUE
);

-- Date key menggunakan format YYYYMMDD, misalnya 20261205.
CREATE TABLE gold.dim_date (
    date_key INTEGER PRIMARY KEY,
    full_date DATE NOT NULL UNIQUE,
    year SMALLINT NOT NULL,
    quarter SMALLINT NOT NULL,
    month SMALLINT NOT NULL,
    day SMALLINT NOT NULL
);

CREATE TABLE gold.dim_availability (
    availability_key SERIAL PRIMARY KEY,
    stock_status TEXT NOT NULL UNIQUE CHECK (stock_status IN ('In stock', 'Out of stock'))
);

-- 4. Gold: fact table. Grain = satu buku per tanggal scraping.
-- 4 foreign key menghubungkan fact dengan masing-masing dimensi.
CREATE TABLE gold.fact_book (
    book_key INTEGER NOT NULL REFERENCES gold.dim_book (book_key),
    date_key INTEGER NOT NULL REFERENCES gold.dim_date (date_key),
    category_key INTEGER NOT NULL REFERENCES gold.dim_category (category_key),
    availability_key INTEGER NOT NULL REFERENCES gold.dim_availability (availability_key),
    price_gbp NUMERIC(10, 2) NOT NULL CHECK (price_gbp > 0),
    rating SMALLINT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    stock_quantity INTEGER NOT NULL CHECK (stock_quantity >= 0),
    PRIMARY KEY (book_key, date_key)
);

