-- Tugas 3: audit data sebelum cleaning.
-- Duplikat identik: 50 baris tambahan pada data simulasi.
SELECT request_id, COUNT(*) AS jumlah
FROM stg_service_requests
GROUP BY request_id
HAVING COUNT(*) > 1
ORDER BY request_id;

-- Variasi kapitalisasi dan spasi pada status.
SELECT status AS status_mentah, COUNT(*) AS jumlah
FROM stg_service_requests
GROUP BY status
ORDER BY status;

-- Periksa tanggal penyelesaian kosong sebelum memutuskan perlakuannya.
SELECT LOWER(BTRIM(status)) AS status_normal,
       COUNT(*) AS jumlah,
       COUNT(*) FILTER (WHERE NULLIF(BTRIM(date_completed), '') IS NULL) AS tanggal_kosong
FROM stg_service_requests
GROUP BY LOWER(BTRIM(status))
ORDER BY status_normal;

DROP TABLE IF EXISTS clean_service_requests;

CREATE TABLE clean_service_requests (
    request_id TEXT NOT NULL,
    unit_name TEXT NOT NULL,
    service_type TEXT NOT NULL,
    date_received DATE NOT NULL,
    date_completed DATE,
    status TEXT NOT NULL CHECK (status IN ('selesai', 'diproses', 'ditolak')),
    submission_channel TEXT NOT NULL,
    CHECK (date_completed IS NULL OR date_completed >= date_received),
    CHECK ((status = 'diproses' AND date_completed IS NULL)
        OR (status IN ('selesai', 'ditolak') AND date_completed IS NOT NULL))
);

-- DISTINCT membuang baris identik setelah normalisasi, bukan permohonan berbeda.
-- BTRIM dan LOWER menyatukan variasi penulisan status.
-- Tanggal kosong dipertahankan sebagai NULL (belum selesai), bukan diisi 0.
-- Casting DATE penting untuk perhitungan durasi dan pencocokan periode SCD.
-- Kolom wajib yang kosong / nilai invalid gagal saat insert, bukan diam-diam hilang.
INSERT INTO clean_service_requests
SELECT DISTINCT
    NULLIF(BTRIM(request_id), ''),
    NULLIF(BTRIM(unit_name), ''),
    NULLIF(BTRIM(service_type), ''),
    NULLIF(BTRIM(date_received), '')::DATE,
    NULLIF(BTRIM(date_completed), '')::DATE,
    NULLIF(LOWER(BTRIM(status)), ''),
    NULLIF(BTRIM(submission_channel), '')
FROM stg_service_requests;
