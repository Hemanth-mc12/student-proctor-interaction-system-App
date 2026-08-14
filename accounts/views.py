# apps/accounts/views.py

from rest_framework import generics, status, permissions
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework_simplejwt.views import TokenObtainPairView
from rest_framework_simplejwt.tokens import RefreshToken
from django.contrib.auth import update_session_auth_hash

from .models import (
    User,
    Department,
    ProctorStudentMapping,
    ParentStudentMapping,
)

from chat.models import ChatGroup, GroupMembership

from .serializers import (
    UserSerializer,
    RegisterSerializer,
    CustomTokenObtainPairSerializer,
    DepartmentSerializer,
    ProctorStudentMappingSerializer,
    ParentStudentMappingSerializer,
    ChangePasswordSerializer,
)

from .permissions import IsAdminOrHOD, IsSelf


class CustomTokenObtainPairView(TokenObtainPairView):
    """Login — returns JWT + user data"""
    serializer_class = CustomTokenObtainPairSerializer


class RegisterView(generics.CreateAPIView):
    """Register new user"""
    queryset = User.objects.all()
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]


class LogoutView(APIView):
    """Blacklist refresh token on logout"""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        try:
            refresh_token = request.data['refresh']
            token = RefreshToken(refresh_token)
            token.blacklist()

            return Response({
                'detail': 'Logged out successfully.'
            })

        except Exception:
            return Response(
                {
                    'detail': 'Invalid token.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )


class MeView(generics.RetrieveUpdateAPIView):
    """Get or update currently logged-in user's profile"""

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return self.request.user


class ChangePasswordView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data)

        if serializer.is_valid():
            user = request.user

            if not user.check_password(
                serializer.validated_data['old_password']
            ):
                return Response(
                    {
                        'old_password': 'Wrong password.'
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

            user.set_password(
                serializer.validated_data['new_password']
            )

            user.save()

            update_session_auth_hash(request, user)

            return Response({
                'detail': 'Password updated.'
            })

        return Response(
            serializer.errors,
            status=status.HTTP_400_BAD_REQUEST
        )


class UserListView(generics.ListAPIView):
    """List users filtered by role"""

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        role = self.request.query_params.get('role')
        dept = self.request.query_params.get('department')

        qs = User.objects.all()

        if role:
            qs = qs.filter(role=role)

        if dept:
            qs = qs.filter(
                department__code=dept
            )

        return qs


class DepartmentListView(generics.ListCreateAPIView):
    queryset = Department.objects.all()
    serializer_class = DepartmentSerializer
    permission_classes = [permissions.IsAuthenticated]


class ProctorStudentMappingView(generics.ListCreateAPIView):
    """
    Manage Proctor-Student assignments.

    When a Proctor is assigned to a Student,
    automatically create/find their chat group
    and add both users to that chat.
    """

    serializer_class = ProctorStudentMappingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        # Proctor sees their assigned students
        if user.role == User.Role.PROCTOR:
            return ProctorStudentMapping.objects.filter(
                proctor=user
            )

        # Student sees their assigned proctor
        elif user.role == User.Role.STUDENT:
            return ProctorStudentMapping.objects.filter(
                student=user
            )

        # Admin/HOD see all mappings
        return ProctorStudentMapping.objects.all()

    def perform_create(self, serializer):
        # --------------------------------------------------
        # 1. Save Proctor-Student mapping
        # --------------------------------------------------

        mapping = serializer.save()

        proctor = mapping.proctor
        student = mapping.student

        # --------------------------------------------------
        # 2. Create or get chat group
        # --------------------------------------------------

        chat_group, created = ChatGroup.objects.get_or_create(
            name=f"{proctor.full_name} - {student.username}",
            group_type='group',
            defaults={
                'created_by': self.request.user,
            }
        )

        # --------------------------------------------------
        # 3. Add Proctor to chat group
        # --------------------------------------------------

        GroupMembership.objects.get_or_create(
            group=chat_group,
            user=proctor,
            defaults={
                'role': 'member',
            }
        )

        # --------------------------------------------------
        # 4. Add Student to chat group
        # --------------------------------------------------

        GroupMembership.objects.get_or_create(
            group=chat_group,
            user=student,
            defaults={
                'role': 'member',
            }
        )


class MyStudentsView(generics.ListAPIView):
    """Proctor views their assigned students"""

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        proctor = self.request.user

        student_ids = ProctorStudentMapping.objects.filter(
            proctor=proctor
        ).values_list(
            'student_id',
            flat=True
        )

        return User.objects.filter(
            id__in=student_ids
        )


class ParentStudentMappingView(generics.ListCreateAPIView):
    serializer_class = ParentStudentMappingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        if user.role == User.Role.PARENT:
            return ParentStudentMapping.objects.filter(
                parent=user
            )

        return ParentStudentMapping.objects.all()