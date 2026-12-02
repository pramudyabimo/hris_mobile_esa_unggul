from dataclasses import dataclass
import numpy as np
from sklearn.ensemble import RandomForestClassifier


@dataclass
class PredictionResult:
    risk_score: float
    risk_label: str
    factors: list[str]


class TurnoverRandomForestModel:
    """Model Random Forest untuk mengestimasi risiko turnover karyawan."""

    def __init__(self) -> None:
        self._model = RandomForestClassifier(
            n_estimators=100,
            max_depth=6,
            random_state=42,
        )
        self._train_initial_model()

    def _train_initial_model(self) -> None:
        # Fitur: [tenure_months, overtime_hours, satisfaction_score (1-5), promotion_last_2yrs (0/1)]
        rng = np.random.default_rng(42)
        n_samples = 300
        tenure = rng.integers(3, 96, size=n_samples)
        overtime = rng.integers(0, 45, size=n_samples)
        satisfaction = rng.uniform(1.2, 4.9, size=n_samples)
        promoted = rng.integers(0, 2, size=n_samples)

        # Aturan probabilitas turnover sintetis untuk melatih Random Forest
        risk_signal = (
            (overtime / 45.0) * 0.40
            + ((5.0 - satisfaction) / 4.0) * 0.40
            + (1.0 - promoted) * 0.12
            + (np.clip(36 - tenure, 0, 36) / 36.0) * 0.15
        )
        labels = (risk_signal > 0.50).astype(int)

        features = np.column_stack([tenure, overtime, satisfaction, promoted])
        self._model.fit(features, labels)

    def predict(
        self,
        tenure_months: int,
        overtime_hours: int,
        satisfaction_score: float,
        promotion_last_2yrs: bool,
    ) -> PredictionResult:
        features = np.array(
            [
                [
                    float(tenure_months),
                    float(overtime_hours),
                    float(satisfaction_score),
                    1.0 if promotion_last_2yrs else 0.0,
                ]
            ]
        )
        prob_turnover = float(self._model.predict_proba(features)[0][1])
        score_percent = round(prob_turnover * 100.0, 1)

        if score_percent >= 60.0:
            label = "Tinggi"
        elif score_percent >= 35.0:
            label = "Sedang"
        else:
            label = "Rendah"

        factors: list[str] = []
        if overtime_hours >= 20:
            factors.append(f"Jam lembur tinggi ({overtime_hours} jam/bulan)")
        if satisfaction_score <= 3.0:
            factors.append(
                f"Skor kepuasan kerja rendah ({satisfaction_score:.1f}/5.0)"
            )
        if not promotion_last_2yrs and tenure_months >= 24:
            factors.append("Belum ada promosi dalam 2 tahun terakhir")
        if tenure_months < 24:
            factors.append("Masa kerja relatif baru (< 2 tahun)")
        if not factors:
            factors.append("Indikator masa kerja, lembur, dan kepuasan relatif stabil")
        factors.append("Konteks hasil perlu dikonfirmasi oleh HR")

        return PredictionResult(
            risk_score=score_percent,
            risk_label=label,
            factors=factors,
        )


turnover_model = TurnoverRandomForestModel()
