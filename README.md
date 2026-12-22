# Mini Project: Public Service Request Data Warehouse

Bangun data warehouse kecil dari data permohonan layanan (**simulasi**, bukan data nyata), mulai dari ingestion sampai tabel dimensi dan fact di PostgreSQL, lalu validasi dengan SQL.

## Isi repository

| Path | Isi |
|---|---|
| `docker-compose.yml` | PostgreSQL 16 + Adminer (sudah siap) |
| `data/service_requests_raw.csv` | sekitar 1.500 permohonan layanan tahun 2024 |
| `data/unit_mapping.csv` | daftar unit, termasuk perubahan nama |
| `scripts/load_staging.sh` | memuat kedua CSV ke staging (sudah siap) |
| `sql/00_staging.sql` | tabel staging (sudah siap) |
| `sql/01_clean.sql` … `04_validation.sql` | **dikerjakan peserta** |

## Mulai

```bash
git init && git add . && git commit -m "Starter"
docker compose up -d
./scripts/load_staging.sh
```

Berhasil kalau muncul `stg_service_requests 1500` dan `stg_unit_mapping 6`.

Kalau muncul `Permission denied`, jalankan dengan: `bash scripts/load_staging.sh`

Menjalankan file SQL:
```bash
docker compose exec -T db psql -U postgres -f /sql/01_clean.sql
```
Masuk ke psql: `docker compose exec db psql -U postgres`. Adminer: http://localhost:8080 (System PostgreSQL, Server `db`, user `postgres`, password `contoh123`).

## Tugas

| No | Tugas | Sesi | Output |
|---|---|---|---|
| 1 | Jalankan PostgreSQL dengan Docker Compose, buat repository Git dengan README | 3, 4 | container jalan, repository |
| 2 | Muat kedua CSV ke tabel staging dengan shell script | 2, 4 | **sudah disiapkan** |
| 3 | Bersihkan duplikat, NULL, dan penulisan status yang tidak konsisten di SQL | 6 | `sql/01_clean.sql` |
| 4 | Buat `dim_unit` dengan SCD Type 2 untuk unit yang berganti nama, dan `dim_service_type` | 5 | `sql/02_dim.sql` |
| 5 | Buat `fact_service_request` dengan deduplikasi dan measure `processing_days` | 6 | `sql/03_fact.sql` |
| 6 | Tulis 3 query validasi, lalu merge ke `main` lewat feature branch | 3, 5, 6 | `sql/04_validation.sql` |

Saran alur Git: buat branch `feature/dwh`, commit setiap tugas selesai, lalu merge ke `main`.

## Pengumpulan

Satu repository GitLab **publik** (milik masing-masing peserta) berisi Compose, shell script, SQL (clean, dimensi, fact), query validasi, dan README yang menjelaskan keputusan cleaning dan modeling.

- **Deadline:** Senin sebelum Sesi 7, pukul 23:59 WIB. Isi link repository GitLab di Google Sheets **Mini Project 1 Submission** (link ada di guideline), di baris nama masing-masing.
- **Presentasi:** 1 jam pertama Sesi 7, maksimal 10 menit per peserta (6–7 menit presentasi, 3–4 menit tanya jawab).
- **Terlambat:** nilai dikurangi 5 poin. Plagiat: nilai 0.

## Penilaian

Nilai akhir = presentasi dan tanya jawab 60% + repository 40%. Rubrik lengkap ada di **Mini Project 1 Guideline** (link dibagikan di grup kelas).

### Kriteria repository

| Kriteria | Indikator yang baik |
|---|---|
| Environment dan ingestion | container berjalan, data termuat ke staging lewat script yang bisa dijalankan ulang |
| Data cleaning | semua masalah data yang disisipkan terdeteksi dan ditangani di SQL, dengan alasan singkat |
| Dimensional model | tabel dimensi dan fact sesuai rancangan, termasuk SCD untuk unit yang berganti nama dan deduplikasi fact |
| Validasi dan Git | query validasi benar dan sesuai data, riwayat commit dan merge rapi |
