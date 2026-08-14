# apps/attendance/models.py

from django.db import models
from accounts.models import User, Department


class Subject(models.Model):
    name        = models.CharField(max_length=100)
    code        = models.CharField(max_length=20, unique=True)
    semester    = models.IntegerField()
    department  = models.ForeignKey(Department, on_delete=models.CASCADE)
    professor   = models.ForeignKey(
        User, on_delete=models.SET_NULL, null=True,
        related_name='teaching_subjects',
        limit_choices_to={'role': 'professor'}
    )
    credits     = models.IntegerField(default=4)
    is_lab      = models.BooleanField(default=False)

    def __str__(self):
        return f"{self.code} - {self.name} (Sem {self.semester})"


class AttendanceSession(models.Model):
    """One class session taken by professor"""
    subject     = models.ForeignKey(Subject, on_delete=models.CASCADE, related_name='sessions')
    professor   = models.ForeignKey(User, on_delete=models.CASCADE, related_name='attendance_sessions')
    date        = models.DateField()
    hour        = models.IntegerField(default=1)  # 1st hour, 2nd hour, etc.
    topic       = models.CharField(max_length=200, blank=True)
    created_at  = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('subject', 'date', 'hour')
        ordering = ['-date', '-hour']

    def __str__(self):
        return f"{self.subject.code} | {self.date} | Hour {self.hour}"


class AttendanceRecord(models.Model):
    """Individual student attendance per session"""
    class Status(models.TextChoices):
        PRESENT = 'present', 'Present'
        ABSENT  = 'absent',  'Absent'
        LATE    = 'late',    'Late'
        OD      = 'od',      'On Duty'

    session     = models.ForeignKey(AttendanceSession, on_delete=models.CASCADE, related_name='records')
    student     = models.ForeignKey(User, on_delete=models.CASCADE, related_name='attendance_records')
    subject     = models.ForeignKey(Subject, on_delete=models.CASCADE)
    status      = models.CharField(max_length=10, choices=Status.choices, default=Status.ABSENT)
    marked_by   = models.ForeignKey(User, on_delete=models.SET_NULL, null=True,
                                     related_name='marked_attendance')
    remark      = models.CharField(max_length=200, blank=True)
    created_at  = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('session', 'student')
        ordering = ['-session__date']

    def __str__(self):
        return f"{self.student.full_name} | {self.subject.code} | {self.status}"

