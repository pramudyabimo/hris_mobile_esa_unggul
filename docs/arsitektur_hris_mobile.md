# Perancangan Arsitektur Mobile Apps — HRIS Prediksi Turnover & Retensi Karyawan (Versi 2.0)

Dokumen ini mendokumentasikan arsitektur lengkap aplikasi **HRIS Mobile** (`hris_mobile_frontend` + `hris_mobile_backend`) untuk prediksi tingkat turnover karyawan menggunakan **Random Forest** dan manajemen tindak lanjut retensi, terhubung penuh dengan **PostgreSQL 17**, **Firebase Authentication** (Email/Password, Google Sign-In, Verifikasi Email, Reset Kata Sandi), **Firebase Cloud Messaging (FCM)**, serta penyimpanan dan pembacaan output real-time **Cloud Firestore** (`hris-mobile-2759a`).

---

## 1. Diagram Arsitektur Sistem

```mermaid
flowchart TB
    subgraph Client["Client Layer: hris_mobile_frontend (Flutter Android & Web)"]
        Auth["Login / Google Sign-In /\nDaftar Akun / Lupa Password"]
        Home["HRISHome (4 Tab + Notifikasi + Profil)"]
        FSView["Cloud Firestore Real-Time Output\n(StreamBuilder: Follow-Ups, Predictions,\nNotifications, User Profile)"]
        FCMClient["FCM + Local Notifications\n(Channel hris_alerts)"]
        ApiSvc["HttpHrisApiClient (REST JSON)"]

        Auth --> Home
        Home --> ApiSvc
        Home --> FSView
        Home --> FCMClient
    end

    subgraph Firebase["Firebase Services (Project: hris-mobile-2759a)"]
        FBAuth["Firebase Authentication\n(Email/Pass, Google, Verifikasi Email,\nReset Kata Sandi)"]
        FS[("Cloud Firestore\n(users, employees, turnover_predictions,\nretention_follow_ups, notifications,\ndevice_tokens)")]
        FCM["Firebase Cloud Messaging (FCM)"]
    end

    subgraph Server["Backend Layer: hris_mobile_backend (Python FastAPI 2.0)"]
        FastAPI["FastAPI REST Router (100% CRUD)\n(/api/auth, /api/dashboard, /api/employees,\n/api/predictions, /api/follow-ups,\n/api/notifications, /api/reports)"]
        RF["Random Forest Engine\n(scikit-learn RandomForestClassifier)"]
        Repo["SQLAlchemy Repository"]
        FBAdmin["FirestoreSyncService & FCM Push\n(firebase-admin)"]

        FastAPI --> RF
        FastAPI --> Repo
        FastAPI --> FBAdmin
    end

    subgraph PrimaryDB["Primary Relational Database"]
        PG[("PostgreSQL 17\n(hris_mobile_db)")]
    end

    Auth <--> FBAuth
    FSView <--> FS
    FCMClient <--> FCM
    ApiSvc <-->|"REST JSON over HTTP"| FastAPI
    Repo <--> PG
    FBAdmin --> FS
    FBAdmin --> FCM
```

---

## 2. Skema Basis Data (ERD)

```mermaid
erDiagram
    USERS {
        int id PK
        string username UK
        string email UK
        string password_hash
        string full_name
        string role
        string firebase_uid UK
        bool email_verified
    }
    EMPLOYEES {
        int id PK
        string employee_code UK
        string name
        string dept
        string position
        int tenure_months
        string tenure_label
        int overtime_hours
        float satisfaction_score
        bool promotion_last_2yrs
    }
    TURNOVER_PREDICTIONS {
        int id PK
        int employee_id FK
        float risk_score
        string risk_label
        json factors_json
        datetime predicted_at
    }
    RETENTION_FOLLOW_UPS {
        int id PK
        int employee_id FK
        string action_type
        string responsible
        string follow_up_date
        string notes
        string status
        datetime created_at
    }
    DEVICE_TOKENS {
        int id PK
        string user_email
        string fcm_token UK
        string platform
        datetime updated_at
    }
    NOTIFICATIONS {
        int id PK
        string title
        string body
        string category
        string employee_code
        bool is_read
        datetime created_at
    }

    EMPLOYEES ||--o{ TURNOVER_PREDICTIONS : has
    EMPLOYEES ||--o{ RETENTION_FOLLOW_UPS : receives
```
