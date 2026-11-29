from rest_framework import (
    generics,
    permissions,
    status,
)
from datetime import timedelta
from django.utils import timezone
from .models import haversine_distance_meters

from rest_framework.views import APIView
from rest_framework.response import Response

from django.db import transaction
from django.shortcuts import get_object_or_404

from accounts.models import User

from .models import (
    Subject,
    AttendanceSession,
    AttendanceRecord,
)

from .serializers import (
    SubjectSerializer,
    AttendanceSessionSerializer,
    AttendanceRecordSerializer,
    BulkAttendanceSerializer,
)


# ============================================================
# HELPER
# ============================================================

def get_subject_students(subject):
    """
    Return students belonging to:
        department
        semester
        section
    of the selected subject.
    """

    return User.objects.filter(
        role=User.Role.STUDENT,
        department=subject.department,
        student_profile__semester=subject.semester,
        student_profile__section=subject.section,
    ).select_related(
        'student_profile'
    )


# ============================================================
# PROFESSOR SUBJECTS
# ============================================================

class SubjectListCreateView(
    generics.ListCreateAPIView
):

    serializer_class = SubjectSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        user = self.request.user

        semester = self.request.query_params.get(
            'semester'
        )

        department = self.request.query_params.get(
            'department'
        )

        section = self.request.query_params.get(
            'section'
        )

        queryset = Subject.objects.select_related(
            'department',
            'professor'
        )

        # ----------------------------------------------------
        # PROFESSOR
        # ----------------------------------------------------

        if user.role == User.Role.PROFESSOR:

            queryset = queryset.filter(
                professor=user
            )

        # ----------------------------------------------------
        # FILTERS
        # ----------------------------------------------------

        if semester:

            queryset = queryset.filter(
                semester=semester
            )

        if department:

            queryset = queryset.filter(
                department__code=department
            )

        if section:

            queryset = queryset.filter(
                section=section
            )

        return queryset

    def perform_create(self, serializer):

        user = self.request.user

        # Only Admin/HOD should create subjects
        if user.role not in [
            User.Role.ADMIN,
            User.Role.HOD,
        ]:

            from rest_framework.exceptions import PermissionDenied

            raise PermissionDenied(
                'Only Admin or HOD can create subjects.'
            )

        serializer.save()


# ============================================================
# STUDENTS OF SUBJECT
# ============================================================

class SubjectStudentsView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get(self, request, subject_id):

        subject = get_object_or_404(
            Subject,
            id=subject_id
        )

        # ----------------------------------------------------
        # PROFESSOR SECURITY
        # ----------------------------------------------------

        if request.user.role == User.Role.PROFESSOR:

            if subject.professor_id != request.user.id:

                return Response(
                    {
                        'detail':
                            'You are not assigned to this subject.'
                    },
                    status=status.HTTP_403_FORBIDDEN
                )

        # ----------------------------------------------------
        # GET STUDENTS
        # ----------------------------------------------------

        students = get_subject_students(
            subject
        )

        data = []

        for student in students:

            profile = getattr(
                student,
                'student_profile',
                None
            )

            data.append({

                'id':
                    student.id,

                'username':
                    student.username,

                'name':
                    student.full_name,

                'email':
                    student.email,

                'roll_number':
                    profile.roll_number
                    if profile
                    else '',

                'usn':
                    profile.usn
                    if profile
                    else '',

                'semester':
                    profile.semester
                    if profile
                    else subject.semester,

                'section':
                    profile.section
                    if profile
                    else subject.section,
            })

        return Response({

            'subject': {

                'id':
                    subject.id,

                'name':
                    subject.name,

                'code':
                    subject.code,

                'semester':
                    subject.semester,

                'section':
                    subject.section,
            },

            'total_students':
                len(data),

            'students':
                data,
        })


# ============================================================
# ATTENDANCE SESSION
# ============================================================

class AttendanceSessionView(
    generics.ListCreateAPIView
):

    serializer_class = AttendanceSessionSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_subject(self):

        return get_object_or_404(
            Subject,
            id=self.kwargs.get(
                'subject_id'
            )
        )

    # ========================================================
    # GET SESSIONS
    # ========================================================

    def get_queryset(self):

        subject = self.get_subject()

        user = self.request.user

        # ----------------------------------------------------
        # PROFESSOR
        # ----------------------------------------------------

        if user.role == User.Role.PROFESSOR:

            if subject.professor_id != user.id:

                return AttendanceSession.objects.none()

            return (
                AttendanceSession.objects
                .filter(
                    subject=subject,
                    professor=user
                )
                .prefetch_related(
                    'records__student'
                )
            )

        # ----------------------------------------------------
        # OTHER USERS
        # ----------------------------------------------------

        return (
            AttendanceSession.objects
            .filter(
                subject=subject
            )
            .prefetch_related(
                'records__student'
            )
        )

    # ========================================================
    # CREATE / REUSE SESSION
    # ========================================================

    def create(
        self,
        request,
        *args,
        **kwargs
    ):
        """
        Create a new attendance session.

        If a session already exists for the same:

            subject + date + hour

        reuse that session instead of creating
        a duplicate session.
        """

        user = request.user

        subject = self.get_subject()

        # ----------------------------------------------------
        # PROFESSOR SECURITY
        # ----------------------------------------------------

        if user.role == User.Role.PROFESSOR:

            if subject.professor_id != user.id:

                return Response(
                    {
                        'detail':
                            'You are not assigned '
                            'to this subject.'
                    },
                    status=status.HTTP_403_FORBIDDEN
                )

        # ----------------------------------------------------
        # GET REQUEST DATA
        # ----------------------------------------------------

        date = request.data.get(
            'date'
        )

        hour = request.data.get(
            'hour',
            1
        )

        topic = request.data.get(
            'topic',
            ''
        )

        # ----------------------------------------------------
        # DATE VALIDATION
        # ----------------------------------------------------

        if not date:

            return Response(
                {
                    'date':
                        'Date is required.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ----------------------------------------------------
        # HOUR VALIDATION
        # ----------------------------------------------------

        try:

            hour = int(hour)

        except (
            TypeError,
            ValueError
        ):

            return Response(
                {
                    'hour':
                        'Hour must be a valid number.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ----------------------------------------------------
        # VALID HOUR
        # ----------------------------------------------------

        if hour < 1:

            return Response(
                {
                    'hour':
                        'Hour must be greater than 0.'
                },
                status=status.HTTP_400_BAD_REQUEST
            )

        # ----------------------------------------------------
        # CREATE OR REUSE SESSION
        # ----------------------------------------------------

        session, created = (
            AttendanceSession.objects
            .get_or_create(
                subject=subject,
                date=date,
                hour=hour,
                defaults={
                    'professor':
                        user,

                    'topic':
                        topic,
                }
            )
        )

        # ----------------------------------------------------
        # EXISTING SESSION
        # ----------------------------------------------------

        if not created:

            # -----------------------------------------------
            # SECURITY
            # -----------------------------------------------

            if (
                user.role == User.Role.PROFESSOR
                and session.professor_id != user.id
            ):

                return Response(
                    {
                        'detail':
                            'You are not allowed to '
                            'modify this attendance session.'
                    },
                    status=status.HTTP_403_FORBIDDEN
                )

            # -----------------------------------------------
            # UPDATE TOPIC
            # -----------------------------------------------

            if topic:

                session.topic = topic

                session.save(
                    update_fields=[
                        'topic'
                    ]
                )

        # ----------------------------------------------------
        # SERIALIZE SESSION
        # ----------------------------------------------------

        serializer = self.get_serializer(
            session,
            context={
                'request': request
            }
        )

        return Response(
            serializer.data,
            status=(
                status.HTTP_201_CREATED
                if created
                else status.HTTP_200_OK
            )
        )


# ============================================================
# BULK ATTENDANCE
# ============================================================

class BulkAttendanceView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    @transaction.atomic
    def post(
        self,
        request
    ):

        # ----------------------------------------------------
        # VALIDATE REQUEST
        # ----------------------------------------------------

        serializer = BulkAttendanceSerializer(
            data=request.data
        )

        serializer.is_valid(
            raise_exception=True
        )

        session_id = (
            serializer.validated_data[
                'session_id'
            ]
        )

        records = (
            serializer.validated_data[
                'records'
            ]
        )

        # ----------------------------------------------------
        # GET SESSION
        # ----------------------------------------------------

        session = get_object_or_404(
            AttendanceSession.objects.select_related(
                'subject',
                'professor'
            ),
            id=session_id
        )

        user = request.user

        # ----------------------------------------------------
        # PROFESSOR SECURITY
        # ----------------------------------------------------

        if user.role == User.Role.PROFESSOR:

            if session.professor_id != user.id:

                return Response(
                    {
                        'detail':
                            'You are not allowed to '
                            'modify this attendance session.'
                    },
                    status=status.HTTP_403_FORBIDDEN
                )

            if (
                session.subject.professor_id
                != user.id
            ):

                return Response(
                    {
                        'detail':
                            'You are not assigned '
                            'to this subject.'
                    },
                    status=status.HTTP_403_FORBIDDEN
                )

        # ----------------------------------------------------
        # VALID STUDENTS
        # ----------------------------------------------------

        valid_students = set(
            get_subject_students(
                session.subject
            )
            .values_list(
                'id',
                flat=True
            )
        )

        created = 0
        updated = 0

        # ----------------------------------------------------
        # SAVE EACH ATTENDANCE RECORD
        # ----------------------------------------------------

        for record in records:

            student_id = record.get(
                'student_id'
            )

            status_value = record.get(
                'status',
                AttendanceRecord.Status.ABSENT
            )

            remark = record.get(
                'remark',
                ''
            )

            # -----------------------------------------------
            # STUDENT VALIDATION
            # -----------------------------------------------

            if student_id not in valid_students:

                return Response(
                    {
                        'detail':
                            f'Student {student_id} '
                            f'does not belong to this subject.'
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

            # -----------------------------------------------
            # STATUS VALIDATION
            # -----------------------------------------------

            allowed_statuses = [
                choice[0]
                for choice
                in AttendanceRecord.Status.choices
            ]

            if status_value not in allowed_statuses:

                return Response(
                    {
                        'detail':
                            f'Invalid attendance status: '
                            f'{status_value}'
                    },
                    status=status.HTTP_400_BAD_REQUEST
                )

            # -----------------------------------------------
            # CREATE OR UPDATE
            # -----------------------------------------------

            obj, is_new = (
                AttendanceRecord.objects
                .update_or_create(

                    session=session,

                    student_id=student_id,

                    defaults={

                        'subject':
                            session.subject,

                        'status':
                            status_value,

                        'marked_by':
                            user,

                        'remark':
                            remark,
                    }
                )
            )

            if is_new:

                created += 1

            else:

                updated += 1

        # ----------------------------------------------------
        # RESPONSE
        # ----------------------------------------------------

        return Response({

            'detail':
                f'Attendance saved. '
                f'{created} created, '
                f'{updated} updated.',

            'session_id':
                session.id,

            'subject':
                session.subject.name,

            'section':
                session.subject.section,

            'created':
                created,

            'updated':
                updated,
        })


# ============================================================
# STUDENT ATTENDANCE SUMMARY
# ============================================================

class StudentAttendanceSummaryView(
    APIView
):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get(
        self,
        request,
        student_id=None
    ):

        user_id = (
            student_id
            or request.user.id
        )

        student = get_object_or_404(
            User,
            id=user_id,
            role=User.Role.STUDENT
        )

        semester = request.query_params.get(
            'semester'
        )

        subjects = Subject.objects.all()

        if semester:

            subjects = subjects.filter(
                semester=semester
            )

        summary = []

        # ----------------------------------------------------
        # PROCESS EACH SUBJECT
        # ----------------------------------------------------

        for subject in subjects:

            records = (
                AttendanceRecord.objects
                .filter(
                    student=student,
                    subject=subject
                )
            )

            total = records.count()

            present = records.filter(
                status__in=[
                    AttendanceRecord.Status.PRESENT,
                    AttendanceRecord.Status.LATE,
                    AttendanceRecord.Status.OD,
                ]
            ).count()

            percentage = (
                round(
                    present / total * 100,
                    1
                )
                if total > 0
                else 0.0
            )

            if total > 0:

                summary.append({

                    'subject_id':
                        subject.id,

                    'subject_name':
                        subject.name,

                    'subject_code':
                        subject.code,

                    'total':
                        total,

                    'present':
                        present,

                    'absent':
                        total - present,

                    'percentage':
                        percentage,
                })

        return Response(
            summary
        )


# ============================================================
# ATTENDANCE DETAIL
# ============================================================

class AttendanceDetailView(
    generics.ListAPIView
):

    serializer_class = (
        AttendanceRecordSerializer
    )

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        student_id = (
            self.kwargs.get(
                'student_id'
            )
            or self.request.user.id
        )

        subject_id = (
            self.kwargs.get(
                'subject_id'
            )
        )

        return (
            AttendanceRecord.objects
            .filter(
                student_id=student_id,
                subject_id=subject_id
            )
            .select_related(
                'student',
                'subject',
                'session'
            )
            .order_by(
                '-session__date'
            )
        )
    

class OpenGeoSessionView(APIView):
    """Professor starts or stops a live geo-fenced attendance window."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, subject_id):
        user = request.user
        subject = get_object_or_404(Subject, id=subject_id)

        if user.role == User.Role.PROFESSOR and subject.professor_id != user.id:
            return Response(
                {'detail': 'You are not assigned to this subject.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        action = request.data.get('action', 'open')  # 'open' or 'close'
        date = request.data.get('date') or str(timezone.localdate())
        hour = int(request.data.get('hour', 1))
        topic = request.data.get('topic', '')

        session, _ = AttendanceSession.objects.get_or_create(
            subject=subject,
            date=date,
            hour=hour,
            defaults={'professor': user, 'topic': topic},
        )

        if action == 'close':
            session.is_geo_active = False
            session.save(update_fields=['is_geo_active'])
            return Response({
                'detail': 'Geo-fenced attendance closed.',
                'session_id': session.id,
                'is_geo_active': False,
            })

        try:
            lat = float(request.data.get('latitude'))
            lng = float(request.data.get('longitude'))
            radius = int(request.data.get('radius_meters', 50))
            duration_mins = int(request.data.get('duration_minutes', 10))
        except (TypeError, ValueError):
            return Response(
                {'detail': 'Valid latitude, longitude, radius_meters, and duration_minutes are required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        session.latitude = lat
        session.longitude = lng
        session.radius_meters = max(15, min(radius, 500))  # clamp 15m–500m
        session.geo_expires_at = timezone.now() + timedelta(minutes=duration_mins)
        session.is_geo_active = True
        if topic:
            session.topic = topic
        session.save()

        # Pre-seed ABSENT records for all section students if not already present
        students = get_subject_students(subject)
        for student in students:
            AttendanceRecord.objects.get_or_create(
                session=session,
                student=student,
                defaults={
                    'subject': subject,
                    'status': AttendanceRecord.Status.ABSENT,
                    'marked_by': user,
                },
            )

        return Response({
            'detail': f'Geo-attendance open for {duration_mins} mins within {session.radius_meters}m.',
            'session_id': session.id,
            'is_geo_active': True,
            'radius_meters': session.radius_meters,
            'geo_expires_at': session.geo_expires_at.isoformat(),
        })


class ActiveGeoSessionsView(APIView):
    """Student lists active geo-fenced attendance sessions for their class."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        user = request.user
        if user.role != User.Role.STUDENT:
            return Response([], status=status.HTTP_200_OK)

        profile = getattr(user, 'student_profile', None)
        if not profile:
            return Response([], status=status.HTTP_200_OK)

        now = timezone.now()
        sessions = AttendanceSession.objects.filter(
            subject__department=user.department,
            subject__semester=profile.semester,
            subject__section=profile.section,
            is_geo_active=True,
            geo_expires_at__gt=now,
        ).select_related('subject', 'professor')

        data = []
        for s in sessions:
            existing = AttendanceRecord.objects.filter(session=s, student=user).first()
            already_marked = bool(
                existing and existing.status == AttendanceRecord.Status.PRESENT
            )
            data.append({
                'session_id': s.id,
                'subject_id': s.subject.id,
                'subject_name': s.subject.name,
                'subject_code': s.subject.code,
                'professor_name': s.professor.full_name,
                'date': str(s.date),
                'hour': s.hour,
                'topic': s.topic,
                'radius_meters': s.radius_meters,
                'expires_at': s.geo_expires_at.isoformat(),
                'already_marked': already_marked,
                'distance_meters': existing.distance_meters if existing else None,
            })

        return Response(data)


class StudentGeoCheckInView(APIView):
    """Student submits GPS coordinates to verify geofence and mark Present."""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        user = request.user
        if user.role != User.Role.STUDENT:
            return Response(
                {'detail': 'Only students can perform geo check-in.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        session_id = request.data.get('session_id')
        is_mocked = bool(request.data.get('is_mocked', False))

        if is_mocked:
            return Response(
                {'detail': 'Mock / fake GPS location detected. Check-in rejected.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        try:
            student_lat = float(request.data.get('latitude'))
            student_lng = float(request.data.get('longitude'))
        except (TypeError, ValueError):
            return Response(
                {'detail': 'Valid GPS latitude and longitude are required.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        session = get_object_or_404(
            AttendanceSession.objects.select_related('subject'),
            id=session_id,
        )

        if not session.is_geo_open:
            return Response(
                {'detail': 'This geo-attendance session has closed or expired.'},
                status=status.HTTP_400_BAD_REQUEST,
            )

        # Verify student belongs to this subject/section
        if not get_subject_students(session.subject).filter(id=user.id).exists():
            return Response(
                {'detail': 'You are not enrolled in this subject/section.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        distance = haversine_distance_meters(
            session.latitude, session.longitude, student_lat, student_lng
        )

        if distance > session.radius_meters:
            return Response(
                {
                    'verified': False,
                    'distance_meters': distance,
                    'radius_meters': session.radius_meters,
                    'detail': (
                        f'Outside classroom geofence ({distance:.1f}m away; '
                        f'must be within {session.radius_meters}m).'
                    ),
                },
                status=status.HTTP_400_BAD_REQUEST,
            )

        record, _ = AttendanceRecord.objects.update_or_create(
            session=session,
            student=user,
            defaults={
                'subject': session.subject,
                'status': AttendanceRecord.Status.PRESENT,
                'marked_by': session.professor,
                'geo_verified': True,
                'checkin_latitude': student_lat,
                'checkin_longitude': student_lng,
                'distance_meters': distance,
                'remark': f'Geo-verified ({distance:.1f}m)',
            },
        )

        return Response({
            'verified': True,
            'status': record.status,
            'distance_meters': distance,
            'radius_meters': session.radius_meters,
            'detail': f'Attendance marked Present! Verified at {distance:.1f}m from classroom.',
        })

class SessionRecordsView(APIView):
    """Return live attendance records for a specific subject, date, and hour."""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, subject_id):
        date_str = request.query_params.get('date')
        hour = request.query_params.get('hour')
        session = AttendanceSession.objects.filter(
            subject_id=subject_id,
            date=date_str,
            hour=hour,
        ).first()
        if not session:
            return Response({'records': []})

        records = AttendanceRecord.objects.filter(session=session).values(
            'student_id',
            'status',
            'remark',
            'geo_verified',
            'distance_meters',
        )
        return Response({'records': list(records)})