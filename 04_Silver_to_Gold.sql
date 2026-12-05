-- PART 3 | LOADING SILVER -> GOLD
-- Jalankan setelah data Silver berhasil dibersihkan.

-- 1. dim_book
-- book_key dibuat otomatis oleh SERIAL.
INSERT INTO gold.dim_book (upc, title, image_url, book_url)
SELECT DISTINCT upc, title, image_url, book_url
FROM silver.books_clean
ORDER BY upc;


-- 2. dim_category
INSERT INTO gold.dim_category (category_name)
SELECT DISTINCT category
FROM silver.books_clean
ORDER BY category;


-- 3. dim_date
-- TO_CHAR membuat date_key dalam format YYYYMMDD.
-- EXTRACT mengambil tahun, kuartal, bulan, dan hari.
INSERT INTO gold.dim_date (
    date_key, full_date, year, quarter, month, day
)
SELECT DISTINCT
    TO_CHAR(scrape_date, 'YYYYMMDD')::INTEGER,
    scrape_date,
    EXTRACT(YEAR FROM scrape_date)::SMALLINT,
    EXTRACT(QUARTER FROM scrape_date)::SMALLINT,
    EXTRACT(MONTH FROM scrape_date)::SMALLINT,
    EXTRACT(DAY FROM scrape_date)::SMALLINT
FROM silver.books_clean;


-- 4. dim_availability
INSERT INTO gold.dim_availability (stock_status)
SELECT DISTINCT stock_status
FROM silver.books_clean
ORDER BY stock_status;


-- 5. fact_book
INSERT INTO gold.fact_book (
    book_key,
    date_key,
    category_key,
    availability_key,
    price_gbp,
    rating,
    stock_quantity
)
SELECT
    b.book_key,
    d.date_key,
    c.category_key,
    a.availability_key,
    s.price_gbp,
    s.rating,
    s.stock_quantity
FROM silver.books_clean s
LEFT JOIN gold.dim_book b
    ON s.upc = b.upc
LEFT JOIN gold.dim_date d
    ON s.scrape_date = d.full_date
LEFT JOIN gold.dim_category c
    ON s.category = c.category_name
LEFT JOIN gold.dim_availability a
    ON s.stock_status = a.stock_status;