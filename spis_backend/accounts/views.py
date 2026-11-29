# apps/accounts/views.py

import csv
import io
import random

from django.conf import settings
from django.core.cache import cache
from django.core.mail import send_mail
from django.contrib.auth import update_session_auth_hash
from django.db import transaction
from django.db.models import Q
from django.shortcuts import get_object_or_404

from rest_framework import generics, status, permissions
from rest_framework.parsers import MultiPartParser, FormParser
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.tokens import RefreshToken
from rest_framework_simplejwt.views import TokenObtainPairView

from chat.models import ChatGroup, GroupMembership

from .models import (
    User,
    Department,
    ProctorStudentMapping,
    ParentStudentMapping,
)

from .serializers import (
    UserSerializer,
    RegisterSerializer,
    CustomTokenObtainPairSerializer,
    DepartmentSerializer,
    ProctorStudentMappingSerializer,
    ParentStudentMappingSerializer,
    ChangePasswordSerializer,
    ForgotPasswordSerializer,
    VerifyResetOTPSerializer,
    ResetPasswordSerializer,
)

from .permissions import IsAdminOrHOD, IsSelf


def _display_name(user):
    full = getattr(user, 'full_name', None)
    if full and str(full).strip():
        return str(full).strip()
    combined = f"{getattr(user, 'first_name', '')} {getattr(user, 'last_name', '')}".strip()
    return combined or user.username


# ============================================================
# LOGIN
# ============================================================

class CustomTokenObtainPairView(TokenObtainPairView):
    """Login — returns JWT + user data"""

    serializer_class = CustomTokenObtainPairSerializer


# ============================================================
# REGISTER
# ============================================================

class RegisterView(generics.CreateAPIView):
    """Register new user"""

    queryset = User.objects.all()
    serializer_class = RegisterSerializer
    permission_classes = [permissions.AllowAny]


# ============================================================
# LOGOUT
# ============================================================

class LogoutView(APIView):
    """Blacklist refresh token on logout"""

    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        try:
            refresh_token = request.data['refresh']
            token = RefreshToken(refresh_token)
            token.blacklist()
            return Response({'detail': 'Logged out successfully.'})
        except Exception:
            return Response(
                {'detail': 'Invalid token.'},
                status=status.HTTP_400_BAD_REQUEST,
            )


# ============================================================
# CURRENT USER
# ============================================================

class MeView(generics.RetrieveUpdateAPIView):
    """Get or update currently logged-in user's profile"""

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_object(self):
        return self.request.user


# ============================================================
# CHANGE PASSWORD
# ============================================================

class ChangePasswordView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        serializer = ChangePasswordSerializer(data=request.data)

        if serializer.is_valid():
            user = request.user
            if not user.check_password(serializer.validated_data['old_password']):
                return Response(
                    {'old_password': 'Wrong password.'},
                    status=status.HTTP_400_BAD_REQUEST,
                )

            user.set_password(serializer.validated_data['new_password'])
            user.save()
            update_session_auth_hash(request, user)
            return Response({'detail': 'Password updated.'})

        return Response(serializer.errors, status=status.HTTP_400_BAD_REQUEST)


# ============================================================
# USER LIST
# ============================================================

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
            qs = qs.filter(department__code=dept)

        return qs


# ============================================================
# DEPARTMENT LIST
# ============================================================

class DepartmentListView(generics.ListCreateAPIView):
    queryset = Department.objects.all()
    serializer_class = DepartmentSerializer
    permission_classes = [permissions.IsAuthenticated]


# ============================================================
# PROCTOR STUDENT MAPPING
# ============================================================

class ProctorStudentMappingView(generics.ListCreateAPIView):
    """
    Manage Proctor-Student assignments.
    Supports both dedicated Proctors and Professors acting as Proctors.
    """

    serializer_class = ProctorStudentMappingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        if user.role in [User.Role.PROCTOR, User.Role.PROFESSOR]:
            return ProctorStudentMapping.objects.filter(proctor=user)
        elif user.role == User.Role.STUDENT:
            return ProctorStudentMapping.objects.filter(student=user)

        return ProctorStudentMapping.objects.all()

    def perform_create(self, serializer):
        mapping = serializer.save()
        proctor = mapping.proctor
        student = mapping.student

        chat_group, _ = ChatGroup.objects.get_or_create(
            name=f"{_display_name(proctor)} - {student.username}",
            group_type='group',
            defaults={'created_by': self.request.user},
        )
        GroupMembership.objects.get_or_create(
            group=chat_group,
            user=proctor,
            defaults={'role': 'member'},
        )
        GroupMembership.objects.get_or_create(
            group=chat_group,
            user=student,
            defaults={'role': 'member'},
        )


# ============================================================
# MY STUDENTS
# ============================================================

class MyStudentsView(generics.ListAPIView):
    """Proctor (or Professor acting as Proctor) views their assigned students"""

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        proctor = self.request.user
        student_ids = ProctorStudentMapping.objects.filter(
            proctor=proctor
        ).values_list('student_id', flat=True)

        return User.objects.filter(id__in=student_ids)


# ============================================================
# CHAT USERS
# ============================================================

class ChatUsersView(generics.ListAPIView):
    """
    Return only users that the logged-in user
    is allowed to select for chat creation.
    """

    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user

        if user.role == User.Role.PROCTOR:
            student_ids = ProctorStudentMapping.objects.filter(
                proctor=user
            ).values_list('student_id', flat=True)
            return User.objects.filter(
                id__in=student_ids,
                role=User.Role.STUDENT,
            ).order_by('first_name', 'last_name')

        if user.role == User.Role.HOD:
            if not user.department_id:
                return User.objects.none()
            return User.objects.filter(
                department_id=user.department_id,
                role__in=[
                    User.Role.STUDENT,
                    User.Role.PROCTOR,
                    User.Role.PROFESSOR,
                ],
            ).exclude(id=user.id).order_by('role', 'first_name', 'last_name')

        if user.role == User.Role.PROFESSOR:
            mentee_ids = ProctorStudentMapping.objects.filter(
                proctor=user
            ).values_list('student_id', flat=True)

            dept_filter = Q()
            if user.department_id:
                dept_filter = Q(
                    department_id=user.department_id,
                    role__in=[
                        User.Role.STUDENT,
                        User.Role.PROCTOR,
                        User.Role.PROFESSOR,
                    ],
                )

            return (
                User.objects.filter(Q(id__in=mentee_ids) | dept_filter)
                .exclude(id=user.id)
                .distinct()
                .order_by('role', 'first_name', 'last_name')
            )

        if user.role == User.Role.STUDENT:
            proctor_ids = ProctorStudentMapping.objects.filter(
                student=user
            ).values_list('proctor_id', flat=True)
            return User.objects.filter(
                id__in=proctor_ids,
                role__in=[User.Role.PROCTOR, User.Role.PROFESSOR],
            )

        if user.role == User.Role.ADMIN:
            return User.objects.exclude(id=user.id).order_by(
                'role', 'first_name', 'last_name'
            )

        return User.objects.none()


# ============================================================
# PARENT STUDENT MAPPING
# ============================================================

class ParentStudentMappingView(generics.ListCreateAPIView):
    serializer_class = ParentStudentMappingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user
        if user.role == User.Role.PARENT:
            return ParentStudentMapping.objects.filter(parent=user)
        return ParentStudentMapping.objects.all()


# ============================================================
# FORGOT PASSWORD
# ============================================================

class ForgotPasswordView(APIView):
    """
    Sends a 6-digit OTP to the user's registered email.
    Logs OTP to Django console if SMTP is not configured so local testing works.
    """

    permission_classes = [AllowAny]

    def post(self, request):
        serializer = ForgotPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        email = serializer.validated_data['email'].strip().lower()
        user = User.objects.filter(email__iexact=email, is_active=True).first()

        if not user:
            return Response(
                {'message': 'If an account exists with this email, an OTP has been sent.'},
                status=status.HTTP_200_OK,
            )

        otp = str(random.randint(100000, 999999))
        otp_key = f'password_reset_otp_{email}'
        user_key = f'password_reset_user_{email}'
        verified_key = f'password_reset_verified_{email}'

        cache.delete(verified_key)
        cache.set(otp_key, otp, timeout=600)
        cache.set(user_key, user.id, timeout=600)

        print(f'\n[SPIS PASSWORD RESET] Email: {user.email} | OTP: {otp}\n')

        subject = 'SPIS Password Reset OTP'
        message = (
            f'Hello {_display_name(user)},\n\n'
            f'Your SPIS password reset OTP is: {otp}\n\n'
            f'This OTP is valid for 10 minutes.\n\n'
            f'If you did not request a password reset, please ignore this email.\n\n'
            f'Regards,\nSPIS Team'
        )

        email_sent = False
        try:
            if getattr(settings, 'EMAIL_HOST_USER', ''):
                send_mail(
                    subject=subject,
                    message=message,
                    from_email=getattr(settings, 'DEFAULT_FROM_EMAIL', 'noreply@spis.edu.in'),
                    recipient_list=[user.email],
                    fail_silently=False,
                )
                email_sent = True
        except Exception as e:
            print(f'[SPIS EMAIL WARNING] SMTP not configured or failed: {e}')

        payload = {
            'message': 'OTP has been sent to your registered email.'
            if email_sent
            else 'OTP generated (check Django terminal if SMTP is not configured).',
        }
        if settings.DEBUG and not email_sent:
            payload['dev_otp'] = otp

        return Response(payload, status=status.HTTP_200_OK)


# ============================================================
# VERIFY RESET OTP
# ============================================================

class VerifyResetOTPView(APIView):
    """Verifies the OTP entered by the user."""

    permission_classes = [AllowAny]

    def post(self, request):
        serializer = VerifyResetOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        email = serializer.validated_data['email'].strip().lower()
        otp = serializer.validated_data['otp'].strip()

        stored_otp = cache.get(f'password_reset_otp_{email}')
        user_id = cache.get(f'password_reset_user_{email}')

        if not stored_otp or not user_id:
            return Response(
                {'error': 'OTP has expired or was not requested.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if str(stored_otp) != str(otp):
            return Response(
                {'error': 'Invalid OTP.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        cache.set(f'password_reset_verified_{email}', True, timeout=600)
        return Response(
            {'message': 'OTP verified successfully.'},
            status=status.HTTP_200_OK,
        )


# ============================================================
# RESET PASSWORD
# ============================================================

class ResetPasswordView(APIView):
    """Changes the password after OTP verification."""

    permission_classes = [AllowAny]

    def post(self, request):
        serializer = ResetPasswordSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        email = serializer.validated_data['email'].strip().lower()
        otp = serializer.validated_data['otp'].strip()
        new_password = serializer.validated_data['new_password']

        otp_key = f'password_reset_otp_{email}'
        user_key = f'password_reset_user_{email}'
        verified_key = f'password_reset_verified_{email}'

        stored_otp = cache.get(otp_key)
        user_id = cache.get(user_key)
        verified = cache.get(verified_key)

        if not stored_otp or not user_id:
            return Response(
                {'error': 'OTP has expired. Please request a new OTP.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if str(stored_otp) != str(otp):
            return Response(
                {'error': 'Invalid OTP.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        if not verified:
            return Response(
                {'error': 'Please verify the OTP first.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user = User.objects.filter(
            id=user_id,
            email__iexact=email,
            is_active=True,
        ).first()

        if not user:
            return Response(
                {'error': 'User account not found.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        user.set_password(new_password)
        user.save(update_fields=['password'])

        cache.delete(otp_key)
        cache.delete(user_key)
        cache.delete(verified_key)

        return Response(
            {'message': 'Password reset successfully. You can now login with your new password.'},
            status=status.HTTP_200_OK,
        )


# ============================================================
# ADMIN PERMISSION
# ============================================================

class IsAdminUserRole(permissions.BasePermission):
    def has_permission(self, request, view):
        return bool(
            request.user
            and request.user.is_authenticated
            and (request.user.role == User.Role.ADMIN or request.user.is_superuser)
        )


# ============================================================
# ADMIN 1: BULK CSV ROSTER UPLOAD (STUDENTS & PROFESSORS)
# ============================================================

class BulkCSVUserUploadView(APIView):
    permission_classes = [IsAdminUserRole]
    parser_classes = [MultiPartParser, FormParser]

    @transaction.atomic
    def post(self, request):
        csv_file = request.FILES.get('file')
        if not csv_file or not csv_file.name.lower().endswith('.csv'):
            return Response(
                {'detail': 'Please upload a valid .csv file.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        decoded = csv_file.read().decode('utf-8-sig')
        reader = csv.DictReader(io.StringIO(decoded))

        user_field_names = {f.name for f in User._meta.get_fields()}
        created_count = 0
        updated_count = 0
        errors = []

        for row_num, row in enumerate(reader, start=2):
            role = (row.get('role') or 'student').strip().lower()
            email = (row.get('email') or '').strip().lower()
            raw_name = (row.get('name') or '').strip()
            dept_code = (row.get('department') or '').strip().upper()
            usn = (row.get('usn') or '').strip().upper()
            username = usn if (role == 'student' and usn) else email.split('@')[0]

            if not email or not raw_name:
                errors.append(f'Row {row_num}: Missing name or email.')
                continue

            parts = raw_name.split(None, 1)
            first_name = parts[0]
            last_name = parts[1] if len(parts) > 1 else ''

            department = None
            if dept_code:
                department, _ = Department.objects.get_or_create(
                    code=dept_code,
                    defaults={'name': f'{dept_code} Department'},
                )

            defaults = {
                'email': email,
                'first_name': first_name,
                'last_name': last_name,
                'role': role,
                'department': department,
                'is_active': True,
            }
            if 'usn' in user_field_names and usn:
                defaults['usn'] = usn
            if 'semester' in user_field_names and role == 'student':
                defaults['semester'] = int(row.get('semester') or 1)
            if 'section' in user_field_names and role == 'student':
                defaults['section'] = (row.get('section') or 'A').strip().upper()

            default_password = usn if (role == 'student' and usn) else 'Spis@1234'

            user, created = User.objects.update_or_create(
                username=username,
                defaults=defaults,
            )
            if created:
                user.set_password(default_password)
                user.save(update_fields=['password'])
                created_count += 1
            else:
                updated_count += 1

        return Response({
            'detail': f'Processed CSV: {created_count} created, {updated_count} updated.',
            'created': created_count,
            'updated': updated_count,
            'errors': errors,
        })


# ============================================================
# ADMIN 2: PROCTOR-MENTEE BATCH ASSIGNMENT
# ============================================================

class AssignProctorView(APIView):
    permission_classes = [IsAdminUserRole]

    @transaction.atomic
    def post(self, request):
        proctor_id = request.data.get('proctor_id')
        student_ids = request.data.get('student_ids', [])

        if not proctor_id or not isinstance(student_ids, list) or not student_ids:
            return Response(
                {'detail': 'proctor_id and a non-empty list of student_ids are required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        proctor = get_object_or_404(
            User,
            id=proctor_id,
            role__in=[User.Role.PROFESSOR, User.Role.HOD, User.Role.PROCTOR],
        )

        students = User.objects.filter(id__in=student_ids, role=User.Role.STUDENT)
        assigned_count = 0

        for student in students:
            ProctorStudentMapping.objects.update_or_create(
                student=student,
                defaults={'proctor': proctor},
            )
            chat_group, _ = ChatGroup.objects.get_or_create(
                name=f"{_display_name(proctor)} - {student.username}",
                group_type='group',
                defaults={'created_by': request.user},
            )
            GroupMembership.objects.get_or_create(
                group=chat_group,
                user=proctor,
                defaults={'role': 'member'},
            )
            GroupMembership.objects.get_or_create(
                group=chat_group,
                user=student,
                defaults={'role': 'member'},
            )
            assigned_count += 1

        return Response({
            'detail': f'Assigned {assigned_count} student(s) to {_display_name(proctor)}.',
            'assigned_count': assigned_count,
        })


# ============================================================
# ADMIN 3: ACCOUNT ACTIVATION & PASSWORD RESET
# ============================================================

class AdminUserControlView(APIView):
    permission_classes = [IsAdminUserRole]

    def post(self, request, user_id):
        target_user = get_object_or_404(User, id=user_id)
        action = request.data.get('action')

        if action == 'toggle_active':
            target_user.is_active = not target_user.is_active
            target_user.save(update_fields=['is_active'])
            state_label = 'activated' if target_user.is_active else 'deactivated'
            return Response({
                'detail': f'Account {target_user.username} {state_label}.',
                'is_active': target_user.is_active,
            })

        if action == 'reset_password':
            usn_val = getattr(target_user, 'usn', None) or (
                target_user.username if target_user.role == User.Role.STUDENT else None
            )
            new_password = request.data.get('new_password') or usn_val or 'Spis@1234'
            target_user.set_password(new_password)
            target_user.save(update_fields=['password'])
            return Response({
                'detail': f'Password reset for {target_user.username} to "{new_password}".',
            })

        return Response(
            {'detail': 'Invalid action. Use "toggle_active" or "reset_password".'},
            status=status.HTTP_400_BAD_REQUEST,
        )


# ============================================================
# ADMIN 4: LIST STUDENTS, FACULTY & DEPARTMENTS
# ============================================================

class AdminUserListView(APIView):
    permission_classes = [IsAdminUserRole]

    def get(self, request):
        users = User.objects.select_related('department').all().order_by(
            'role', 'first_name', 'last_name'
        )
        mappings = {
            m.student_id: m.proctor
            for m in ProctorStudentMapping.objects.select_related('proctor').all()
        }

        students = []
        faculty = []

        for u in users:
            if u.role == User.Role.STUDENT:
                proctor = mappings.get(u.id)
                students.append({
                    'id': u.id,
                    'username': u.username,
                    'name': _display_name(u),
                    'email': u.email or '',
                    'usn': getattr(u, 'usn', None) or u.username,
                    'semester': getattr(u, 'semester', None) or 1,
                    'section': getattr(u, 'section', None) or 'A',
                    'department': u.department.code if u.department else '',
                    'proctor_id': proctor.id if proctor else None,
                    'proctor_name': _display_name(proctor) if proctor else 'Unassigned',
                    'is_active': u.is_active,
                })
            elif u.role in [User.Role.PROFESSOR, User.Role.HOD, User.Role.PROCTOR]:
                faculty.append({
                    'id': u.id,
                    'username': u.username,
                    'name': _display_name(u),
                    'email': u.email or '',
                    'role': u.role,
                    'department': u.department.code if u.department else 'Unassigned',
                    'is_active': u.is_active,
                })

        departments = [
            {'id': d.id, 'code': d.code, 'name': getattr(d, 'name', d.code)}
            for d in Department.objects.all().order_by('code')
        ]

        return Response({
            'students': students,
            'faculty': faculty,
            'departments': departments,
        })


# ============================================================
# ADMIN 5: ASSIGN HOD TO DEPARTMENT
# ============================================================

class AssignHODView(APIView):
    permission_classes = [IsAdminUserRole]

    def post(self, request):
        faculty_id = request.data.get('faculty_id')
        department_code = (request.data.get('department_code') or '').strip()

        faculty = User.objects.filter(
            id=faculty_id,
            role__in=[User.Role.PROFESSOR, User.Role.HOD, User.Role.PROCTOR],
        ).first()
        if not faculty:
            return Response(
                {'detail': 'Faculty member not found.'},
                status=status.HTTP_404_NOT_FOUND,
            )

        dept = Department.objects.filter(code__iexact=department_code).first()
        if not dept:
            return Response(
                {'detail': f'Department "{department_code}" not found.'},
                status=status.HTTP_404_NOT_FOUND,
            )

        User.objects.filter(
            department=dept,
            role=User.Role.HOD,
        ).exclude(id=faculty.id).update(role=User.Role.PROFESSOR)

        faculty.role = User.Role.HOD
        faculty.department = dept
        faculty.save(update_fields=['role', 'department'])

        if hasattr(dept, 'hod'):
            dept.hod = faculty
            dept.save(update_fields=['hod'])

        return Response({'detail': f'{_display_name(faculty)} is now HOD of {dept.code}.'})