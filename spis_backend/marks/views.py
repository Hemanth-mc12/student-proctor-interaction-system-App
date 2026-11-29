# apps/marks/views.py

import csv
import math
from django.db import transaction
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from rest_framework import generics, permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from accounts.models import User
from attendance.models import Subject

from .models import (
    SemesterResult,
    StudentSubjectResult,
    SubjectMark,
)
from .serializers import (
    SemesterResultSerializer,
    SubjectMarkSerializer,
)


def _see_targets(cie_total: float) -> dict:
    """Calculates required SEE raw score (/100) for each VTU grade."""
    cie = float(cie_total or 0)
    if cie < 20:
        return {'eligible': False, 'message': 'CIE Shortage (<20/50)'}

    targets = {}
    for grade, threshold in [
        ('P (40)', 40),
        ('C (50)', 50),
        ('B (55)', 55),
        ('B+ (60)', 60),
        ('A (70)', 70),
        ('A+ (80)', 80),
        ('O (90)', 90),
    ]:
        needed_scaled = max(0, threshold - cie)
        needed_raw = max(35, math.ceil(needed_scaled * 2))
        targets[grade] = needed_raw if needed_raw <= 100 else 'Not Reachable'
    return {'eligible': True, 'targets': targets}


# ============================================================
# SUBJECT MARK LIST / CREATE
# ============================================================

class SubjectMarkListCreateView(generics.ListCreateAPIView):
    serializer_class = SubjectMarkSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        student_id = self.kwargs.get('student_id') or self.request.user.id
        sem = self.request.query_params.get('semester')
        exam_type = self.request.query_params.get('exam_type')

        qs = SubjectMark.objects.filter(student_id=student_id)
        if sem:
            qs = qs.filter(semester=sem)
        if exam_type:
            qs = qs.filter(exam_type=exam_type)
        return qs


# ============================================================
# OLD BULK MARK ENTRY
# ============================================================

class BulkMarkEntryView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    @transaction.atomic
    def post(self, request):
        subject_id = request.data.get('subject_id')
        semester = request.data.get('semester')
        exam_type = request.data.get('exam_type')
        max_marks = request.data.get('max_marks', 100)
        entries = request.data.get('entries', [])

        created = 0
        updated = 0

        for entry in entries:
            _, is_new = SubjectMark.objects.update_or_create(
                student_id=entry['student_id'],
                subject_id=subject_id,
                exam_type=exam_type,
                semester=semester,
                defaults={
                    'marks': entry['marks'],
                    'max_marks': max_marks,
                    'entered_by': request.user,
                },
            )
            if is_new:
                created += 1
            else:
                updated += 1

        return Response({'detail': f'Marks saved. {created} new, {updated} updated.'})


# ============================================================
# SEMESTER RESULT
# ============================================================

class SemesterResultView(generics.ListCreateAPIView):
    serializer_class = SemesterResultSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        student_id = self.kwargs.get('student_id') or self.request.user.id
        return SemesterResult.objects.filter(student_id=student_id).order_by('semester')


# ============================================================
# MARKS TREND
# ============================================================

class MarksTrendView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, student_id=None):
        uid = student_id or request.user.id
        student = get_object_or_404(User, id=uid)

        results = SemesterResult.objects.filter(student=student).order_by('semester')
        trend = [
            {
                'semester': r.semester,
                'sgpa': float(r.sgpa),
                'cgpa': float(r.cgpa_at_time),
                'result': r.result,
                'academic_year': r.academic_year,
            }
            for r in results
        ]

        sem = request.query_params.get('semester')
        subject_marks = []

        if sem:
            marks = (
                SubjectMark.objects.filter(
                    student=student,
                    semester=sem,
                    exam_type='semester',
                )
                .select_related('subject')
            )
            subject_marks = [
                {
                    'subject': m.subject.name,
                    'code': m.subject.code,
                    'marks': float(m.marks),
                    'max_marks': float(m.max_marks),
                    'percentage': round((float(m.marks) / float(m.max_marks)) * 100, 1)
                    if m.max_marks
                    else 0,
                    'grade': m.grade,
                }
                for m in marks
            ]

        return Response({
            'student_name': student.full_name,
            'sgpa_trend': trend,
            'subject_marks': subject_marks,
        })


# ============================================================
# PROFESSOR MARKS VIEW (AUTO-CALCULATING VTU CIE + SEE + 2-ASGN AVG)
# ============================================================

class ProfessorMarksView(APIView):
    """
    Professor marks entry & auto-calculation endpoint.
    Supports both:
    - Pure Theory (has_lab=False): IA1 (/40) + IA2 (/40) scaled to 25 + Avg(Asgn1, Asgn2 /25) = 50 CIE
    - Theory + Lab (has_lab=True): IA1 (/40) + IA2 (/40) scaled to 15 + Avg(Asgn1, Asgn2 /10) + Lab (/25) = 50 CIE
    - External SEE: external_raw (/100) scaled to 50 -> Total (/100) + VTU Grade
    """

    permission_classes = [permissions.IsAuthenticated]

    def _get_students_for_subject(self, subject):
        return (
            User.objects.filter(
                role='student',
                department=subject.department,
                student_profile__semester=subject.semester,
                student_profile__section=subject.section,
            )
            .select_related('student_profile')
            .order_by('student_profile__usn', 'username')
        )

    def _build_sheet_payload(self, subject):
        students = self._get_students_for_subject(subject)
        results_map = {
            r.student_id: r
            for r in StudentSubjectResult.objects.filter(
                subject=subject,
                semester=subject.semester,
            )
        }

        subject_has_lab = bool(getattr(subject, 'has_lab', False))
        if results_map:
            first_res = next(iter(results_map.values()))
            if hasattr(first_res, 'has_lab'):
                subject_has_lab = first_res.has_lab

        data = []
        for student in students:
            profile = getattr(student, 'student_profile', None)
            res = results_map.get(student.id)

            if res:
                res.has_lab = subject_has_lab
                res.calculate_result()
                ia1_val = float(res.ia1)
                ia2_val = float(res.ia2)
                asgn1_val = float(res.assignment1)
                asgn2_val = float(res.assignment2)
                asgn_val = float(res.assignment)
                lab_val = float(res.lab_marks)
                ia_scaled_val = float(res.ia_scaled)
                cie_val = float(res.total_internal)
                ext_raw_val = float(res.external_raw) if res.external_raw is not None else None
                ext_scaled_val = float(res.external)
                total_val = float(res.total_marks)
                grade_val = res.grade
                result_val = res.result
            else:
                ia1_val = 0.0
                ia2_val = 0.0
                asgn1_val = 0.0
                asgn2_val = 0.0
                asgn_val = 0.0
                lab_val = 0.0
                ia_scaled_val = 0.0
                cie_val = 0.0
                ext_raw_val = None
                ext_scaled_val = 0.0
                total_val = 0.0
                grade_val = ''
                result_val = 'SHORTAGE'

            data.append({
                'student_id': student.id,
                'usn': profile.usn if profile else student.username,
                'student_name': student.full_name,
                'has_lab': subject_has_lab,
                'ia1': ia1_val,
                'ia2': ia2_val,
                'ia_scaled': ia_scaled_val,
                'assignment1': asgn1_val,
                'assignment2': asgn2_val,
                'assignment': asgn_val,
                'lab_marks': lab_val,
                'total_internal': cie_val,
                'is_cie_eligible': cie_val >= 20,
                'external_raw': ext_raw_val,
                'external': ext_scaled_val,
                'total': total_val,
                'total_marks': total_val,
                'grade': grade_val,
                'result': result_val,
                'see_predictor': _see_targets(cie_val),
            })

        return {
            'subject': {
                'id': subject.id,
                'name': subject.name,
                'code': subject.code,
                'semester': subject.semester,
                'section': subject.section,
                'has_lab': subject_has_lab,
                'scheme': '15 IA + 10 Asgn Avg + 25 Lab' if subject_has_lab else '25 IA + 25 Asgn Avg',
            },
            'students': data,
        }

    def get(self, request, subject_id):
        subject = get_object_or_404(Subject, id=subject_id)

        if request.user.role == 'professor' and subject.professor_id != request.user.id:
            return Response(
                {'detail': 'You are not assigned to this subject.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        return Response(self._build_sheet_payload(subject))

    @transaction.atomic
    def post(self, request, subject_id):
        subject = get_object_or_404(Subject, id=subject_id)

        if request.user.role == 'professor' and subject.professor_id != request.user.id:
            return Response(
                {'detail': 'You are not assigned to this subject.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        has_lab = bool(request.data.get('has_lab', getattr(subject, 'has_lab', False)))
        entries = request.data.get('entries', [])

        for entry in entries:
            student_id = entry.get('student_id')
            if not student_id:
                continue

            student = get_object_or_404(User, id=student_id, role='student')

            ia1 = max(0.0, min(40.0, float(entry.get('ia1') or 0)))
            ia2 = max(0.0, min(40.0, float(entry.get('ia2') or 0)))
            max_asgn = 10.0 if has_lab else 25.0

            # Support both assignment1 + assignment2 (averaged) and legacy single assignment
            if 'assignment1' in entry or 'assignment2' in entry:
                asgn1 = max(0.0, min(max_asgn, float(entry.get('assignment1') or 0)))
                asgn2 = max(0.0, min(max_asgn, float(entry.get('assignment2') or 0)))
                assignment = round((asgn1 + asgn2) / 2.0, 2)
            else:
                assignment = max(0.0, min(max_asgn, float(entry.get('assignment') or 0)))
                asgn1 = assignment
                asgn2 = assignment

            lab_marks = max(0.0, min(25.0, float(entry.get('lab_marks') or 0))) if has_lab else 0.0

            # Support both external_raw (/100) and legacy external (/50)
            ext_raw_input = entry.get('external_raw')
            ext_scaled_input = entry.get('external')

            external_raw = None
            external_scaled = 0.0
            if ext_raw_input not in (None, ''):
                external_raw = max(0.0, min(100.0, float(ext_raw_input)))
                external_scaled = math.ceil(external_raw / 2.0)
            elif ext_scaled_input not in (None, ''):
                external_scaled = max(0.0, min(50.0, float(ext_scaled_input)))
                if external_scaled > 0:
                    external_raw = external_scaled * 2.0

            # Keep individual SubjectMark rows in sync (stores calculated assignment average)
            for exam_type, val, max_m in [
                ('ia1', ia1, 40),
                ('ia2', ia2, 40),
                ('assignment', assignment, max_asgn),
            ]:
                SubjectMark.objects.update_or_create(
                    student=student,
                    subject=subject,
                    exam_type=exam_type,
                    semester=subject.semester,
                    defaults={
                        'marks': val,
                        'max_marks': max_m,
                        'entered_by': request.user,
                    },
                )

            if has_lab:
                SubjectMark.objects.update_or_create(
                    student=student,
                    subject=subject,
                    exam_type='lab',
                    semester=subject.semester,
                    defaults={
                        'marks': lab_marks,
                        'max_marks': 25,
                        'entered_by': request.user,
                    },
                )

            if external_raw is not None:
                SubjectMark.objects.update_or_create(
                    student=student,
                    subject=subject,
                    exam_type='semester',
                    semester=subject.semester,
                    defaults={
                        'marks': external_raw,
                        'max_marks': 100,
                        'entered_by': request.user,
                    },
                )

            # Save & auto-calculate StudentSubjectResult
            result_obj, _ = StudentSubjectResult.objects.get_or_create(
                student=student,
                subject=subject,
                semester=subject.semester,
            )
            result_obj.has_lab = has_lab
            result_obj.ia1 = ia1
            result_obj.ia2 = ia2
            result_obj.assignment1 = asgn1
            result_obj.assignment2 = asgn2
            result_obj.assignment = assignment
            result_obj.lab_marks = lab_marks
            result_obj.external_raw = external_raw
            result_obj.external = external_scaled
            result_obj.save()

        payload = self._build_sheet_payload(subject)
        payload['detail'] = 'Marks saved and recalculated successfully.'
        return Response(payload, status=status.HTTP_200_OK)


# ============================================================
# EXPORT SUBJECT MARKS AS CSV
# ============================================================

class ProfessorMarksExportCSVView(APIView):
    """Downloads the subject's VTU CIE & SEE marks sheet as CSV."""

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, subject_id):
        subject = get_object_or_404(Subject, id=subject_id)

        if request.user.role == 'professor' and subject.professor_id != request.user.id:
            return Response(
                {'detail': 'You are not assigned to this subject.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        sheet = ProfessorMarksView()._build_sheet_payload(subject)
        has_lab = sheet['subject']['has_lab']

        response = HttpResponse(content_type='text/csv')
        response['Content-Disposition'] = (
            f'attachment; filename="{subject.code}_Sem{subject.semester}_{subject.section}_Marks.csv"'
        )

        writer = csv.writer(response)
        if has_lab:
            writer.writerow([
                'USN', 'Student Name', 'IA-1 (40)', 'IA-2 (40)', 'IA Scaled (15)',
                'Asgn-1 (10)', 'Asgn-2 (10)', 'Asgn Avg (10)', 'Lab (25)',
                'Total CIE (50)', 'CIE Status', 'SEE Raw (100)', 'SEE Scaled (50)',
                'Grand Total (100)', 'Grade', 'Result',
            ])
        else:
            writer.writerow([
                'USN', 'Student Name', 'IA-1 (40)', 'IA-2 (40)', 'IA Scaled (25)',
                'Asgn-1 (25)', 'Asgn-2 (25)', 'Asgn Avg (25)',
                'Total CIE (50)', 'CIE Status', 'SEE Raw (100)', 'SEE Scaled (50)',
                'Grand Total (100)', 'Grade', 'Result',
            ])

        for row in sheet['students']:
            cie_status = 'ELIGIBLE' if row['is_cie_eligible'] else 'SHORTAGE'
            if has_lab:
                writer.writerow([
                    row['usn'], row['student_name'], row['ia1'], row['ia2'], row['ia_scaled'],
                    row['assignment1'], row['assignment2'], row['assignment'],
                    row['lab_marks'], row['total_internal'], cie_status,
                    row['external_raw'] if row['external_raw'] is not None else '',
                    row['external'] if row['external_raw'] is not None else '',
                    row['total_marks'] if row['external_raw'] is not None else '',
                    row['grade'], row['result'],
                ])
            else:
                writer.writerow([
                    row['usn'], row['student_name'], row['ia1'], row['ia2'], row['ia_scaled'],
                    row['assignment1'], row['assignment2'], row['assignment'],
                    row['total_internal'], cie_status,
                    row['external_raw'] if row['external_raw'] is not None else '',
                    row['external'] if row['external_raw'] is not None else '',
                    row['total_marks'] if row['external_raw'] is not None else '',
                    row['grade'], row['result'],
                ])

        return response



# Add at the bottom of apps/marks/views.py

class StudentMarksDashboardView(APIView):
    """
    Reads StudentSubjectResult populated by professors and returns:
    - Semester-wise SGPA & cumulative CGPA (for line chart)
    - Subject-wise CIE, SEE, Total, Grade & SEE grade targets (for bar chart & cards)
    """

    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, student_id=None):
        uid = student_id or request.user.id
        student = get_object_or_404(User, id=uid)

        results = (
            StudentSubjectResult.objects.filter(student=student)
            .select_related('subject')
            .order_by('semester', 'subject__code')
        )

        # Group subjects by semester
        sem_groups = {}
        for r in results:
            sem_groups.setdefault(r.semester, []).append(r)

        semesters_list = sorted(sem_groups.keys())
        sem_trend = []
        subjects_by_sem = {}

        cum_credits = 0
        cum_credit_points = 0
        total_backlogs = 0

        for sem in semesters_list:
            sem_results = sem_groups[sem]
            sem_credits = 0
            sem_points = 0
            sem_subjects = []

            for r in sem_results:
                r.calculate_result()
                credits = int(getattr(r.subject, 'credits', 3) or 3)
                cie = float(r.total_internal)
                ext_raw = float(r.external_raw) if r.external_raw is not None else None
                ext_scaled = float(r.external)
                total = float(r.total_marks)

                if r.result == 'FAIL':
                    total_backlogs += 1

                # Count toward SGPA/CGPA once SEE is entered (or failed)
                if ext_raw is not None or r.result in ('PASS', 'FAIL'):
                    sem_credits += credits
                    sem_points += credits * r.grade_points
                    cum_credits += credits
                    cum_credit_points += credits * r.grade_points

                sem_subjects.append({
                    'subject_id': r.subject.id,
                    'subject_code': r.subject.code,
                    'subject_name': r.subject.name,
                    'semester': sem,
                    'credits': credits,
                    'has_lab': r.has_lab,
                    'ia1': float(r.ia1),
                    'ia2': float(r.ia2),
                    'ia_scaled': float(r.ia_scaled),
                    'assignment1': float(r.assignment1),
                    'assignment2': float(r.assignment2),
                    'assignment_avg': float(r.assignment),
                    'lab_marks': float(r.lab_marks),
                    'cie': cie,
                    'is_cie_eligible': cie >= 20,
                    'see_raw': ext_raw,
                    'see_scaled': ext_scaled if ext_raw is not None else None,
                    'total': total if ext_raw is not None else cie,
                    'grade': r.grade or '-',
                    'grade_points': r.grade_points,
                    'result': r.result,
                    'see_targets': _see_targets(cie),
                })

            sgpa = round(sem_points / sem_credits, 2) if sem_credits > 0 else 0.0
            cgpa = round(cum_credit_points / cum_credits, 2) if cum_credits > 0 else 0.0

            sem_trend.append({
                'semester': sem,
                'sgpa': sgpa,
                'cgpa': cgpa,
                'credits': sem_credits,
                'subject_count': len(sem_subjects),
            })
            subjects_by_sem[str(sem)] = sem_subjects

        latest_sgpa = sem_trend[-1]['sgpa'] if sem_trend else 0.0
        current_cgpa = sem_trend[-1]['cgpa'] if sem_trend else 0.0

        return Response({
            'student_name': student.full_name,
            'current_cgpa': current_cgpa,
            'latest_sgpa': latest_sgpa,
            'total_backlogs': total_backlogs,
            'semesters': semesters_list,
            'sgpa_trend': sem_trend,
            'subjects_by_semester': subjects_by_sem,
        })