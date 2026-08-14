# apps/hod/urls.py
from django.urls import path
from .views import HODDashboardView, ProctorMonitorView, DepartmentStatsView

urlpatterns = [
    path('dashboard/',                       HODDashboardView.as_view(),   name='hod-dashboard'),
    path('proctor/<int:proctor_id>/',        ProctorMonitorView.as_view(), name='proctor-monitor'),
    path('stats/',                           DepartmentStatsView.as_view(), name='dept-stats'),
]
