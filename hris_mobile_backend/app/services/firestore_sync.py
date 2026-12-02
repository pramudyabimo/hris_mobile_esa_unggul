import logging
from pathlib import Path
from typing import Any

from ..config import settings

logger = logging.getLogger(__name__)


class FirestoreSyncService:
    """Sinkronisasi paralel ke Cloud Firestore ketika kredensial tersedia."""

    def __init__(self) -> None:
        self._client = None
        self._enabled = False
        self._init_client()

    @property
    def is_enabled(self) -> bool:
        return self._enabled

    def _init_client(self) -> None:
        if not settings.enable_firestore_sync:
            return
        cred_path = Path(settings.firebase_credentials_path)
        if not cred_path.exists():
            logger.warning(
                "ENABLE_FIRESTORE_SYNC=true tetapi file kredensial %s tidak ditemukan.",
                cred_path,
            )
            return
        try:
            import firebase_admin
            from firebase_admin import credentials, firestore

            if not firebase_admin._apps:
                cred = credentials.Certificate(str(cred_path))
                firebase_admin.initialize_app(cred)
            self._client = firestore.client()
            self._enabled = True
        except Exception as exc:  # pragma: no cover - defensive runtime guard
            logger.warning("Gagal inisialisasi Cloud Firestore: %s", exc)
            self._enabled = False

    def sync_document(
        self, collection: str, doc_id: str, payload: dict[str, Any]
    ) -> bool:
        """Menulis atau memperbarui dokumen secara paralel di Cloud Firestore."""
        if not self._enabled or self._client is None:
            return False
        try:
            self._client.collection(collection).document(doc_id).set(payload)
            return True
        except Exception as exc:  # pragma: no cover
            logger.warning("Gagal sync Firestore (%s/%s): %s", collection, doc_id, exc)
            return False


firestore_sync = FirestoreSyncService()
