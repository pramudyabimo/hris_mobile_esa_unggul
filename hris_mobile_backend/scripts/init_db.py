"""Script inisialisasi database (PostgreSQL 17 / SQLite) dan data awal."""

import sys
from pathlib import Path

from sqlalchemy import create_engine, text

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from app.config import settings
from app.database import Base, SessionLocal, engine
from app.seed import seed_initial_data


def ensure_postgres_database() -> None:
    if not settings.database_url.startswith("postgresql"):
        return
    # Buat database target jika belum ada
    base_url, db_name = settings.database_url.rsplit("/", 1)
    admin_engine = create_engine(f"{base_url}/postgres", isolation_level="AUTOCOMMIT")
    with admin_engine.connect() as conn:
        exists = conn.execute(
            text("SELECT 1 FROM pg_database WHERE datname = :name"),
            {"name": db_name},
        ).scalar()
        if not exists:
            conn.execute(text(f'CREATE DATABASE "{db_name}"'))
            print(f"Database '{db_name}' berhasil dibuat.")


def main() -> None:
    ensure_postgres_database()
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        seed_initial_data(db)
        print("Tabel dan data awal berhasil diinisialisasi.")
    finally:
        db.close()


if __name__ == "__main__":
    main()
