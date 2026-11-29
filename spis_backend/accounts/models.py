# ─────────────────────────────────────────────
# apps/accounts/models.py
# Custom User model supporting all 6 roles
# ─────────────────────────────────────────────

from django.contrib.auth.models import AbstractUser
from django.db import models


# ─────────────────────────────────────────────
# Department
# ─────────────────────────────────────────────

class Department(models.Model):
    name = models.CharField(max_length=100)

    code = models.CharField(
        max_length=10,
        unique=True
    )

    hod = models.OneToOneField(
        'User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='hod_department',
        limit_choices_to={'role': 'hod'},
    )

    def __str__(self):
        return f"{self.code} - {self.name}"


# ─────────────────────────────────────────────
# Custom User
# ─────────────────────────────────────────────

class User(AbstractUser):

    class Role(models.TextChoices):
        ADMIN = 'admin', 'Admin'
        HOD = 'hod', 'Head of Department'
        PROCTOR = 'proctor', 'Proctor/Teacher'
        PROFESSOR = 'professor', 'Professor'
        STUDENT = 'student', 'Student'
        PARENT = 'parent', 'Parent'

    role = models.CharField(
        max_length=20,
        choices=Role.choices
    )

    phone = models.CharField(
        max_length=15,
        blank=True
    )

    profile_pic = models.ImageField(
        upload_to='profiles/',
        null=True,
        blank=True
    )

    department = models.ForeignKey(
        Department,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='members'
    )

    employee_id = models.CharField(
        max_length=20,
        blank=True
    )

    is_active = models.BooleanField(
        default=True
    )

    created_at = models.DateTimeField(
        auto_now_add=True
    )

    def __str__(self):
        name = self.get_full_name().strip()

        if name:
            return (
                f"{name} "
                f"({self.get_role_display()}) - "
                f"{self.username}"
            )

        return (
            f"{self.username} "
            f"({self.get_role_display()})"
        )

    @property
    def full_name(self):
        return self.get_full_name() or self.username


# ─────────────────────────────────────────────
# Proctor → Student Mapping
# ─────────────────────────────────────────────

class ProctorStudentMapping(models.Model):
    """
    Maps a proctor to their assigned students.
    """

    proctor = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='assigned_students',
        limit_choices_to={
            'role': User.Role.PROCTOR
        }
    )

    student = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='assigned_proctor',
        limit_choices_to={
            'role': User.Role.STUDENT
        }
    )

    assigned_at = models.DateTimeField(
        auto_now_add=True
    )

    class Meta:
        unique_together = (
            'proctor',
            'student'
        )

    def __str__(self):
        return (
            f"{self.proctor.full_name} "
            f"→ {self.student.full_name}"
        )


# ─────────────────────────────────────────────
# Parent → Student Mapping
# ─────────────────────────────────────────────

class ParentStudentMapping(models.Model):
    """
    Maps a parent to their child student.
    """

    parent = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='children',
        limit_choices_to={
            'role': User.Role.PARENT
        }
    )

    student = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='parents',
        limit_choices_to={
            'role': User.Role.STUDENT
        }
    )

    class Meta:
        unique_together = (
            'parent',
            'student'
        )

    def __str__(self):
        return (
            f"{self.parent.full_name} "
            f"→ {self.student.full_name}"
        )