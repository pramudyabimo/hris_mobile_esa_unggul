# HRIS Mobile — Prediksi Turnover & Retensi Karyawan

Aplikasi mobile **Human Resource Information System (HRIS)** untuk memantau data kepegawaian, memprediksi risiko turnover karyawan menggunakan **Random Forest**, dan mencatat tindak lanjut retensi.

Disusun oleh **Kelompok 3** — Mata Kuliah Pemrograman Mobile, Program Studi Teknik Informatika, Fakultas Ilmu Komputer, Universitas Esa Unggul (2026/2027).

## Struktur Repositori

- `hris_mobile_backend/` — Backend REST API (Python FastAPI, SQLAlchemy, PostgreSQL 17, `scikit-learn` `RandomForestClassifier`, dan sinkronisasi paralel Cloud Firestore).
- `hris_mobile_frontend/` — Aplikasi mobile & web Flutter (Material 3) yang terhubung ke REST API backend.

## Fitur Utama

- **Autentikasi Peran**: Login pengguna (`Admin Sistem`, `Staf HR`, `Manajer HR`) melalui `POST /api/auth/login`.
- **Dashboard Ringkasan**: Metrik jumlah karyawan, risiko tinggi, tindak lanjut retensi, risiko rendah, serta distribusi risiko dari database.
- **Data Karyawan & Pencarian**: Daftar karyawan dengan pencarian real-time berdasarkan nama atau ID (`GET /api/employees?q=`).
- **Prediksi Turnover (Random Forest)**: Estimasi probabilitas turnover (`Rendah`, `Sedang`, `Tinggi`), faktor peninjauan, dan hitung ulang model (`POST /api/predictions/{id}/recalculate`).
- **Tindak Lanjut Retensi**: Form pencatatan tindakan retensi yang disimpan ke PostgreSQL 17 dan disinkronkan secara paralel ke Cloud Firestore (`POST /api/follow-ups`).
- **Laporan HRIS**: Ringkasan karyawan, distribusi risiko, tindak lanjut, dan status koneksi database paralel.

## Menjalankan Backend (`hris_mobile_backend`)

1. Masuk ke folder backend, buat virtual environment, dan pasang dependensi:
   ```powershell
   cd hris_mobile_backend
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```
2. Salin `.env.example` menjadi `.env` lalu isi `DATABASE_URL` PostgreSQL 17 Anda:
   ```env
   DATABASE_URL=postgresql+psycopg://postgres:<password>@localhost:5432/hris_mobile_db
   ENABLE_FIRESTORE_SYNC=false
   FIREBASE_CREDENTIALS_PATH=serviceAccountKey.json
   ```
   *(Opsional: untuk mengaktifkan sinkronisasi paralel Cloud Firestore, taruh `serviceAccountKey.json` dari Firebase Console di `hris_mobile_backend/` dan ubah `ENABLE_FIRESTORE_SYNC=true`.)*
3. Inisialisasi database & data awal:
   ```powershell
   python scripts/init_db.py
   ```
4. Jalankan server FastAPI:
   ```powershell
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```

## Menjalankan Frontend (`hris_mobile_frontend`)

1. Masuk ke folder frontend dan unduh dependensi:
   ```powershell
   cd hris_mobile_frontend
   flutter pub get
   ```
2. Jalankan aplikasi:
   - **Android Emulator** (otomatis mengarah ke `http://10.0.2.2:8000`):
     ```powershell
     flutter run
     ```
   - **Chrome / Web** (otomatis mengarah ke `http://localhost:8000`):
     ```powershell
     flutter run -d chrome
     ```
   - **Perangkat Android Fisik** (ganti dengan IP lokal PC):
     ```powershell
     flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000
     ```

## Akun Demo

- **Staf HR**: `hr@hris.local` / `hr123`
- **Manajer HR**: `manajer@hris.local` / `manajer123`
- **Admin Sistem**: `admin@hris.local` / `admin123`

## Pengujian

- **Backend**:
  ```powershell
  cd hris_mobile_backend
  pytest -v
  ```
- **Frontend**:
  ```powershell
  cd hris_mobile_frontend
  flutter analyze
  flutter test
  ```
