-- Opsional, bukan bagian dari tiga query validasi tugas.
-- Uji otomatis untuk dataset simulasi bawaan. Akan gagal jika dataset berubah.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM stg_service_requests) <> 1500
      OR (SELECT COUNT(*) FROM stg_unit_mapping) <> 6
      OR (SELECT COUNT(*) FROM clean_service_requests) <> 1450
      OR (SELECT COUNT(*) FROM dim_unit) <> 6
      OR (SELECT COUNT(DISTINCT unit_code) FROM dim_unit) <> 5
      OR (SELECT COUNT(*) FROM dim_service_type) <> 5
      OR (SELECT COUNT(*) FROM fact_service_request) <> 1450
    THEN
        RAISE EXCEPTION 'Jumlah baris tidak sesuai fixture';
    END IF;

    IF (SELECT COUNT(*) FROM fact_service_request WHERE status = 'selesai') <> 1129
      OR (SELECT COUNT(*) FROM fact_service_request WHERE status = 'ditolak') <> 123
      OR (SELECT COUNT(*) FROM fact_service_request WHERE status = 'diproses') <> 198
      OR (SELECT COUNT(*) FROM fact_service_request WHERE processing_days IS NULL) <> 198
    THEN
        RAISE EXCEPTION 'Normalisasi status atau perlakuan NULL tidak sesuai fixture';
    END IF;

    IF (SELECT COUNT(*) FROM dim_unit WHERE unit_code = 'U05') <> 2
      OR NOT EXISTS (
          SELECT 1 FROM dim_unit WHERE unit_code = 'U05'
            AND unit_name = 'Pusat Data dan Informasi'
            AND valid_from = DATE '2024-01-01' AND valid_to = DATE '2024-06-30'
            AND NOT is_current
      )
      OR NOT EXISTS (
          SELECT 1 FROM dim_unit WHERE unit_code = 'U05'
            AND unit_name = 'Pusat Data dan Teknologi Informasi'
            AND valid_from = DATE '2024-07-01' AND valid_to = DATE '9999-12-31'
            AND is_current
      )
    THEN
        RAISE EXCEPTION 'Versi SCD unit U05 tidak sesuai fixture';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM clean_service_requests c
        LEFT JOIN fact_service_request f ON f.request_id = c.request_id
        LEFT JOIN dim_unit u ON u.unit_key = f.unit_key
        LEFT JOIN dim_service_type s ON s.service_type_key = f.service_type_key
        WHERE f.request_id IS NULL
           OR u.unit_name IS DISTINCT FROM c.unit_name
           OR s.service_type IS DISTINCT FROM c.service_type
           OR NOT (c.date_received BETWEEN u.valid_from AND u.valid_to)
           OR f.date_received IS DISTINCT FROM c.date_received
           OR f.date_completed IS DISTINCT FROM c.date_completed
           OR f.status IS DISTINCT FROM c.status
           OR f.submission_channel IS DISTINCT FROM c.submission_channel
           OR f.processing_days IS DISTINCT FROM (c.date_completed - c.date_received)
    ) THEN
        RAISE EXCEPTION 'Fact tidak merepresentasikan permohonan clean dengan benar';
    END IF;

    IF (SELECT COUNT(*) FROM fact_service_request f JOIN dim_unit u
        ON f.unit_key = u.unit_key
        WHERE u.unit_code = 'U05' AND NOT u.is_current) <> 153
      OR (SELECT COUNT(*) FROM fact_service_request f JOIN dim_unit u
        ON f.unit_key = u.unit_key
        WHERE u.unit_code = 'U05' AND u.is_current) <> 154
    THEN
        RAISE EXCEPTION 'Jumlah fact per versi U05 salah';
    END IF;

    RAISE NOTICE 'PASS: jumlah baris, status, NULL, SCD dan seluruh fact sesuai fixture.';
END;
$$;
