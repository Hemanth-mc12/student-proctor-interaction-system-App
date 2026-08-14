# apps/marks/views.py

from rest_framework import generics, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from django.db import transaction
from django.shortcuts import get_object_or_404
from accounts.models import User
from .models import SubjectMark, SemesterResult
from .serializers import SubjectMarkSerializer, SemesterResultSerializer, BulkMarkSerializer


class SubjectMarkListCreateView(generics.ListCreateAPIView):
    serializer_class   = SubjectMarkSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        student_id = self.kwargs.get('student_id') or self.request.user.id
        sem        = self.request.query_params.get('semester')
        exam_type  = self.request.query_params.get('exam_type')
        qs = SubjectMark.objects.filter(student_id=student_id)
        if sem:       qs = qs.filter(semester=sem)
        if exam_type: qs = qs.filter(exam_type=exam_type)
        return qs


class BulkMarkEntryView(APIView):
    """Professor enters marks for whole class at once"""
    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request):
        subject_id = request.data.get('subject_id')
        semester   = request.data.get('semester')
        exam_type  = request.data.get('exam_type')
        max_marks  = request.data.get('max_marks', 100)
        entries    = request.data.get('entries', [])

        created, updated = 0, 0
        for entry in entries:
            obj, is_new = SubjectMark.objects.update_or_create(
                student_id = entry['student_id'],
                subject_id = subject_id,
                exam_type  = exam_type,
                semester   = semester,
                defaults={
                    'marks':      entry['marks'],
                    'max_marks':  max_marks,
                    'entered_by': request.user,
                }
            )
            if is_new: created += 1
            else:      updated += 1

        return Response({
            'detail': f'Marks saved. {created} new, {updated} updated.',
        })


class SemesterResultView(generics.ListCreateAPIView):
    serializer_class   = SemesterResultSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        student_id = self.kwargs.get('student_id') or self.request.user.id
        return SemesterResult.objects.filter(student_id=student_id).order_by('semester')


class MarksTrendView(APIView):
    """Returns semester-wise SGPA trend for charts"""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, student_id=None):
        uid      = student_id or request.user.id
        student  = get_object_or_404(User, id=uid)
        results  = SemesterResult.objects.filter(student=student).order_by('semester')

        trend = [{
            'semester':     r.semester,
            'sgpa':         float(r.sgpa),
            'cgpa':         float(r.cgpa_at_time),
            'result':       r.result,
            'academic_year': r.academic_year,
        } for r in results]

        # Subject-wise for current semester
        sem = request.query_params.get('semester')
        subject_marks = []
        if sem:
            marks = SubjectMark.objects.filter(
                student=student, semester=sem, exam_type='semester'
            ).select_related('subject')
            subject_marks = [{
                'subject':    m.subject.name,
                'code':       m.subject.code,
                'marks':      float(m.marks),
                'max_marks':  float(m.max_marks),
                'percentage': round(float(m.marks) / float(m.max_marks) * 100, 1),
                'grade':      m.grade,
            } for m in marks]

        return Response({
            'student_name':  student.full_name,
            'sgpa_trend':    trend,
            'subject_marks': subject_marks,
        })
