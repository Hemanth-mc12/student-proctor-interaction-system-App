# apps/hod/views.py

from rest_framework import permissions, status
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


# ============================================================
# HOD PERMISSION
# ============================================================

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


# ============================================================
# HOD DASHBOARD
# ============================================================

class HODDashboardView(APIView):

    permission_classes = [
        IsHOD
    ]

    def get(self, request):

        dept = request.user.department

        if not dept:
            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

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

        # ====================================================
        # AVERAGE CGPA
        # ====================================================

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

                except (
                    TypeError,
                    ValueError
                ):
                    continue

            if valid_cgpas:

                avg_cgpa = round(
                    sum(valid_cgpas)
                    / len(valid_cgpas),
                    2
                )

        # ====================================================
        # LOW ATTENDANCE
        # ====================================================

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

        # ====================================================
        # PROCTOR STATISTICS
        # ====================================================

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

        # ====================================================
        # RESPONSE
        # ====================================================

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


# ============================================================
# PROCTOR MONITOR
# ============================================================

class ProctorMonitorView(APIView):

    permission_classes = [
        IsHOD
    ]

    def get(
        self,
        request,
        proctor_id
    ):

        dept = request.user.department

        if not dept:
            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # ONLY PROCTOR FROM HOD DEPARTMENT
        # ====================================================

        proctor = get_object_or_404(
            User,
            id=proctor_id,
            role='proctor',
            department=dept
        )

        mappings = (
            ProctorStudentMapping.objects
            .filter(
                proctor=proctor,
                student__department=dept
            )
            .select_related(
                'student'
            )
        )

        students_data = []

        for mapping in mappings:

            student = mapping.student

            # ==================================================
            # STUDENT PROFILE
            # ==================================================

            profile = (
                StudentProfile.objects
                .filter(
                    user=student
                )
                .first()
            )

            # ==================================================
            # ATTENDANCE
            # ==================================================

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

            # ==================================================
            # CGPA
            # ==================================================

            cgpa = 0.0

            if profile:

                try:

                    if profile.cgpa is not None:

                        cgpa = float(
                            profile.cgpa
                        )

                except (
                    TypeError,
                    ValueError
                ):

                    cgpa = 0.0

            # ==================================================
            # STATUS
            # ==================================================

            if (
                att_pct < 75
                or cgpa < 5.0
            ):

                student_status = 'At Risk'

            else:

                student_status = 'Good'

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

        return Response(
            {
                'proctor':
                    proctor.full_name,

                'students':
                    students_data,
            }
        )


# ============================================================
# DEPARTMENT STATISTICS
# ============================================================

class DepartmentStatsView(APIView):

    permission_classes = [
        IsHOD
    ]

    def get(self, request):

        dept = request.user.department

        if not dept:
            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        students = User.objects.filter(
            department=dept,
            role='student'
        )

        sem_stats = []

        for sem in range(1, 9):

            results = SemesterResult.objects.filter(
                student__in=students,
                semester=sem
            )

            if not results.exists():
                continue

            passed = results.filter(
                result='Pass'
            ).count()

            failed = results.filter(
                result='Fail'
            ).count()

            valid_sgpa = []

            for result in results:

                try:

                    if result.sgpa is not None:

                        valid_sgpa.append(
                            float(result.sgpa)
                        )

                except (
                    TypeError,
                    ValueError
                ):
                    continue

            if valid_sgpa:

                avg_sgpa = round(
                    sum(valid_sgpa)
                    / len(valid_sgpa),
                    2
                )

            else:

                avg_sgpa = 0.0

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

        return Response(
            {
                'semester_stats':
                    sem_stats
            }
        )


# ============================================================
# OLD SINGLE-STUDENT REASSIGNMENT
# ============================================================

class ReassignStudentView(APIView):
    """
    Existing endpoint kept for backward compatibility.

    The new HOD frontend will use AssignStudentsView instead.

    Expected POST body:

    {
        "student_id": 10,
        "new_proctor_id": 25
    }
    """

    permission_classes = [
        IsHOD
    ]

    def post(self, request):

        # ====================================================
        # GET HOD DEPARTMENT
        # ====================================================

        dept = request.user.department

        if not dept:
            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # GET REQUEST DATA
        # ====================================================

        student_id = request.data.get(
            'student_id'
        )

        new_proctor_id = request.data.get(
            'new_proctor_id'
        )

        if not student_id:

            return Response(
                {
                    'error':
                        'student_id is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        if not new_proctor_id:

            return Response(
                {
                    'error':
                        'new_proctor_id is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # GET STUDENT
        # ====================================================

        student = get_object_or_404(
            User,
            id=student_id,
            role='student',
            department=dept
        )

        # ====================================================
        # GET NEW PROCTOR
        # ====================================================

        new_proctor = get_object_or_404(
            User,
            id=new_proctor_id,
            role='proctor',
            department=dept
        )

        # ====================================================
        # CHECK CURRENT ASSIGNMENT
        # ====================================================

        current_mapping = (
            ProctorStudentMapping.objects
            .filter(
                student=student
            )
            .select_related(
                'proctor'
            )
            .first()
        )

        # ====================================================
        # ALREADY ASSIGNED
        # ====================================================

        if (
            current_mapping
            and current_mapping.proctor_id
                == new_proctor.id
        ):

            return Response(
                {
                    'message':
                        'Student is already assigned to this proctor.',

                    'student':
                        student.full_name,

                    'proctor':
                        new_proctor.full_name,
                },
                status=status.HTTP_200_OK
            )

        # ====================================================
        # REMOVE OLD ASSIGNMENT
        # ====================================================

        old_proctor_name = None

        if current_mapping:

            old_proctor_name = (
                current_mapping
                .proctor
                .full_name
            )

            current_mapping.delete()

        # ====================================================
        # CREATE NEW ASSIGNMENT
        # ====================================================

        new_mapping = (
            ProctorStudentMapping.objects.create(
                proctor=new_proctor,
                student=student,
            )
        )

        # ====================================================
        # RESPONSE
        # ====================================================

        return Response(
            {
                'message':
                    'Student reassigned successfully.',

                'student':
                    {
                        'id':
                            student.id,

                        'name':
                            student.full_name,
                    },

                'previous_proctor':
                    old_proctor_name,

                'new_proctor':
                    {
                        'id':
                            new_mapping.proctor.id,

                        'name':
                            new_mapping.proctor.full_name,
                    },
            },
            status=status.HTTP_200_OK
        )


# ============================================================
# NEW: ASSIGN MULTIPLE STUDENTS TO PROCTOR
# ============================================================

class AssignStudentsView(APIView):
    """
    HOD assigns one or multiple students to a proctor.

    The HOD does not need to think about reassignment.

    If a student has no proctor:
        Student -> New Proctor

    If a student already has another proctor:
        Old Proctor -> Student is removed
        New Proctor -> Student is created

    If a student is already assigned to the selected proctor:
        Nothing is changed.

    Expected POST body:

    {
        "proctor_id": 6,
        "student_ids": [1, 2, 3, 4]
    }
    """

    permission_classes = [
        IsHOD
    ]

    def post(self, request):

        # ====================================================
        # GET HOD DEPARTMENT
        # ====================================================

        dept = request.user.department

        if not dept:

            return Response(
                {
                    'error':
                        'No department assigned to this HOD.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # GET REQUEST DATA
        # ====================================================

        proctor_id = request.data.get(
            'proctor_id'
        )

        student_ids = request.data.get(
            'student_ids'
        )

        # ====================================================
        # VALIDATE PROCTOR ID
        # ====================================================

        if not proctor_id:

            return Response(
                {
                    'error':
                        'proctor_id is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # VALIDATE STUDENT IDS
        # ====================================================

        if not student_ids:

            return Response(
                {
                    'error':
                        'student_ids is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        if not isinstance(
            student_ids,
            list
        ):

            return Response(
                {
                    'error':
                        'student_ids must be a list.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # GET PROCTOR
        # ====================================================

        proctor = get_object_or_404(
            User,
            id=proctor_id,
            role='proctor',
            department=dept,
        )

        # ====================================================
        # GET STUDENTS
        # ====================================================

        students = User.objects.filter(
            id__in=student_ids,
            role='student',
            department=dept,
        )

        # ====================================================
        # CHECK INVALID STUDENTS
        # ====================================================

        found_student_ids = set(
            students.values_list(
                'id',
                flat=True
            )
        )

        requested_student_ids = set(
            student_ids
        )

        invalid_student_ids = (
            requested_student_ids
            - found_student_ids
        )

        if invalid_student_ids:

            return Response(
                {
                    'error':
                        'Some students are invalid '
                        'or do not belong to your department.',

                    'invalid_student_ids':
                        list(
                            invalid_student_ids
                        ),
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ====================================================
        # RESULT LISTS
        # ====================================================

        assigned_students = []

        moved_students = []

        already_assigned = []

        # ====================================================
        # PROCESS EVERY SELECTED STUDENT
        # ====================================================

        for student in students:

            # ------------------------------------------------
            # FIND CURRENT PROCTOR
            # ------------------------------------------------

            current_mapping = (
                ProctorStudentMapping.objects
                .filter(
                    student=student
                )
                .select_related(
                    'proctor'
                )
                .first()
            )

            # ------------------------------------------------
            # ALREADY ASSIGNED TO SELECTED PROCTOR
            # ------------------------------------------------

            if (
                current_mapping
                and current_mapping.proctor_id
                == proctor.id
            ):

                already_assigned.append(
                    {
                        'id':
                            student.id,

                        'name':
                            student.full_name,
                    }
                )

                continue

            # ------------------------------------------------
            # STUDENT HAS ANOTHER PROCTOR
            # ------------------------------------------------

            if current_mapping:

                old_proctor_name = (
                    current_mapping
                    .proctor
                    .full_name
                )

                # Remove old assignment
                current_mapping.delete()

                moved_students.append(
                    {
                        'id':
                            student.id,

                        'name':
                            student.full_name,

                        'previous_proctor':
                            old_proctor_name,

                        'new_proctor':
                            proctor.full_name,
                    }
                )

            # ------------------------------------------------
            # CREATE NEW MAPPING
            # ------------------------------------------------

            ProctorStudentMapping.objects.create(
                proctor=proctor,
                student=student,
            )

            assigned_students.append(
                {
                    'id':
                        student.id,

                    'name':
                        student.full_name,
                }
            )

        # ====================================================
        # RESPONSE
        # ====================================================

        return Response(
            {
                'message':
                    'Students assigned successfully.',

                'proctor':
                    {
                        'id':
                            proctor.id,

                        'name':
                            proctor.full_name,
                    },

                'assigned_students':
                    assigned_students,

                'moved_students':
                    moved_students,

                'already_assigned':
                    already_assigned,

                'total_assigned':
                    len(
                        assigned_students
                    ),

                'total_moved':
                    len(
                        moved_students
                    ),

                'total_already_assigned':
                    len(
                        already_assigned
                    ),
            },
            status=status.HTTP_200_OK
        )