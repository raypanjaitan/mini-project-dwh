-- Tugas 4: dimensional modeling.
-- Mini project ini full refresh. Hapus fact terlebih dahulu karena foreign key
-- mengacu pada dimensi. Jalankan semua SQL dalam satu transaksi (lihat README).
DROP TABLE IF EXISTS fact_service_request;
DROP TABLE IF EXISTS dim_unit;
DROP TABLE IF EXISTS dim_service_type;

CREATE TABLE dim_unit (
    unit_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    unit_code TEXT NOT NULL,
    unit_name TEXT NOT NULL,
    parent_unit TEXT NOT NULL,
    valid_from DATE NOT NULL,
    valid_to DATE NOT NULL,
    is_current BOOLEAN GENERATED ALWAYS AS (valid_to = DATE '9999-12-31') STORED,
    UNIQUE (unit_code, valid_from),
    CHECK (valid_from <= valid_to)
);

-- SCD Type 2: business key unit_code tetap, surrogate key berbeda tiap versi.
-- Periode bersifat inklusif; tanggal 9999-12-31 menandakan versi aktif.
INSERT INTO dim_unit (unit_code, unit_name, parent_unit, valid_from, valid_to)
SELECT DISTINCT
    NULLIF(BTRIM(unit_code), ''),
    NULLIF(BTRIM(unit_name), ''),
    NULLIF(BTRIM(parent_unit), ''),
    NULLIF(BTRIM(valid_from), '')::DATE,
    NULLIF(BTRIM(valid_to), '')::DATE
FROM stg_unit_mapping
ORDER BY 1, 4;

-- Cegah dua versi untuk unit yang sama berlaku pada waktu yang sama.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM dim_unit a JOIN dim_unit b
          ON a.unit_code = b.unit_code AND a.unit_key < b.unit_key
         AND a.valid_from <= b.valid_to AND b.valid_from <= a.valid_to
    ) THEN
        RAISE EXCEPTION 'Periode SCD dim_unit tumpang tindih';
    END IF;
END;
$$;

CREATE UNIQUE INDEX dim_unit_one_current ON dim_unit (unit_code) WHERE is_current;

CREATE TABLE dim_service_type (
    service_type_key BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    service_type TEXT NOT NULL UNIQUE
);

INSERT INTO dim_service_type (service_type)
SELECT DISTINCT service_type
FROM clean_service_requests
ORDER BY service_type;
