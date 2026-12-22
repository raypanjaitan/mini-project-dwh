-- Tugas 6: tiga query validasi.
-- 1. Rekonsiliasi jumlah baris. Staging -> clean membuang duplikat; clean ->
-- fact semestinya tidak kehilangan data. Expected: 1500 / 1450 / 1450.
WITH counts AS (
    SELECT
        (SELECT COUNT(*) FROM stg_service_requests) AS staging,
        (SELECT COUNT(*) FROM clean_service_requests) AS clean,
        (SELECT COUNT(*) FROM fact_service_request) AS fact,
        (SELECT COUNT(DISTINCT request_id) FROM fact_service_request) AS fact_unique_id
)
SELECT staging, clean, fact, fact_unique_id,
       staging - clean AS dibuang_saat_cleaning,
       clean - fact AS dibuang_saat_modeling
FROM counts;

-- 2. Rata-rata per versi unit (nama historis tidak tercampur).
-- AVG mengabaikan NULL; jumlah yang menjadi penyebut ditampilkan eksplisit.
SELECT u.unit_code, u.unit_name, u.valid_from, u.valid_to,
       COUNT(f.request_id) AS jumlah_permohonan,
       COUNT(f.processing_days) AS jumlah_berdurasi,
       COUNT(f.request_id) - COUNT(f.processing_days) AS jumlah_belum_selesai,
       ROUND(AVG(f.processing_days), 2) AS rata_rata_hari
FROM dim_unit u
LEFT JOIN fact_service_request f ON u.unit_key = f.unit_key
GROUP BY u.unit_key, u.unit_code, u.unit_name, u.valid_from, u.valid_to
ORDER BY u.unit_code, u.valid_from;

-- 3. Rata-rata per jenis layanan, dengan penyebut yang sama seperti query 2.
SELECT s.service_type,
       COUNT(f.request_id) AS jumlah_permohonan,
       COUNT(f.processing_days) AS jumlah_berdurasi,
       COUNT(f.request_id) - COUNT(f.processing_days) AS jumlah_belum_selesai,
       ROUND(AVG(f.processing_days), 2) AS rata_rata_hari
FROM dim_service_type s
LEFT JOIN fact_service_request f ON s.service_type_key = f.service_type_key
GROUP BY s.service_type_key, s.service_type
ORDER BY s.service_type;
