# apps/marks/urls.py

from django.urls import path

from .views import (
    SubjectMarkListCreateView,
    BulkMarkEntryView,
    SemesterResultView,
    MarksTrendView,
    ProfessorMarksView,
    ProfessorMarksExportCSVView,
    StudentMarksDashboardView
)


urlpatterns = [

    # ========================================================
    # PROFESSOR
    # ========================================================

    path(
        'professor/<int:subject_id>/',
        ProfessorMarksView.as_view(),
        name='professor-marks',
    ),

    path(
        'professor/<int:subject_id>/export-csv/',
        ProfessorMarksExportCSVView.as_view(),
        name='professor-marks-export-csv',
    ),

    # ========================================================
    # BULK MARK ENTRY
    # ========================================================

    path(
        'bulk/',
        BulkMarkEntryView.as_view(),
        name='bulk-marks',
    ),

    # ========================================================
    # MY MARKS
    # ========================================================

    path(
        '',
        SubjectMarkListCreateView.as_view(),
        name='my-marks',
    ),

    # ========================================================
    # SEMESTER RESULTS
    # ========================================================

    path(
        'results/',
        SemesterResultView.as_view(),
        name='my-results',
    ),

    path(
        '<int:student_id>/results/',
        SemesterResultView.as_view(),
        name='student-results',
    ),

    # ========================================================
    # MARKS TREND
    # ========================================================

    path(
        'trend/',
        MarksTrendView.as_view(),
        name='my-trend',
    ),

    path(
        '<int:student_id>/trend/',
        MarksTrendView.as_view(),
        name='student-trend',
    ),

    # ========================================================
    # STUDENT SPECIFIC MARKS
    # ========================================================

    path(
        '<int:student_id>/',
        SubjectMarkListCreateView.as_view(),
        name='student-marks',
    ),
    path('student/dashboard/', StudentMarksDashboardView.as_view(), name='student-marks-dashboard'),
    path('student/dashboard/<int:student_id>/', StudentMarksDashboardView.as_view(), name='student-marks-dashboard-detail'),
]