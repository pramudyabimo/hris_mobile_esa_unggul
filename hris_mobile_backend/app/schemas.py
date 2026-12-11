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
