from rest_framework import generics, permissions

from .models import StudentProfile
from .serializers import StudentProfileSerializer
from accounts.models import User, ProctorStudentMapping


class StudentListView(generics.ListAPIView):
    """
    List students according to logged-in user's role.

    Admin/HOD:
        See all students.

    Proctor:
        See only students assigned to that proctor.

    Student:
        See only their own profile.
    """

    serializer_class = StudentProfileSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        # ADMIN / HOD
        if user.role in [User.Role.ADMIN, User.Role.HOD]:
            return StudentProfile.objects.select_related(
                'user'
            ).all().order_by('user__first_name')

        # PROCTOR
        if user.role == User.Role.PROCTOR:
            student_ids = ProctorStudentMapping.objects.filter(
                proctor=user
            ).values_list(
                'student_id',
                flat=True
            )

            return StudentProfile.objects.select_related(
                'user'
            ).filter(
                user_id__in=student_ids
            ).order_by('user__first_name')

        # STUDENT
        if user.role == User.Role.STUDENT:
            return StudentProfile.objects.select_related(
                'user'
            ).filter(
                user=user
            )

        return StudentProfile.objects.none()


class StudentDetailView(generics.RetrieveUpdateAPIView):
    """
    Retrieve/update a student profile.
    """

    serializer_class = StudentProfileSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        # ADMIN / HOD
        if user.role in [User.Role.ADMIN, User.Role.HOD]:
            return StudentProfile.objects.select_related(
                'user'
            ).all()

        # PROCTOR
        if user.role == User.Role.PROCTOR:
            student_ids = ProctorStudentMapping.objects.filter(
                proctor=user
            ).values_list(
                'student_id',
                flat=True
            )

            return StudentProfile.objects.select_related(
                'user'
            ).filter(
                user_id__in=student_ids
            )

        # STUDENT
        if user.role == User.Role.STUDENT:
            return StudentProfile.objects.select_related(
                'user'
            ).filter(
                user=user
            )

        return StudentProfile.objects.none()


class MyStudentProfileView(generics.RetrieveUpdateAPIView):
    """
    Get or update the currently logged-in student's profile.

    URL:
        /api/v1/students/profile/
    """

    serializer_class = StudentProfileSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return StudentProfile.objects.select_related(
            'user'
        ).get(
            user=self.request.user
        )