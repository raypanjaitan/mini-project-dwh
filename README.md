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
| `sql/01_clean.sql` | Audit dan cleaning data |
| `sql/02_dim.sql` | Dimensi unit (SCD Type 2) dan jenis layanan |
| `sql/03_fact.sql` | Fact permohonan layanan |
| `sql/04_validation.sql` | Tiga query validasi |
| `sql/05_test_fixture.sql` | Uji tambahan untuk CSV bawaan |
| `scripts/run_warehouse.sh` | Menjalankan seluruh pipeline |
| `tests/reference_check.py` | Perhitungan pembanding dari CSV tanpa database |

## Menjalankan project

Prasyarat: Docker Desktop (atau Docker Engine dengan Compose v2), Git,
serta Bash. Untuk pengguna Windows, buka **Git Bash** di folder project
setelah Docker Desktop berjalan. Repository lokal sudah memiliki branch
`main`, branch `feature/dwh`, dan riwayat commit; tidak perlu `git init` lagi.

```bash
docker compose up -d
docker compose ps
bash scripts/run_warehouse.sh
```

Skrip pipeline menjalankan ingestion, cleaning, modeling, dan tiga query
validasi. Staging berisi 1.500 baris permohonan dan 6 baris mapping.
Model warehouse dibangun ulang dalam satu transaksi; jika SQL gagal,
perubahan warehouse di-rollback. Staging dimuat sebelumnya secara terpisah.

Untuk menjalankan tahap satu per satu (selalu sesuai urutan):

```bash
bash scripts/load_staging.sh
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -1 -f /sql/01_clean.sql
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -1 -f /sql/02_dim.sql
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -1 -f /sql/03_fact.sql
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -f /sql/04_validation.sql
```

Disarankan menggunakan skrip pipeline agar fact dan dimensi dibangun ulang
secara atomik. Tahap dimensi menghapus fact lama karena ada foreign key;
tahap fact kemudian membangunnya kembali. Jangan menjalankan tahap dimensi
saja pada warehouse yang sedang dipakai.

### Memeriksa tabel dan hasil

- Adminer: http://localhost:8080
- System: PostgreSQL; Server: `db`; Username: `postgres`;
  Password: `contoh123`; Database: `postgres`.
- Masuk psql: `docker compose exec db psql -U postgres`
- Lihat tabel: `\dt`; keluar: `\q`.
- Uji otomatis tambahan untuk dataset bawaan:

```bash
docker compose exec -T db psql -U postgres -v ON_ERROR_STOP=1 -f /sql/05_test_fixture.sql
```

Jika berhasil, PostgreSQL menampilkan pesan `PASS`. Uji ini khusus untuk
CSV simulasi yang disediakan, bukan untuk dataset lain.

## Temuan dan keputusan cleaning

| Temuan pada staging | Keputusan | Alasan |
|---|---|---|
| 1.500 baris, 1.450 ID unik | Hilangkan 50 duplikat identik dengan SELECT DISTINCT setelah normalisasi | Mencegah permohonan dihitung dua kali |
| 9 variasi penulisan status | Gunakan LOWER(BTRIM(status)) menjadi selesai, diproses, ditolak | Menyatukan perbedaan kapitalisasi dan spasi |
| 206 baris date_completed kosong (198 permohonan unik) | Simpan sebagai NULL; jangan hapus baris dan jangan isi dengan nol | Permohonan masih diproses |
| Tanggal tersimpan sebagai TEXT | Konversi ke DATE | Memungkinkan operasi tanggal dan join sesuai periode |
| Tidak ada konflik antarbaris dengan ID yang sama | Jika konflik muncul di data baru, fact gagal dibangun dan data perlu diperiksa | Tidak ada timestamp pembaruan untuk memilih versi yang benar |

Status setelah cleaning: 1.129 selesai, 198 diproses, dan 123 ditolak.
Nilai kosong pada kolom wajib, status tidak dikenal, tanggal yang tidak valid,
serta tanggal penyelesaian sebelum tanggal diterima tidak dibuang diam-diam;
pipeline akan gagal agar kesalahan bisa diperbaiki.

## Rancangan dimensional model

Model menggunakan star schema dengan dua dimensi.

```text
dim_unit (1)                     dim_service_type (1)
  PK unit_key                      PK service_type_key
  unit_code                        service_type
  unit_name                                  |
  parent_unit                                |
  valid_from / valid_to                      |
  is_current                                 |
       |                                     |
       +------ fact_service_request (N) -----+
                 PK request_id
                 FK unit_key
                 FK service_type_key
                 date_received
                 date_completed
                 status
                 submission_channel
                 processing_days
```

- **Grain fact:** satu baris per permohonan layanan (`request_id`).
- **Surrogate key:** `unit_key` dan `service_type_key` merupakan ID
  numerik buatan database. `unit_code` adalah business key yang tetap
  meskipun nama unit berganti.
- **SCD Type 2:** perubahan nama U05 disimpan sebagai dua baris dengan
  surrogate key berbeda. Fact mengacu pada versi yang berlaku pada
  `date_received`, bukan selalu versi terbaru.

| Kode | Nama unit | Berlaku mulai | Berlaku sampai | Aktif | Jumlah fact |
|---|---|---|---|---|---:|
| U05 | Pusat Data dan Informasi | 2024-01-01 | 2024-06-30 | Tidak | 153 |
| U05 | Pusat Data dan Teknologi Informasi | 2024-07-01 | 9999-12-31 | Ya | 154 |

Total dim_unit = 6 versi dari 5 unit organisasi. Total dim_service_type = 5.
Tanggal awal dan akhir periode bersifat inklusif. Tanggal 9999-12-31 menandai
versi aktif. Periode yang tumpang tindih untuk kode unit yang sama ditolak.

- **Measure:** `processing_days = date_completed - date_received`
  (jumlah hari kalender). Status ditolak tetap memiliki durasi karena
  permohonannya sudah diputuskan. Untuk status diproses, durasinya NULL.
  AVG mengabaikan NULL; query menampilkan jumlah baris yang ikut dihitung.
- **Integritas:** primary key mencegah ID fact ganda; foreign key dan NOT NULL
  mencegah fact tanpa dimensi. Pencocokan menggunakan nama historis dan
  tanggal diterima; apabila tidak ada kecocokan, proses gagal, bukan membuang baris.
- **Strategi pemuatan:** full refresh sesuai cakupan mini project. Riwayat
  SCD berasal dari CSV mapping yang lengkap, bukan mekanisme pelacakan
  perubahan otomatis. Surrogate key hanya dijamin konsisten dalam satu
  hasil pemuatan; untuk produksi diperlukan strategi incremental dan key stabil.

## Hasil validasi yang diharapkan

Angka berikut dihitung secara independen dari kedua CSV menggunakan Python
(`python tests/reference_check.py`), **bukan hasil eksekusi PostgreSQL**.
Docker/PostgreSQL tidak tersedia di lingkungan penyusunan solusi, sehingga
jalankan pipeline dan uji fixture di komputer sendiri untuk mengonfirmasi.

### 1. Rekonsiliasi jumlah baris

| Staging | Clean | Fact | ID fact unik | Dibuang saat cleaning | Dibuang saat modeling |
|---:|---:|---:|---:|---:|---:|
| 1500 | 1450 | 1450 | 1450 | 50 | 0 |

### 2. Rata-rata processing_days per versi unit

| Unit | Permohonan | Berdurasi | Belum selesai | Rata-rata hari |
|---|---:|---:|---:|---:|
| Biro Umum | 450 | 391 | 59 | 6,96 |
| Biro Hukum | 190 | 163 | 27 | 6,82 |
| Biro Kepegawaian | 285 | 245 | 40 | 7,40 |
| Biro Keuangan | 218 | 193 | 25 | 7,03 |
| Pusat Data dan Informasi | 153 | 139 | 14 | 6,88 |
| Pusat Data dan Teknologi Informasi | 154 | 121 | 33 | 7,00 |

### 3. Rata-rata processing_days per jenis layanan

| Jenis layanan | Permohonan | Berdurasi | Belum selesai | Rata-rata hari |
|---|---:|---:|---:|---:|
| Legalisasi Dokumen | 298 | 257 | 41 | 3,05 |
| Pengaduan Layanan | 268 | 231 | 37 | 7,86 |
| Permohonan Data | 276 | 237 | 39 | 4,98 |
| Permohonan Informasi Publik | 305 | 265 | 40 | 6,78 |
| Rekomendasi Izin | 303 | 262 | 41 | 12,32 |

Kesimpulan: tidak ada permohonan unik yang seharusnya hilang saat
pemodelan. Rekomendasi Izin memiliki rata-rata durasi paling panjang pada
data simulasi, yaitu 12,32 hari. Temuan ini tidak menggambarkan kinerja
instansi nyata.

## Git dan pengumpulan

Riwayat repository lokal dibangun melalui branch `feature/dwh`, commit per
tahapan utama, lalu merge ke `main`. Periksa dengan:

```bash
git status
git branch
git log --oneline --graph --all
```

Setelah menguji dan memahami solusi, buat project GitLab kosong dengan
visibility **Public** menggunakan akun sendiri (jangan centang Initialize
repository with a README). Ganti URL contoh berikut dengan URL GitLab
milik Anda:

```bash
git remote add origin https://gitlab.com/USERNAME/mini-project-dwh.git
git push -u origin main
git push origin feature/dwh
```

Gunakan riwayat commit sebagai contoh alur kerja; buat commit tambahan
atas hasil pengujian dan perubahan Anda sendiri. Sebelum push publik,
pastikan dataset benar-benar simulasi dan tidak ada kredensial pribadi.
Password Compose bawaan hanya untuk pengembangan lokal. Link repository
GitLab publik harus dimasukkan sendiri ke Google Sheets submission kelas.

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
