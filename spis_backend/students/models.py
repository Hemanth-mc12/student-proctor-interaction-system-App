from django.db import models
from accounts.models import User


class StudentProfile(models.Model):
    """
    Academic profile of a student.

    User information such as name, email and phone
    remains in accounts.User.
    Academic information is stored here.
    """

    user = models.OneToOneField(
        User,
        on_delete=models.CASCADE,
        related_name='student_profile',
        null=True,
        blank=True,
    )

    roll_number = models.CharField(
        max_length=30,
        blank=True,
        default='',
    )

    usn = models.CharField(
        max_length=30,
        unique=True,
        null=True,
        blank=True,
    )

    semester = models.PositiveSmallIntegerField(
        default=1,
    )

    section = models.CharField(
        max_length=10,
        blank=True,
        default='',
    )

    batch_year = models.PositiveIntegerField(
        default=2026,
    )

    date_of_birth = models.DateField(
        null=True,
        blank=True,
    )

    gender = models.CharField(
        max_length=20,
        blank=True,
        default='',
    )

    blood_group = models.CharField(
        max_length=10,
        blank=True,
        default='',
    )

    address = models.TextField(
        blank=True,
        default='',
    )

    parent_name = models.CharField(
        max_length=150,
        blank=True,
        default='',
    )

    parent_phone = models.CharField(
        max_length=20,
        blank=True,
        default='',
    )

    cgpa = models.DecimalField(
        max_digits=4,
        decimal_places=2,
        default=0.00,
    )

    created_at = models.DateTimeField(
        auto_now_add=True,
    )

    updated_at = models.DateTimeField(
        auto_now=True,
    )

    def __str__(self):
        if self.user:
            return f"{self.user.full_name} - {self.usn or self.roll_number}"
        return self.usn or self.roll_number or f"Student {self.id}"

    @property
    def full_name(self):
        return self.user.full_name if self.user else ''

    @property
    def email(self):
        return self.user.email if self.user else ''