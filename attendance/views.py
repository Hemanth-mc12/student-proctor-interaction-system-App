# apps/attendance/views.py

from rest_framework import generics, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from django.db import transaction
from django.shortcuts import get_object_or_404
from accounts.models import User
from .models import Subject, AttendanceSession, AttendanceRecord
from .serializers import (
    SubjectSerializer, AttendanceSessionSerializer,
    AttendanceRecordSerializer, BulkAttendanceSerializer,
    AttendanceSummarySerializer,
)


class SubjectListCreateView(generics.ListCreateAPIView):
    serializer_class = SubjectSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user
        sem = self.request.query_params.get('semester')
        dept = self.request.query_params.get('department')
        qs = Subject.objects.all()
        if user.role == 'professor':
            qs = qs.filter(professor=user)
        if sem:
            qs = qs.filter(semester=sem)
        if dept:
            qs = qs.filter(department__code=dept)
        return qs


class AttendanceSessionView(generics.ListCreateAPIView):
    serializer_class = AttendanceSessionSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        subject_id = self.kwargs.get('subject_id')
        qs = AttendanceSession.objects.filter(subject_id=subject_id)
        return qs

    def perform_create(self, serializer):
        serializer.save(professor=self.request.user)


class BulkAttendanceView(APIView):
    """
    Professor takes attendance for entire class in one API call.
    POST: { session_id, records: [{student_id, status, remark}, ...] }
    """
    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request):
        session_id = request.data.get('session_id')
        records    = request.data.get('records', [])

        session = get_object_or_404(AttendanceSession, id=session_id)

        created, updated = 0, 0
        for rec in records:
            obj, is_new = AttendanceRecord.objects.update_or_create(
                session=session,
                student_id=rec['student_id'],
                defaults={
                    'subject': session.subject,
                    'status': rec.get('status', 'absent'),
                    'marked_by': request.user,
                    'remark': rec.get('remark', ''),
                }
            )
            if is_new:
                created += 1
            else:
                updated += 1

        return Response({
            'detail': f'Attendance saved. {created} created, {updated} updated.',
            'session_id': session_id,
        })


class StudentAttendanceSummaryView(APIView):
    """
    Summary of attendance per subject for a student.
    Returns percentage, total, present counts for each subject.
    """
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, student_id=None):
        user_id  = student_id or request.user.id
        student  = get_object_or_404(User, id=user_id)
        semester = request.query_params.get('semester')

        subjects = Subject.objects.all()
        if semester:
            subjects = subjects.filter(semester=semester)

        summary = []
        for subject in subjects:
            records = AttendanceRecord.objects.filter(
                student=student, subject=subject)
            total   = records.count()
            present = records.filter(status__in=['present', 'late', 'od']).count()
            pct     = round((present / total * 100), 1) if total > 0 else 0.0

            if total > 0:
                summary.append({
                    'subject_id':   subject.id,
                    'subject_name': subject.name,
                    'subject_code': subject.code,
                    'total':        total,
                    'present':      present,
                    'absent':       total - present,
                    'percentage':   pct,
                })

        return Response(summary)


class AttendanceDetailView(generics.ListAPIView):
    """All attendance records for a student in a subject"""
    serializer_class = AttendanceRecordSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        student_id = self.kwargs.get('student_id') or self.request.user.id
        subject_id = self.kwargs.get('subject_id')
        return AttendanceRecord.objects.filter(
            student_id=student_id, subject_id=subject_id
        ).order_by('-session__date')
