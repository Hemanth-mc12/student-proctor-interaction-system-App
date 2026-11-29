from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework import permissions

from accounts.models import User, ProctorStudentMapping


class ProctorDashboardView(APIView):
    """
    Dashboard for the logged-in proctor.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        user = request.user

        # Only proctors can access this endpoint
        if user.role != User.Role.PROCTOR:
            return Response(
                {
                    'error': 'Only proctors can access this dashboard.'
                },
                status=403
            )

        mappings = ProctorStudentMapping.objects.filter(
            proctor=user
        )

        department_name = None

        if user.department:
            department_name = user.department.name

        return Response({
            'message': 'Proctor dashboard loaded successfully.',

            'proctor': {
                'id': user.id,
                'name': user.full_name,
                'username': user.username,
                'email': user.email,
                'phone': user.phone,
                'employee_id': user.employee_id,
            },

            'department': department_name,

            'statistics': {
                'assigned_students': mappings.count(),
                'pending_requests': 0,
                'today_attendance': 0,
                'upcoming_meetings': 0,
            },
        })


class ProctorStudentsView(APIView):
    """
    Shows students assigned to the logged-in proctor.
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        user = request.user

        # Only proctors can access this endpoint
        if user.role != User.Role.PROCTOR:
            return Response(
                {
                    'error': 'Only proctors can access students.'
                },
                status=403
            )

        mappings = ProctorStudentMapping.objects.filter(
            proctor=user
        ).select_related(
            'student',
            'student__department'
        )

        students = []

        for mapping in mappings:
            student = mapping.student

            students.append({
                'id': student.id,
                'username': student.username,
                'name': student.full_name,
                'email': student.email,
                'phone': student.phone,
                'department': (
                    student.department.name
                    if student.department
                    else None
                ),
                'assigned_at': mapping.assigned_at,
            })

        return Response({
            'count': len(students),
            'students': students,
        })