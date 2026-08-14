# apps/attendance/urls.py
from django.urls import path
from .views import (
    SubjectListCreateView, AttendanceSessionView,
    BulkAttendanceView, StudentAttendanceSummaryView,
    AttendanceDetailView,
)

urlpatterns = [
    path('subjects/',                               SubjectListCreateView.as_view(),    name='subjects'),
    path('subjects/<int:subject_id>/sessions/',     AttendanceSessionView.as_view(),    name='sessions'),
    path('bulk/',                                   BulkAttendanceView.as_view(),       name='bulk-attendance'),
    path('summary/',                                StudentAttendanceSummaryView.as_view(), name='my-summary'),
    path('<int:student_id>/summary/',               StudentAttendanceSummaryView.as_view(), name='student-summary'),
    path('<int:student_id>/subject/<int:subject_id>/', AttendanceDetailView.as_view(), name='attendance-detail'),
]
