-- Tugas 5: fact_service_request
--   grain           : satu permohonan layanan
--   deduplikasi     : satu baris per request_id
--   foreign key     : unit_key (versi unit yang berlaku pada date_received), service_type_key
--   measure         : processing_days = date_completed - date_received (NULL jika belum selesai)

-- TODO
