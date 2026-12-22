-- Tugas 5: grain satu baris per request_id.
DROP TABLE IF EXISTS fact_service_request;

-- Jika satu request_id memiliki beberapa versi yang berbeda, tidak tersedia
-- timestamp update untuk menentukan versi yang benar. Hentikan agar data
-- tidak dipilih secara sembarang. Duplikat identik sudah dibuang saat cleaning.
DO $$
BEGIN
    IF EXISTS (
        SELECT request_id FROM clean_service_requests
        GROUP BY request_id HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Ditemukan request_id dengan isi berbeda; periksa data cleaning';
    END IF;
END;
$$;

CREATE TABLE fact_service_request (
    request_id TEXT PRIMARY KEY,
    unit_key BIGINT NOT NULL REFERENCES dim_unit (unit_key),
    service_type_key BIGINT NOT NULL REFERENCES dim_service_type (service_type_key),
    date_received DATE NOT NULL,
    date_completed DATE,
    status TEXT NOT NULL CHECK (status IN ('selesai', 'diproses', 'ditolak')),
    submission_channel TEXT NOT NULL,
    processing_days INTEGER GENERATED ALWAYS AS (date_completed - date_received) STORED,
    CHECK (processing_days IS NULL OR processing_days >= 0),
    CHECK ((status = 'diproses' AND date_completed IS NULL)
        OR (status IN ('selesai', 'ditolak') AND date_completed IS NOT NULL))
);

-- DISTINCT ON menegaskan grain fact. Guard di atas menjamin tidak ada
-- permohonan yang bertentangan untuk ID yang sama.
-- LEFT JOIN + NOT NULL: mapping yang tidak ditemukan tidak boleh hilang diam-diam.
-- Join dim_unit menggunakan nama historis DAN date_received, bukan is_current.
-- Jika lebih dari satu versi cocok, PRIMARY KEY fact membuat insert gagal.
INSERT INTO fact_service_request (
    request_id, unit_key, service_type_key, date_received,
    date_completed, status, submission_channel
)
SELECT
    c.request_id, u.unit_key, s.service_type_key, c.date_received,
    c.date_completed, c.status, c.submission_channel
FROM (
    SELECT DISTINCT ON (request_id) *
    FROM clean_service_requests
    ORDER BY request_id
) c
LEFT JOIN dim_unit u
    ON c.unit_name = u.unit_name
    AND c.date_received BETWEEN u.valid_from AND u.valid_to
LEFT JOIN dim_service_type s
    ON c.service_type = s.service_type;

-- PostgreSQL menghitung DATE - DATE dalam hari kalender.
-- Ditolak juga merupakan permohonan yang telah diputuskan, sehingga durasi
-- dihitung apabila date_completed tersedia. NULL tetap NULL (bukan 0).
CREATE INDEX fact_service_request_unit_idx ON fact_service_request (unit_key);
CREATE INDEX fact_service_request_service_idx ON fact_service_request (service_type_key);
