# apps/marks/models.py

from django.db import models
from accounts.models import User
from attendance.models import Subject


class SubjectMark(models.Model):
    """Marks for each subject per student per semester"""
    class ExamType(models.TextChoices):
        IA1      = 'ia1',      'Internal Assessment 1'
        IA2      = 'ia2',      'Internal Assessment 2'
        IA3      = 'ia3',      'Internal Assessment 3'
        SEMESTER = 'semester', 'Semester Exam'
        LAB      = 'lab',      'Lab Exam'
        VIVA     = 'viva',     'Viva'

    student     = models.ForeignKey(User, on_delete=models.CASCADE, related_name='subject_marks')
    subject     = models.ForeignKey(Subject, on_delete=models.CASCADE, related_name='marks')
    exam_type   = models.CharField(max_length=20, choices=ExamType.choices)
    semester    = models.IntegerField()
    marks       = models.DecimalField(max_digits=5, decimal_places=2)
    max_marks   = models.DecimalField(max_digits=5, decimal_places=2, default=100)
    grade       = models.CharField(max_length=5, blank=True)
    entered_by  = models.ForeignKey(User, on_delete=models.SET_NULL, null=True,
                                     related_name='entered_marks')
    entered_at  = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('student', 'subject', 'exam_type', 'semester')
        ordering = ['semester', 'subject']

    def __str__(self):
        return f"{self.student.full_name} | {self.subject.code} | {self.exam_type}"

    def save(self, *args, **kwargs):
        # Auto-assign grade
        pct = float(self.marks) / float(self.max_marks) * 100
        if pct >= 90:   self.grade = 'O'
        elif pct >= 80: self.grade = 'A+'
        elif pct >= 70: self.grade = 'A'
        elif pct >= 60: self.grade = 'B+'
        elif pct >= 55: self.grade = 'B'
        elif pct >= 50: self.grade = 'C'
        elif pct >= 40: self.grade = 'P'
        else:           self.grade = 'F'
        super().save(*args, **kwargs)


class SemesterResult(models.Model):
    """Aggregated semester result: SGPA, CGPA"""
    student       = models.ForeignKey(User, on_delete=models.CASCADE, related_name='semester_results')
    semester      = models.IntegerField()
    sgpa          = models.DecimalField(max_digits=4, decimal_places=2)
    cgpa_at_time  = models.DecimalField(max_digits=4, decimal_places=2)
    total_credits = models.IntegerField(default=0)
    result        = models.CharField(max_length=20, default='Pass')  # Pass/Fail/Detained
    academic_year = models.CharField(max_length=10, blank=True)  # e.g. "2023-24"

    class Meta:
        unique_together = ('student', 'semester')
        ordering = ['semester']

    def __str__(self):
        return f"{self.student.full_name} | Sem {self.semester} | SGPA {self.sgpa}"
