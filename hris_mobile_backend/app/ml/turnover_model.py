from dataclasses import dataclass

import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.metrics import accuracy_score, f1_score, precision_score, recall_score
from sklearn.model_selection import train_test_split


@dataclass
class ModelConfig:
    n_estimators: int = 100
    max_depth: int = 6
    high_risk_threshold: float = 60.0
    medium_risk_threshold: float = 35.0
    overtime_warning_hours: int = 20
    low_satisfaction_threshold: float = 3.0


@dataclass
class FeatureImportanceData:
    feature: str
    importance: float


@dataclass
class ModelMetrics:
    accuracy: float
    precision: float
    recall: float
    f1_score: float
    train_samples: int
    test_samples: int
    feature_importances: list[FeatureImportanceData]


@dataclass
class PredictionResult:
    risk_score: float
    risk_label: str
    factors: list[str]
    recommendation: str


class TurnoverRandomForestModel:
    """Model Random Forest untuk mengestimasi risiko turnover karyawan secara dinamis."""

    FEATURE_LABELS = [
        "Masa Kerja",
        "Jam Lembur",
        "Kepuasan Kerja",
        "Promosi 2 Tahun",
    ]

    def __init__(self, config: ModelConfig | None = None) -> None:
        self.config = config or ModelConfig()
        self._model = self._build_estimator()
        self.metrics: ModelMetrics = self._train_model()

    def _build_estimator(self) -> RandomForestClassifier:
        return RandomForestClassifier(
            n_estimators=self.config.n_estimators,
            max_depth=self.config.max_depth,
            random_state=42,
        )

    def _train_model(self) -> ModelMetrics:
        # Fitur: [tenure_months, overtime_hours, satisfaction_score (1-5), promotion_last_2yrs (0/1)]
        rng = np.random.default_rng(42)
        n_samples = 400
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
        noise = rng.normal(0.0, 0.03, size=n_samples)
        labels = ((risk_signal + noise) > 0.50).astype(int)

        features = np.column_stack([tenure, overtime, satisfaction, promoted])
        x_train, x_test, y_train, y_test = train_test_split(
            features,
            labels,
            test_size=0.2,
            random_state=42,
            stratify=labels,
        )

        self._model = self._build_estimator()
        self._model.fit(x_train, y_train)
        y_pred = self._model.predict(x_test)

        importances = [
            FeatureImportanceData(
                feature=label,
                importance=round(float(val) * 100.0, 1),
            )
            for label, val in zip(
                self.FEATURE_LABELS, self._model.feature_importances_
            )
        ]
        importances.sort(key=lambda item: item.importance, reverse=True)

        return ModelMetrics(
            accuracy=round(float(accuracy_score(y_test, y_pred)) * 100.0, 1),
            precision=round(
                float(precision_score(y_test, y_pred, zero_division=0)) * 100.0,
                1,
            ),
            recall=round(
                float(recall_score(y_test, y_pred, zero_division=0)) * 100.0,
                1,
            ),
            f1_score=round(
                float(f1_score(y_test, y_pred, zero_division=0)) * 100.0,
                1,
            ),
            train_samples=len(x_train),
            test_samples=len(x_test),
            feature_importances=importances,
        )

    def reconfigure(self, config: ModelConfig) -> ModelMetrics:
        """Perbarui hyperparameter/threshold dari Modul Admin lalu latih ulang model."""
        self.config = config
        self.metrics = self._train_model()
        return self.metrics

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

        if score_percent >= self.config.high_risk_threshold:
            label = "Tinggi"
            recommendation = (
                "Prioritaskan wawancara retensi 1-on-1 dalam 7 hari, evaluasi "
                "beban jam lembur, dan susun rencana perbaikan karier/kompensasi."
            )
        elif score_percent >= self.config.medium_risk_threshold:
            label = "Sedang"
            recommendation = (
                "Jadwalkan sesi check-in berkala dengan atasan langsung dan "
                "pantau keseimbangan beban kerja serta kepuasan karyawan."
            )
        else:
            label = "Rendah"
            recommendation = (
                "Pertahankan kondisi kerja saat ini, berikan apresiasi kinerja, "
                "dan lanjutkan program pengembangan karier reguler."
            )

        factors: list[str] = []
        if overtime_hours >= self.config.overtime_warning_hours:
            factors.append(f"Jam lembur tinggi ({overtime_hours} jam/bulan)")
        if satisfaction_score <= self.config.low_satisfaction_threshold:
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
            recommendation=recommendation,
        )


turnover_model = TurnoverRandomForestModel()
