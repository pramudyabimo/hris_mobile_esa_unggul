from datetime import datetime
from pydantic import BaseModel, Field


class LoginRequest(BaseModel):
    identifier: str = Field(..., min_length=1)
    password: str = Field(..., min_length=1)


class LoginResponse(BaseModel):
    username: str
    email: str
    full_name: str
    role: str
    message: str


class EmployeeOut(BaseModel):
    id: str
    name: str
    dept: str
    position: str
    tenure: str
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
    distribution: RiskDistribution


class FollowUpCreate(BaseModel):
    employee_code: str = Field(..., min_length=1)
    action_type: str = Field(..., min_length=1)
    responsible: str = Field(..., min_length=1)
    follow_up_date: str = Field(..., min_length=1)
    notes: str = ""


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


class ReportSummary(BaseModel):
    total_employees: int
    low_risk_count: int
    medium_risk_count: int
    high_risk_count: int
    total_follow_ups: int
    pending_follow_ups: int
    firestore_sync_enabled: bool
