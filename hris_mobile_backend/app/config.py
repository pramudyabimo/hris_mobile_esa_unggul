import os
from dotenv import load_dotenv

load_dotenv()


class Settings:
    """Konfigurasi runtime untuk hris_mobile_backend."""

    database_url: str = os.getenv(
        "DATABASE_URL",
        "sqlite:///./hris_mobile_local.db",
    )
    enable_firestore_sync: bool = (
        os.getenv("ENABLE_FIRESTORE_SYNC", "false").lower() == "true"
    )
    firebase_credentials_path: str = os.getenv(
        "FIREBASE_CREDENTIALS_PATH",
        "serviceAccountKey.json",
    )


settings = Settings()
