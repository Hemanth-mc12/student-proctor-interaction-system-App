import math
from django.db import models
from django.utils import timezone
from accounts.models import User, Department


def haversine_distance_meters(lat1, lon1, lat2, lon2):
    """Calculate exact distance in meters between two GPS coordinates."""
    R = 6371000.0  # Earth radius in meters
    phi1 = math.radians(float(lat1))
    phi2 = math.radians(float(lat2))
    d_phi = math.radians(float(lat2) - float(lat1))
    d_lambda = math.radians(float(lon2) - float(lon1))

    a = (
        math.sin(d_phi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2.0) ** 2
    )
    c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
    return round(R * c, 2)


class Subject(models.Model):
    name = models.CharField(max_length=100)
    code = models.CharField(max_length=20, unique=True)
    semester = models.IntegerField()
    section = models.CharField(max_length=10, blank=True, default='')
    department = models.ForeignKey(
        Department, on_delete=models.CASCADE, related_name='subjects'
    )
    professor = models.ForeignKey(
        User,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='teaching_subjects',
        limit_choices_to={'role': 'professor'},
    )
    credits = models.IntegerField(default=4)
    is_lab = models.BooleanField(default=False)

    def __str__(self):
        section_text = f" - Section {self.section}" if self.section else ""
        return f"{self.code} - {self.name} (Sem {self.semester}{section_text})"


class AttendanceSession(models.Model):
    """One class session taken by professor."""

    subject = models.ForeignKey(
        Subject, on_delete=models.CASCADE, related_name='sessions'
    )
    professor = models.ForeignKey(
        User, on_delete=models.CASCADE, related_name='attendance_sessions'
    )
    date = models.DateField()
    hour = models.IntegerField(default=1)
    topic = models.CharField(max_length=200, blank=True)

    # --- Geofencing Fields ---
    is_geo_active = models.BooleanField(default=False)
    latitude = models.FloatField(null=True, blank=True)
    longitude = models.FloatField(null=True, blank=True)
    radius_meters = models.PositiveIntegerField(default=50)
    geo_expires_at = models.DateTimeField(null=True, blank=True)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('subject', 'date', 'hour')
        ordering = ['-date', '-hour']

    @property
    def is_geo_open(self):
        if not self.is_geo_active or self.latitude is None or self.longitude is None:
            return False
        if self.geo_expires_at and timezone.now() > self.geo_expires_at:
            return False
        return True

    def __str__(self):
        return f"{self.subject.code} | {self.subject.section} | {self.date} | Hour {self.hour}"


class AttendanceRecord(models.Model):
    """Individual student attendance per session."""

    class Status(models.TextChoices):
        PRESENT = 'present', 'Present'
        ABSENT = 'absent', 'Absent'
        LATE = 'late', 'Late'
        OD = 'od', 'On Duty'

    session = models.ForeignKey(
        AttendanceSession, on_delete=models.CASCADE, related_name='records'
    )
    student = models.ForeignKey(
        User, on_delete=models.CASCADE, related_name='attendance_records'
    )
    subject = models.ForeignKey(Subject, on_delete=models.CASCADE)
    status = models.CharField(
        max_length=10, choices=Status.choices, default=Status.ABSENT
    )
    marked_by = models.ForeignKey(
        User, on_delete=models.SET_NULL, null=True, related_name='marked_attendance'
    )
    remark = models.CharField(max_length=200, blank=True)

    # --- Geo Check-in Audit Fields ---
    geo_verified = models.BooleanField(default=False)
    checkin_latitude = models.FloatField(null=True, blank=True)
    checkin_longitude = models.FloatField(null=True, blank=True)
    distance_meters = models.FloatField(null=True, blank=True)

    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('session', 'student')
        ordering = ['-session__date']

    def __str__(self):
        return f"{self.student.full_name} | {self.subject.code} | {self.status}"