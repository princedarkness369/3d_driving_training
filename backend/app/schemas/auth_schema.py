from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator, model_validator


class Input(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Output(BaseModel):
    model_config = ConfigDict(from_attributes=True)


class RegisterIn(Input):
    full_name: str = Field(min_length=3, max_length=120)
    email: EmailStr
    password: str = Field(min_length=6, max_length=72)
    phone: str | None = Field(default=None, pattern=r"^\+?[0-9]{7,15}$")
    role: Literal["Trainee", "Instructor"]
    # Trainee
    license_type: Literal["Private", "Public", "Heavy Truck", "Motorcycle"] | None = None
    national_id: str | None = Field(default=None, pattern=r"^[0-9]{6,20}$")
    # Instructor
    license_number: str | None = Field(default=None, min_length=3, max_length=40)
    experience_years: int = Field(default=0, ge=0, le=60)
    vehicle_plate: str | None = Field(default=None, max_length=25)
    invite_code: str | None = Field(default=None, max_length=100)

    @field_validator("password")
    @classmethod
    def _password_rules(cls, value: str) -> str:
        if len(value.encode()) > 72:
            raise ValueError("Password is too long")
        return value

    @model_validator(mode="after")
    def _role_fields(self):
        if self.role == "Instructor" and not self.license_number:
            raise ValueError("license_number is required for instructors")
        if self.role == "Trainee" and not self.license_type:
            raise ValueError("license_type is required for trainees")
        return self


class LoginIn(Input):
    email: EmailStr
    password: str = Field(min_length=1, max_length=72)


class UserOut(Output):
    user_id: int
    full_name: str
    email: str
    phone: str | None
    role: str


class TokenOut(Output):
    access_token: str
    token_type: str = "bearer"
    user: UserOut
