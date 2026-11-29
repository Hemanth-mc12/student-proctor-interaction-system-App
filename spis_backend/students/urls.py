from django.urls import path

from .views import (
    StudentListView,
    StudentDetailView,
    MyStudentProfileView,
)

urlpatterns = [
    # All students / proctor's assigned students
    path(
        '',
        StudentListView.as_view(),
        name='student-list',
    ),

    # Logged-in student's own profile
    path(
        'profile/',
        MyStudentProfileView.as_view(),
        name='my-student-profile',
    ),

    # Individual student
    path(
        '<int:pk>/',
        StudentDetailView.as_view(),
        name='student-detail',
    ),
]