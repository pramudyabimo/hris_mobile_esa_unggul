# HRIS Mobile Backend (`hris_mobile_backend`)

Backend REST API untuk aplikasi **HRIS Mobile (Prediksi Turnover & Retensi Karyawan menggunakan Random Forest)** menggunakan **Python FastAPI**, **PostgreSQL 17**, **scikit-learn**, dan dukungan sinkronisasi paralel ke **Cloud Firestore**.

## Persiapan & Instalasi

1. Buat virtual environment dan pasang dependensi:
   ```powershell
   cd hris_mobile_backend
   python -m venv .venv
   .\.venv\Scripts\Activate.ps1
   pip install -r requirements.txt
   ```

2. Konfigurasi `.env` (salin dari `.env.example`):
   ```powershell
   Copy-Item .env.example .env
   ```
   Sesuaikan `DATABASE_URL` dengan password PostgreSQL 17 Anda:
   ```env
   DATABASE_URL=postgresql+psycopg://postgres:<password>@localhost:5432/hris_mobile_db
   ```

3. *(Opsional — Sinkronisasi Paralel Cloud Firestore)*:
   - Unduh file kunci service account dari Firebase Console (`Project Settings > Service accounts > Generate new private key`).
   - Simpan sebagai `hris_mobile_backend/serviceAccountKey.json`.
   - Ubah `ENABLE_FIRESTORE_SYNC=true` pada `.env`.

4. Inisialisasi database & data awal:
   ```powershell
   python scripts/init_db.py
   ```

5. Jalankan server FastAPI:
   ```powershell
   uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
   ```

## Akun Demo Default
- **Staf HR**: `hr@hris.local` / `hr123` (atau username `staf.hr`)
- **Manajer HR**: `manajer@hris.local` / `manajer123`
- **Admin Sistem**: `admin@hris.local` / `admin123`

## Pengujian API
```powershell
pytest
```
