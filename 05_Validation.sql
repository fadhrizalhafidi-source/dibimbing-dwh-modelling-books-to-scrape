-- cek tabel di bronze
SELECT COUNT(*) FROM bronze.books_raw;

SELECT * FROM bronze.books_raw LIMIT 10;

-- cek tabel di silver
SELECT COUNT(*) FROM silver.books_clean;

SELECT * FROM silver.books_clean LIMIT 10;


-- 1. Jumlah baris pada setiap tabel.
SELECT 'bronze.books_raw' AS table_name, COUNT(*) AS row_count FROM bronze.books_raw
UNION ALL
SELECT 'silver.books_clean', COUNT(*) FROM silver.books_clean
UNION ALL
SELECT 'gold.dim_book', COUNT(*) FROM gold.dim_book
UNION ALL
SELECT 'gold.dim_category', COUNT(*) FROM gold.dim_category
UNION ALL
SELECT 'gold.dim_date', COUNT(*) FROM gold.dim_date
UNION ALL
SELECT 'gold.dim_availability', COUNT(*) FROM gold.dim_availability
UNION ALL
SELECT 'gold.fact_book', COUNT(*) FROM gold.fact_book;


-- 2. cek gold.dim_book
SELECT * FROM gold.dim_book LIMIT 10;

-- 3. cek gold.dim_category
SELECT * FROM gold.dim_category LIMIT 10;

-- 4. cek gold.dim_date
SELECT * FROM gold.dim_date LIMIT 10;

-- 5. cek gold.dim_availability
SELECT * FROM gold.dim_availability LIMIT 10;

-- 6. cek gold.fact_book
SELECT * FROM gold.fact_book LIMIT 10;

