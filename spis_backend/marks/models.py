import math
from decimal import Decimal
from django.db import models

from accounts.models import User
from attendance.models import Subject


# ============================================================
# SUBJECT MARK (Individual Exam Records)
# ============================================================

class SubjectMark(models.Model):
    class ExamType(models.TextChoices):
        IA1 = 'ia1', 'Internal Assessment 1'
        IA2 = 'ia2', 'Internal Assessment 2'
        IA3 = 'ia3', 'Internal Assessment 3'
        ASSIGNMENT = 'assignment', 'Assignment / Quiz'
        SEMESTER = 'semester', 'External / Semester Exam'
        LAB = 'lab', 'Lab Internal'
        VIVA = 'viva', 'Viva'

    student = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='subject_marks'
    )
    subject = models.ForeignKey(
        Subject,
        on_delete=models.CASCADE,
        related_name='marks'
    )
    exam_type = models.CharField(
        max_length=20,
        choices=ExamType.choices
    )
    semester = models.IntegerField()
    marks = models.DecimalField(max_digits=5, decimal_places=2)
    max_marks = models.DecimalField(max_digits=5, decimal_places=2, default=100)
    grade = models.CharField(max_length=5, blank=True)
    entered_by = models.ForeignKey(
        User,
        on_delete=models.SET_NULL,
        null=True,
        related_name='entered_marks'
    )
    entered_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('student', 'subject', 'exam_type', 'semester')
        ordering = ['semester', 'subject']

    def __str__(self):
        return f"{self.student.full_name} | {self.subject.code} | {self.exam_type}"

    def save(self, *args, **kwargs):
        if self.max_marks and self.max_marks > 0:
            percentage = (float(self.marks) / float(self.max_marks)) * 100
            if percentage >= 90:
                self.grade = 'O'
            elif percentage >= 80:
                self.grade = 'A+'
            elif percentage >= 70:
                self.grade = 'A'
            elif percentage >= 60:
                self.grade = 'B+'
            elif percentage >= 55:
                self.grade = 'B'
            elif percentage >= 50:
                self.grade = 'C'
            elif percentage >= 40:
                self.grade = 'P'
            else:
                self.grade = 'F'
        super().save(*args, **kwargs)


# ============================================================
# FINAL SUBJECT RESULT (VTU 25/25 & 15/10/25 + 2-Assignment Avg)
# ============================================================

class StudentSubjectResult(models.Model):
    """
    VTU CIE + SEE Auto-Calculation:
    - Pure Theory (has_lab=False):
          IA Scaled (25) = ((IA1 + IA2) / 80) * 25
          Assignment Avg (25) = (assignment1 + assignment2) / 2
          total_internal (CIE /50) = IA Scaled + Assignment Avg
    - Theory + Lab / IPCC (has_lab=True):
          IA Scaled (15) = ((IA1 + IA2) / 80) * 15
          Assignment Avg (10) = (assignment1 + assignment2) / 2
          Lab Internal (25)
          total_internal (CIE /50) = IA Scaled + Assignment Avg + Lab
    - External (SEE):
          external_raw (/100) -> external (/50) = ceil(external_raw / 2)
          total_marks (/100) = total_internal + external
          PASS requires: CIE >= 20, SEE Raw >= 35 (Scaled >= 18), Total >= 40
    """

    student = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='subject_results'
    )
    subject = models.ForeignKey(
        Subject,
        on_delete=models.CASCADE,
        related_name='student_results'
    )
    semester = models.IntegerField()

    has_lab = models.BooleanField(default=False)

    # Raw Internal Components
    ia1 = models.DecimalField(max_digits=5, decimal_places=2, default=0)           # Out of 40
    ia2 = models.DecimalField(max_digits=5, decimal_places=2, default=0)           # Out of 40
    assignment1 = models.DecimalField(max_digits=5, decimal_places=2, default=0)   # Out of 25 (theory) or 10 (lab)
    assignment2 = models.DecimalField(max_digits=5, decimal_places=2, default=0)   # Out of 25 (theory) or 10 (lab)
    assignment = models.DecimalField(max_digits=5, decimal_places=2, default=0)    # Auto-calculated average of assignment1 & assignment2
    lab_marks = models.DecimalField(max_digits=5, decimal_places=2, default=0)     # Out of 25 (if has_lab=True)
    ia_scaled = models.DecimalField(max_digits=5, decimal_places=2, default=0)     # Auto-scaled to 25 or 15

    # Total CIE (Out of 50)
    total_internal = models.DecimalField(max_digits=5, decimal_places=2, default=0)

    # External SEE (Raw /100 & Scaled /50)
    external_raw = models.DecimalField(max_digits=5, decimal_places=2, null=True, blank=True)
    external = models.DecimalField(max_digits=5, decimal_places=2, default=0)

    # Grand Total (/100), Grade & Result
    total_marks = models.DecimalField(max_digits=6, decimal_places=2, default=0)
    grade = models.CharField(max_length=5, blank=True, default='')
    grade_points = models.PositiveSmallIntegerField(default=0)
    result = models.CharField(max_length=10, default='PENDING')

    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        unique_together = ('student', 'subject', 'semester')
        ordering = ['student']

    def calculate_result(self):
        raw_ia_sum = max(0.0, min(80.0, float(self.ia1 or 0) + float(self.ia2 or 0)))
        max_asgn = 10.0 if self.has_lab else 25.0

        a1 = max(0.0, min(max_asgn, float(self.assignment1 or 0)))
        a2 = max(0.0, min(max_asgn, float(self.assignment2 or 0)))

        # Compute average of assignment1 and assignment2 (or preserve legacy single assignment if both are 0)
        if a1 > 0 or a2 > 0:
            asgn_part = (a1 + a2) / 2.0
        else:
            asgn_part = max(0.0, min(max_asgn, float(self.assignment or 0)))

        self.assignment = Decimal(str(round(asgn_part, 2)))

        if self.has_lab:
            # 15 (IA) + 10 (Assignment Avg) + 25 (Lab) = 50
            ia_part = (raw_ia_sum / 80.0) * 15.0
            lab_part = max(0.0, min(25.0, float(self.lab_marks or 0)))
            cie = min(50, math.ceil(ia_part + asgn_part + lab_part))
        else:
            # 25 (IA) + 25 (Assignment Avg) = 50
            ia_part = (raw_ia_sum / 80.0) * 25.0
            self.lab_marks = Decimal('0.00')
            cie = min(50, math.ceil(ia_part + asgn_part))

        self.ia_scaled = Decimal(str(round(ia_part, 2)))
        self.total_internal = Decimal(str(cie))

        # External SEE Handling (supports both external_raw /100 or direct external /50)
        if self.external_raw is not None:
            raw_see = max(0.0, min(100.0, float(self.external_raw)))
            scaled_see = math.ceil(raw_see / 2.0)
            self.external = Decimal(str(scaled_see))
        else:
            scaled_see = float(self.external or 0)
            raw_see = scaled_see * 2.0

        total = min(100.0, float(cie) + scaled_see)
        self.total_marks = Decimal(str(round(total, 2)))

        # If SEE hasn't been entered yet
        if self.external_raw is None and float(self.external or 0) == 0:
            self.result = 'ELIGIBLE' if cie >= 20 else 'SHORTAGE'
            self.grade = ''
            self.grade_points = 0
            return

        # VTU Dual Passing Rule: CIE >= 20, SEE >= 18/50 (35/100), Total >= 40
        if cie < 20 or scaled_see < 18 or total < 40:
            self.result = 'FAIL'
            self.grade = 'F'
            self.grade_points = 0
        else:
            self.result = 'PASS'
            if total >= 90:
                self.grade, self.grade_points = 'O', 10
            elif total >= 80:
                self.grade, self.grade_points = 'A+', 9
            elif total >= 70:
                self.grade, self.grade_points = 'A', 8
            elif total >= 60:
                self.grade, self.grade_points = 'B+', 7
            elif total >= 55:
                self.grade, self.grade_points = 'B', 6
            elif total >= 50:
                self.grade, self.grade_points = 'C', 5
            else:
                self.grade, self.grade_points = 'P', 4

    def save(self, *args, **kwargs):
        self.calculate_result()
        super().save(*args, **kwargs)

    def __str__(self):
        return (
            f"{self.student.full_name} | "
            f"{self.subject.code} | "
            f"{self.total_marks} | "
            f"{self.result}"
        )


# ============================================================
# SEMESTER RESULT
# ============================================================

class SemesterResult(models.Model):
    student = models.ForeignKey(
        User,
        on_delete=models.CASCADE,
        related_name='semester_results'
    )
    semester = models.IntegerField()
    sgpa = models.DecimalField(max_digits=4, decimal_places=2)
    cgpa_at_time = models.DecimalField(max_digits=4, decimal_places=2)
    total_credits = models.IntegerField(default=0)
    result = models.CharField(max_length=20, default='Pass')
    academic_year = models.CharField(max_length=10, blank=True)

    class Meta:
        unique_together = ('student', 'semester')
        ordering = ['semester']

    def __str__(self):
        return f"{self.student.full_name} | Sem {self.semester} | SGPA {self.sgpa}"