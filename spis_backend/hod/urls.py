# apps/hod/urls.py

from django.urls import path

from .views import (
    HODDashboardView,
    ProctorMonitorView,
    DepartmentStatsView,
    ReassignStudentView,
    AssignStudentsView,
)


urlpatterns = [

    # ========================================================
    # HOD DASHBOARD
    # ========================================================

    path(
        'dashboard/',
        HODDashboardView.as_view(),
        name='hod-dashboard',
    ),

    # ========================================================
    # PROCTOR MONITOR
    # ========================================================

    path(
        'proctor/<int:proctor_id>/',
        ProctorMonitorView.as_view(),
        name='proctor-monitor',
    ),

    # ========================================================
    # DEPARTMENT STATISTICS
    # ========================================================

    path(
        'stats/',
        DepartmentStatsView.as_view(),
        name='dept-stats',
    ),

    # ========================================================
    # ASSIGN MULTIPLE STUDENTS TO PROCTOR
    # ========================================================

    path(
        'assign-students/',
        AssignStudentsView.as_view(),
        name='assign-students',
    ),

    # ========================================================
    # OLD SINGLE-STUDENT REASSIGNMENT
    #
    # Kept for backward compatibility.
    # HOD UI will use assign-students/ instead.
    # ========================================================

    path(
        'reassign-student/',
        ReassignStudentView.as_view(),
        name='reassign-student',
    ),
]