-- Tugas 2 (sudah disiapkan): tabel staging, semua kolom TEXT = data mentah apa adanya
SET client_min_messages = warning;
DROP TABLE IF EXISTS stg_service_requests;
CREATE TABLE stg_service_requests (
    request_id          TEXT,
    unit_name           TEXT,
    service_type        TEXT,
    date_received       TEXT,
    date_completed      TEXT,
    status              TEXT,
    submission_channel  TEXT
);

DROP TABLE IF EXISTS stg_unit_mapping;
CREATE TABLE stg_unit_mapping (
    unit_code    TEXT,
    unit_name    TEXT,
    parent_unit  TEXT,
    valid_from   TEXT,
    valid_to     TEXT
);
