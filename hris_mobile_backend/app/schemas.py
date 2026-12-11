from datetime import datetime
from pydantic import BaseModel, Field


class LoginRequest(BaseModel):
    identifier: str = Field(..., min_length=1)
    password: str = Field(..., min_length=1)


class RegisterRequest(BaseModel):
    full_name: str = Field(..., min_length=2)
    email: str = Field(..., min_length=5)
    password: str = Field(..., min_length=6)
    role: str = Field(default="Staf HR", min_length=2)
    firebase_uid: str | None = None
    email_verified: bool = False


class FirebaseSyncRequest(BaseModel):
    uid: str = Field(..., min_length=1)
    email: str = Field(..., min_length=3)
    full_name: str = Field(..., min_length=1)
    role: str = Field(default="Staf HR", min_length=2)
    email_verified: bool = False


class LoginResponse(BaseModel):
    username: str
    email: str
    full_name: str
    role: str
    message: str
    uid: str | None = None
    email_verified: bool = True


class EmployeeCreate(BaseModel):
    employee_code: str = Field(..., min_length=3, max_length=32)
    name: str = Field(..., min_length=2, max_length=120)
    dept: str = Field(..., min_length=2, max_length=80)
    position: str = Field(..., min_length=2, max_length=100)
    tenure_months: int = Field(..., ge=0, le=600)
    overtime_hours: int = Field(default=10, ge=0, le=120)
    satisfaction_score: float = Field(default=3.5, ge=1.0, le=5.0)
    promotion_last_2yrs: bool = False


class EmployeeUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=120)
    dept: str | None = Field(default=None, min_length=2, max_length=80)
    position: str | None = Field(default=None, min_length=2, max_length=100)
    tenure_months: int | None = Field(default=None, ge=0, le=600)
    overtime_hours: int | None = Field(default=None, ge=0, le=120)
    satisfaction_score: float | None = Field(default=None, ge=1.0, le=5.0)
    promotion_last_2yrs: bool | None = None


class EmployeeOut(BaseModel):
    id: str
    name: str
    dept: str
    position: str
    tenure: str
    tenure_months: int
    risk: str
    risk_score: float
    risk_label: str
    factors: list[str]
    overtime_hours: int
    satisfaction_score: float
    promotion_last_2yrs: bool


class RiskDistribution(BaseModel):
    low_count: int
    medium_count: int
    high_count: int
    low_percent: float
    medium_percent: float
    high_percent: float


class DashboardSummary(BaseModel):
    total_employees: int
    high_risk_count: int
    follow_up_count: int
    low_risk_count: int
    unread_notifications: int = 0
    distribution: RiskDistribution


class FollowUpCreate(BaseModel):
    employee_code: str = Field(..., min_length=1)
    action_type: str = Field(..., min_length=1)
    responsible: str = Field(..., min_length=1)
    follow_up_date: str = Field(..., min_length=1)
    notes: str = ""


class FollowUpStatusUpdate(BaseModel):
    status: str = Field(..., pattern="^(Terjadwal|Proses|Selesai)$")


class FollowUpOut(BaseModel):
    id: int
    employee_code: str
    employee_name: str
    action_type: str
    responsible: str
    follow_up_date: str
    notes: str
    status: str
    created_at: datetime


class DeviceTokenRegister(BaseModel):
    user_email: str = Field(..., min_length=3)
    fcm_token: str = Field(..., min_length=10)
    platform: str = Field(default="android", max_length=32)


class NotificationSendRequest(BaseModel):
    title: str = Field(..., min_length=2, max_length=160)
    body: str = Field(..., min_length=2)
    category: str = Field(default="info", max_length=40)
    employee_code: str | None = None


class NotificationOut(BaseModel):
    id: int
    title: str
    body: str
    category: str
    employee_code: str | None
    is_read: bool
    created_at: datetime
    fcm_sent_count: int = 0


class ReportSummary(BaseModel):
    total_employees: int
    low_risk_count: int
    medium_risk_count: int
    high_risk_count: int
    total_follow_ups: int
    pending_follow_ups: int
    completed_follow_ups: int = 0
    total_notifications: int = 0
    firestore_sync_enabled: bool


# ---------------------------------------------------------------------------
# Master Data & Modul Admin Schemas
# ---------------------------------------------------------------------------


class DepartmentCreate(BaseModel):
    code: str = Field(..., min_length=2, max_length=20)
    name: str = Field(..., min_length=2, max_length=80)
    description: str = ""
    is_active: bool = True


class DepartmentUpdate(BaseModel):
    code: str | None = Field(default=None, min_length=2, max_length=20)
    name: str | None = Field(default=None, min_length=2, max_length=80)
    description: str | None = None
    is_active: bool | None = None


class DepartmentOut(BaseModel):
    id: int
    code: str
    name: str
    description: str
    is_active: bool
    employee_count: int = 0


class PositionCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=100)
    department_name: str = Field(..., min_length=2, max_length=80)
    level: str = Field(default="Staff", min_length=2, max_length=40)
    is_active: bool = True


class PositionUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    department_name: str | None = Field(default=None, min_length=2, max_length=80)
    level: str | None = Field(default=None, min_length=2, max_length=40)
    is_active: bool | None = None


class PositionOut(BaseModel):
    id: int
    name: str
    department_name: str
    level: str
    is_active: bool


class ActionTypeCreate(BaseModel):
    name: str = Field(..., min_length=2, max_length=100)
    description: str = ""
    default_priority: str = Field(default="Sedang", pattern="^(Rendah|Sedang|Tinggi)$")
    is_active: bool = True


class ActionTypeUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=100)
    description: str | None = None
    default_priority: str | None = Field(default=None, pattern="^(Rendah|Sedang|Tinggi)$")
    is_active: bool | None = None


class ActionTypeOut(BaseModel):
    id: int
    name: str
    description: str
    default_priority: str
    is_active: bool


class AdminUserCreate(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=120)
    email: str = Field(..., min_length=5, max_length=120)
    password: str = Field(..., min_length=6, max_length=100)
    role: str = Field(..., pattern="^(Admin Sistem|Staf HR|Manajer HR)$")


class AdminUserUpdate(BaseModel):
    full_name: str | None = Field(default=None, min_length=2, max_length=120)
    role: str | None = Field(default=None, pattern="^(Admin Sistem|Staf HR|Manajer HR)$")
    email_verified: bool | None = None


class AdminUserOut(BaseModel):
    id: int
    username: str
    email: str
    full_name: str
    role: str
    email_verified: bool


class ModelSettingUpdate(BaseModel):
    n_estimators: int = Field(..., ge=10, le=500)
    max_depth: int = Field(..., ge=2, le=20)
    high_risk_threshold: float = Field(..., ge=40.0, le=90.0)
    medium_risk_threshold: float = Field(..., ge=10.0, le=70.0)
    overtime_warning_hours: int = Field(..., ge=5, le=80)
    low_satisfaction_threshold: float = Field(..., ge=1.0, le=4.5)


class ModelSettingOut(BaseModel):
    n_estimators: int
    max_depth: int
    high_risk_threshold: float
    medium_risk_threshold: float
    overtime_warning_hours: int
    low_satisfaction_threshold: float
    updated_at: datetime


class FeatureImportanceOut(BaseModel):
    feature: str
    importance: float


class ModelInfoOut(BaseModel):
    algorithm: str
    accuracy: float
    precision: float
    recall: float
    f1_score: float
    train_samples: int
    test_samples: int
    n_estimators: int
    max_depth: int
    high_risk_threshold: float
    medium_risk_threshold: float
    overtime_warning_hours: int
    low_satisfaction_threshold: float
    feature_importances: list[FeatureImportanceOut]


class SimulationRequest(BaseModel):
    tenure_months: int = Field(..., ge=0, le=600)
    overtime_hours: int = Field(..., ge=0, le=120)
    satisfaction_score: float = Field(..., ge=1.0, le=5.0)
    promotion_last_2yrs: bool = False


class SimulationResponse(BaseModel):
    risk_score: float
    risk_label: str
    factors: list[str]
    recommendation: str
    high_risk_threshold: float
    medium_risk_threshold: float


class PredictionHistoryOut(BaseModel):
    id: int
    employee_code: str
    risk_score: float
    risk_label: str
    factors: list[str]
    predicted_at: datetime


class BatchRecalculateOut(BaseModel):
    recalculated_count: int
    high_risk_count: int
    medium_risk_count: int
    low_risk_count: int
    message: str


class AdminOverviewOut(BaseModel):
    departments_count: int
    positions_count: int
    action_types_count: int
    users_count: int
    employees_count: int
    follow_ups_count: int
    predictions_count: int
    notifications_count: int
    model_accuracy: float
    firestore_sync_enabled: bool
