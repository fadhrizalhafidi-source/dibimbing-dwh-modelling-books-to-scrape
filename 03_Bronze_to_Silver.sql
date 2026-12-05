-- PART 3 | CLEANING BRONZE -> SILVER
-- Jalankan setelah validation Bronze berhasil.
-- Tidak mengubah atau menghapus data Bronze.

INSERT INTO silver.books_clean (
    upc, title, category, price_gbp, rating,
    stock_status, stock_quantity, image_url, book_url, scrape_date
)

-- SELECT DISTINCT menghilangkan duplikasi baris identik.
-- TRIM menghapus spasi di awal dan akhir teks.
-- NULLIF mengubah teks kosong menjadi NULL.

SELECT DISTINCT
    NULLIF(TRIM(upc), '') AS upc,
    NULLIF(TRIM(title), '') AS title,
    NULLIF(TRIM(category), '') AS category,

    -- Menghapus simbol pound dan mengubah harga menjadi numeric.
    CASE WHEN TRIM(price_text) ~ '^£[0-9]+[.][0-9]{2}$'
         THEN REPLACE(TRIM(price_text), '£', '')::NUMERIC(10, 2)
    END AS price_gbp,

    -- Mengubah rating dari teks menjadi angka 1-5.
    CASE TRIM(rating_label)
        WHEN 'One' THEN 1
        WHEN 'Two' THEN 2
        WHEN 'Three' THEN 3
        WHEN 'Four' THEN 4
        WHEN 'Five' THEN 5
    END AS rating,

    -- Mengambil status stok sebelum tanda kurung.
    NULLIF(TRIM(SPLIT_PART(availability_text, '(', 1)), '') AS stock_status,

    -- Mengambil jumlah stok dari teks availability.
    -- Jika Out of stock, jumlah stok adalah 0.
    CASE
        WHEN TRIM(availability_text) = 'Out of stock' THEN 0
        WHEN TRIM(availability_text) ~ '^(In stock|Out of stock) [(][0-9]+ available[)]$'
            THEN SPLIT_PART(SPLIT_PART(TRIM(availability_text), '(', 2), ' ', 1)::INTEGER
    END AS stock_quantity,

    NULLIF(TRIM(image_url), '') AS image_url,
    NULLIF(TRIM(book_url), '') AS book_url,

    -- Mengubah tipe data tanggal dari TEXT menjadi DATE.
    CASE WHEN TRIM(scrape_date) ~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
         THEN TRIM(scrape_date)::DATE
    END AS scrape_date

FROM bronze.books_raw;