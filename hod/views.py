# apps/hod/views.py

from rest_framework import permissions
from rest_framework.views import APIView
from rest_framework.response import Response
from django.shortcuts import get_object_or_404

from accounts.models import (
    User,
    Department,
    ProctorStudentMapping,
)

from attendance.models import AttendanceRecord

from marks.models import (
    SemesterResult,
    SubjectMark,
)

from students.models import StudentProfile


# ═════════════════════════════════════════════
# HOD PERMISSION
# ═════════════════════════════════════════════

class IsHOD(permissions.BasePermission):
    """
    Allow access only to authenticated HOD users.
    """

    def has_permission(self, request, view):

        return (
            request.user
            and request.user.is_authenticated
            and request.user.role == 'hod'
        )


# ═════════════════════════════════════════════
# HOD DASHBOARD
# ═════════════════════════════════════════════

class HODDashboardView(APIView):
    """
    Complete department overview for HOD.

    Returns:

    - Department name
    - Total students
    - Total proctors
    - Total professors
    - Average CGPA
    - Low attendance count
    - Low attendance students
    - Proctor-wise student count
    """

    permission_classes = [
        IsHOD
    ]

    def get(self, request):

        # ─────────────────────────────────────
        # GET HOD DEPARTMENT
        # ─────────────────────────────────────

        dept = request.user.department

        if not dept:

            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=400
            )

        # ─────────────────────────────────────
        # DEPARTMENT USERS
        # ─────────────────────────────────────

        students = User.objects.filter(
            department=dept,
            role='student'
        )

        proctors = User.objects.filter(
            department=dept,
            role='proctor'
        )

        professors = User.objects.filter(
            department=dept,
            role='professor'
        )

        # ═════════════════════════════════════
        # AVERAGE CGPA
        # ═════════════════════════════════════
        #
        # IMPORTANT:
        # StudentProfile does NOT have a
        # department field.
        #
        # StudentProfile -> user -> department
        #
        # Therefore:
        #
        # user__department=dept
        #
        # ═════════════════════════════════════

        profiles = StudentProfile.objects.filter(
            user__department=dept
        )

        avg_cgpa = 0.0

        if profiles.exists():

            valid_cgpas = []

            for profile in profiles:

                try:

                    if profile.cgpa is not None:

                        valid_cgpas.append(
                            float(profile.cgpa)
                        )

                except (TypeError, ValueError):

                    continue

            if valid_cgpas:

                avg_cgpa = round(
                    sum(valid_cgpas)
                    / len(valid_cgpas),
                    2
                )

        # ═════════════════════════════════════
        # LOW ATTENDANCE STUDENTS
        # BELOW 75%
        # ═════════════════════════════════════

        low_attendance = []

        for student in students:

            records = AttendanceRecord.objects.filter(
                student=student
            )

            total = records.count()

            if total == 0:
                continue

            present = records.filter(
                status__in=[
                    'present',
                    'late',
                    'od'
                ]
            ).count()

            pct = round(
                present / total * 100,
                1
            )

            if pct < 75:

                low_attendance.append(
                    {
                        'id':
                            student.id,

                        'name':
                            student.full_name,

                        'pct':
                            pct,
                    }
                )

        # ═════════════════════════════════════
        # PROCTOR-WISE STUDENT COUNT
        # ═════════════════════════════════════

        proctor_stats = []

        for proctor in proctors:

            count = ProctorStudentMapping.objects.filter(
                proctor=proctor,
                student__department=dept
            ).count()

            proctor_stats.append(
                {
                    'id':
                        proctor.id,

                    'name':
                        proctor.full_name,

                    'students':
                        count,
                }
            )

        # ═════════════════════════════════════
        # RESPONSE
        # ═════════════════════════════════════

        return Response(
            {
                'department':
                    dept.name,

                'total_students':
                    students.count(),

                'total_proctors':
                    proctors.count(),

                'total_professors':
                    professors.count(),

                'average_cgpa':
                    avg_cgpa,

                'low_attendance_count':
                    len(low_attendance),

                'low_attendance_students':
                    low_attendance[:10],

                'proctor_stats':
                    proctor_stats,
            }
        )


# ═════════════════════════════════════════════
# PROCTOR MONITOR
# ═════════════════════════════════════════════

class ProctorMonitorView(APIView):
    """
    HOD observes a specific proctor's students.
    """

    permission_classes = [
        IsHOD
    ]

    def get(
        self,
        request,
        proctor_id
    ):

        # ─────────────────────────────────────
        # HOD DEPARTMENT
        # ─────────────────────────────────────

        dept = request.user.department

        if not dept:

            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=400
            )

        # ─────────────────────────────────────
        # GET PROCTOR
        #
        # IMPORTANT:
        # Only allow a proctor from the
        # HOD's own department.
        # ─────────────────────────────────────

        proctor = get_object_or_404(
            User,
            id=proctor_id,
            role='proctor',
            department=dept
        )

        # ─────────────────────────────────────
        # GET MAPPINGS
        # ─────────────────────────────────────

        mappings = ProctorStudentMapping.objects.filter(
            proctor=proctor,
            student__department=dept
        ).select_related(
            'student'
        )

        students_data = []

        # ─────────────────────────────────────
        # PROCESS EACH STUDENT
        # ─────────────────────────────────────

        for mapping in mappings:

            student = mapping.student

            # ─────────────────────────────────
            # STUDENT PROFILE
            # ─────────────────────────────────

            profile = StudentProfile.objects.filter(
                user=student
            ).first()

            # ─────────────────────────────────
            # ATTENDANCE
            # ─────────────────────────────────

            records = AttendanceRecord.objects.filter(
                student=student
            )

            total = records.count()

            if total > 0:

                present = records.filter(
                    status__in=[
                        'present',
                        'late',
                        'od'
                    ]
                ).count()

                att_pct = round(
                    present / total * 100,
                    1
                )

            else:

                att_pct = 0.0

            # ─────────────────────────────────
            # CGPA
            # ─────────────────────────────────

            cgpa = 0.0

            if profile:

                try:

                    if profile.cgpa is not None:

                        cgpa = float(
                            profile.cgpa
                        )

                except (TypeError, ValueError):

                    cgpa = 0.0

            # ─────────────────────────────────
            # STATUS
            # ─────────────────────────────────

            if (
                att_pct < 75
                or cgpa < 5.0
            ):

                student_status = 'At Risk'

            else:

                student_status = 'Good'

            # ─────────────────────────────────
            # STUDENT RESPONSE DATA
            # ─────────────────────────────────

            students_data.append(
                {
                    'id':
                        student.id,

                    'name':
                        student.full_name,

                    'roll_no':
                        profile.roll_number
                        if profile
                        else '',

                    'semester':
                        profile.semester
                        if profile
                        else 0,

                    'cgpa':
                        cgpa,

                    'attendance':
                        att_pct,

                    'status':
                        student_status,
                }
            )

        # ─────────────────────────────────────
        # RESPONSE
        # ─────────────────────────────────────

        return Response(
            {
                'proctor':
                    proctor.full_name,

                'students':
                    students_data,
            }
        )


# ═════════════════════════════════════════════
# DEPARTMENT STATISTICS
# ═════════════════════════════════════════════

class DepartmentStatsView(APIView):
    """
    Semester-wise pass/fail statistics
    for the HOD's department.
    """

    permission_classes = [
        IsHOD
    ]

    def get(self, request):

        # ─────────────────────────────────────
        # HOD DEPARTMENT
        # ─────────────────────────────────────

        dept = request.user.department

        if not dept:

            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=400
            )

        # ─────────────────────────────────────
        # DEPARTMENT STUDENTS
        # ─────────────────────────────────────

        students = User.objects.filter(
            department=dept,
            role='student'
        )

        # ═════════════════════════════════════
        # SEMESTER STATISTICS
        # ═════════════════════════════════════

        sem_stats = []

        for sem in range(1, 9):

            results = SemesterResult.objects.filter(
                student__in=students,
                semester=sem
            )

            if not results.exists():
                continue

            # ─────────────────────────────────
            # PASS
            # ─────────────────────────────────

            passed = results.filter(
                result='Pass'
            ).count()

            # ─────────────────────────────────
            # FAIL
            # ─────────────────────────────────

            failed = results.filter(
                result='Fail'
            ).count()

            # ─────────────────────────────────
            # AVERAGE SGPA
            # ─────────────────────────────────

            valid_sgpa = []

            for result in results:

                try:

                    if result.sgpa is not None:

                        valid_sgpa.append(
                            float(result.sgpa)
                        )

                except (TypeError, ValueError):

                    continue

            if valid_sgpa:

                avg_sgpa = round(
                    sum(valid_sgpa)
                    / len(valid_sgpa),
                    2
                )

            else:

                avg_sgpa = 0.0

            # ─────────────────────────────────
            # ADD SEMESTER DATA
            # ─────────────────────────────────

            sem_stats.append(
                {
                    'semester':
                        sem,

                    'total':
                        results.count(),

                    'passed':
                        passed,

                    'failed':
                        failed,

                    'avg_sgpa':
                        avg_sgpa,
                }
            )

        # ─────────────────────────────────────
        # RESPONSE
        # ─────────────────────────────────────

        return Response(
            {
                'semester_stats':
                    sem_stats
            }
        )