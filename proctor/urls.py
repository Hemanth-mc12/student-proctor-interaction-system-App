from django.urls import path

from .views import (
    ProctorDashboardView,
    ProctorStudentsView,
)


urlpatterns = [
    path(
        'dashboard/',
        ProctorDashboardView.as_view(),
        name='proctor-dashboard',
    ),

    path(
        'students/',
        ProctorStudentsView.as_view(),
        name='proctor-students',
    ),
]