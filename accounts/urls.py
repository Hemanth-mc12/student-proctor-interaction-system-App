# apps/accounts/urls.py

from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView
from .views import (
    CustomTokenObtainPairView, RegisterView, LogoutView,
    MeView, ChangePasswordView, UserListView, DepartmentListView,
    ProctorStudentMappingView, MyStudentsView, ParentStudentMappingView,
)

urlpatterns = [
    path('login/',              CustomTokenObtainPairView.as_view(),  name='login'),
    path('register/',           RegisterView.as_view(),               name='register'),
    path('logout/',             LogoutView.as_view(),                 name='logout'),
    path('token/refresh/',      TokenRefreshView.as_view(),           name='token-refresh'),
    path('me/',                 MeView.as_view(),                     name='me'),
    path('change-password/',    ChangePasswordView.as_view(),         name='change-password'),
    path('users/',              UserListView.as_view(),               name='users'),
    path('departments/',        DepartmentListView.as_view(),         name='departments'),
    path('proctor-mappings/',   ProctorStudentMappingView.as_view(),  name='proctor-mappings'),
    path('my-students/',        MyStudentsView.as_view(),             name='my-students'),
    path('parent-mappings/',    ParentStudentMappingView.as_view(),   name='parent-mappings'),
]
