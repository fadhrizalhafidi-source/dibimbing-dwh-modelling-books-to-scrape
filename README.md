# Books Data Warehouse

**Fadhrizal Hafidi Wibowo** | Data Engineer Bootcamp Batch 16 - Dibimbing

## Tujuan

Mengambil data katalog buku dari [Books to Scrape](https://books.toscrape.com/) dan membangun Data Warehouse menggunakan PostgreSQL. Notebook digunakan untuk mengambil raw data dan mengekspornya menjadi CSV. Data cleansing, perubahan data type, dedeplication, serta pembuatan Star Schema dilakukan di dalam database menggunakan SQL.

Data diambil satu kali. Tanggal awal scraping (WIB) dicatat sebagai atribut snapshot, bukan sebagai jadwal scraping rutin. Tanggal scraping dicatat karena bisa jadi terdapat perubahan data pada website, seperti harga dan stok buku.

## 1. Part 1 - Desain arsitektur

Database: `books_dw` terdiri dari  3 schema dan  7  tabel.

| Layer | Schema dan tabel | Keterangan |
|---|---|---|
| Raw / Bronze | `bronze.books_raw` | Landing data hasil scraping.  |
| Staging / Silver | `silver.books_clean` | cleansing, konversi data type dan data quality. |
| Data mart / Gold | `gold.dim_book` | Informasi buku, upc adalah identifier. |
| Data mart / Gold | `gold.dim_category` | Kategori buku. |
| Data mart / Gold | `gold.dim_date` | Tanggal pengambilan data. |
| Data mart / Gold | `gold.dim_availability` | Status ketersediaan buku. |
| Data mart / Gold | `gold.fact_book` | Harga, rating, dan jumlah stok. |


1.  Bronze menyimpan data **hasil scraping** dari website. Pada raw data, data harga masih berupa text yang memiliki simbol currency, rating masih berbentut text, dan informasi stok masih dalam bentuk kalimat.. 
2. Kemudian insert data ke Silver dengan query `INSERT INTO` dan query untuk data cleansing
3. Silver kemudian digunakan sebagai sumber pengisian dimensi dan fact pada Gold. Tidak ada foreign key antar-layer; foreign key diterapkan pada model Star Schema di Gold.

![Gold Star Schema](09_Gold_Star_Schema.png)

### Grain dan primary key

Grain fact adalah **satu buku per tanggal scraping**. Satu baris fact menyimpan nilai harga, rating, serta jumlah stok untuk buku tersebut pada waktu pengambilan data.

| Tabel | Primary key | Foreign key |
|---|---|---|
| bronze.books_raw | Tidak ada | Tidak ada |
| silver.books_clean | upc, scrape_date | Tidak ada |
| gold.dim_book | book_key | Tidak ada |
| gold.dim_category | category_key | Tidak ada |
| gold.dim_date | date_key | Tidak ada |
| gold.dim_availability | availability_key | Tidak ada |
| gold.fact_book | book_key, date_key | book_key, category_key, date_key, availability_key |

UPC merupakan business key dari website yang dipertahankan sebagai TEXT. Dim book, category dan availability memakai surrogate key integer yang dibuat otomatis oleh PostgreSQL (SERIAL). Date key menggunakan YYYYMMDD. Fact memiliki composite primary key (book_key, date_key) dan empat foreign key yang menjaga relasi dengan dimensi.

## 2. Runbook


| Step | File atau tindakan | Koneksi |
|---|---|---|
| 1 | `00_Scrape_Books_Raw.ipynb` | Python/Jupyter |
| 2 | `01_Create_Database.sql` | neondb |
| 3 | `02_Create_Tables.sql` | books_dw |
| 4 | `03_VALIDATION_Schema.sql` | books_dw |
| 5 | Import `books_raw.csv` ke bronze.books_raw melalui pgAdmin | books_dw |
| 6 | `04_VALIDATION_Bronze.sql` | books_dw |
| 7 | `05_Bronze_to_Silver.sql` | books_dw |
| 8 | `06_Silver_to_Gold.sql` | books_dw |
| 9 | `07_VALIDATION_Data_Mart.sql` | books_dw |


## 3. Scraping raw data

Scraping data dari website menggunakan notebook python `00_Scrape_Books_Raw.ipynb` yang dijalankan di jupyter local.

![scraping](preview_hasil_scraping.png)



## 4. Part 2 - Implementasi database

### setup

- create database

```sql
CREATE DATABASE books_dw;
```


- Create schema dengan medallion architecture
- Kimball data modelling dibuat pada schema / gold medal

```sql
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
```


**Screenshot Part 2:**

- Database books_dw pada Object Explorer.
- 3 schema dan 7 tabelnya.

![schema](schema_books_dw.png)

![tables](cek_tabel.png)

- Diagram ERD dari database aktual (hasil ERD dari P.

![erd gold](erd_fact_dim_table.png)

## 5. Part 3 - load and transform data

### Step A - Import CSV ke Bronze

Step A - Import CSV ke Bronze

-  Di pgAdmin, buka `books_dw > Schemas > bronze > Tables > books_raw`.
- Klik kanan tabel books_raw, pilih Import/Export Data.
- Pilih mode **Import** dan file `books_raw.csv` yang baru dihasilkan notebook.
- Atur opsi CSV:

| Opsi | Nilai |
|---|---|
| Filename | Path file books_raw.csv |
| Format | csv |
| Encoding | UTF8 |
| Header | Yes |
| Delimiter | koma (,) |
| Quote | tanda petik ganda (") |
| Escape | tanda petik ganda (") |
| Columns | Seluruh 9 kolom dalam urutan DDL |

- Klik OK / Import dan tunggu sampai proses selesai. Jangan melakukan import file yang sama dua kali.

```sql
SELECT COUNT(*) FROM bronze.books_raw;

SELECT * FROM bronze.books_raw LIMIT 10;
```

- total rows tabel di bronze :

![rows bronze](total_rows_bronze.png)

- preview tabel bronze

![preview bronze](preview_bronze.png)

### Step B - Cleaning di Silver (staging)

```sql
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
```


| Raw (Bronze) | Clean (Silver) | Tipe Silver / cara cleaning |
|---|---|---|
| upc, title, category | upc, title, category | TEXT; TRIM, NULLIF |
| price_text | price_gbp | NUMERIC(10,2); REPLACE simbol £, cast |
| rating_label | rating | SMALLINT; CASE mengubah One-Five menjadi 1-5 |
| availability_text | stock_status | TEXT; SPLIT_PART, mengambil status |
| availability_text | stock_quantity | INTEGER; SPLIT_PART, mengambil angka |
| image_url, book_url | image_url, book_url | TEXT; TRIM, NULLIF |
| scrape_date | scrape_date | DATE; cast dari YYYY-MM-DD |

Contoh: nilai mentah £51.77, Three dan In stock (22 available) menjadi price_gbp 51.77, rating 3, stock_status In stock serta stock_quantity 22. Jika status Out of stock tidak memiliki jumlah, jumlah stok menjadi 0. Nilai yang formatnya tidak sesuai tidak diisi dengan angka sembarang.


```sql
SELECT COUNT(*) FROM silver.books_clean;
SELECT * FROM silver.books_clean LIMIT 10;
```

Jumlah yang diharapkan: 1.000 buku valid. Jika terjadi error, hentikan, jalankan `ROLLBACK;` pada Query Tool bila transaksi masih terbuka, dan periksa penyebab error. Jangan melanjutkan ke Gold sebelum Silver berhasil.
total rows tabel di silver :

![rows silver](total_rows_silver.png)

- preview tabel silver

![preview silver](preview_silver.png)

### Step C - Load data mart Gold

Pembuatan key pada dim table dilakukan secara otomatis melalui SERIAL, kecuali date_key yang dihasilkan dari tanggal. Fact table tidak boleh memiliki dimension key yang kosong atau tidak terdaftar pada dim table.

```sql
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
```

## Validasi Final

- Total rows pada setiap tabel

![total rows all tables](total_rows_each_tables.png)

- preview gold.dim_book

![preview_gold_dim_book](preview_gold_dim_book.png)

- preview gold.dim_category

![preview_gold_dim_category](preview_gold_dim_category.png)

- preview gold.dim_date

![preview_gold_dim_date](preview_gold_dim_date.png)

- preview gold.dim_availability

![preview_gold_dim_availability](preview_gold_dim_availability.png)

- preview gold.fact_book

![preview_gold_fact_book](preview_gold_fact_book.png)




