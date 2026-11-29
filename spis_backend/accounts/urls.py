from django.urls import path
from rest_framework_simplejwt.views import TokenRefreshView

from .views import (
    CustomTokenObtainPairView,
    RegisterView,
    LogoutView,
    MeView,
    ChangePasswordView,
    UserListView,
    DepartmentListView,
    ProctorStudentMappingView,
    MyStudentsView,
    ParentStudentMappingView,
    ChatUsersView,
    ForgotPasswordView,
    VerifyResetOTPView,
    ResetPasswordView,
    AdminUserListView,
    BulkCSVUserUploadView,
    AssignProctorView,
    AssignHODView,
    AdminUserControlView,
)

urlpatterns = [
    path('login/', CustomTokenObtainPairView.as_view(), name='login'),
    path('register/', RegisterView.as_view(), name='register'),
    path('logout/', LogoutView.as_view(), name='logout'),
    path('token/refresh/', TokenRefreshView.as_view(), name='token-refresh'),
    path('me/', MeView.as_view(), name='me'),
    path('change-password/', ChangePasswordView.as_view(), name='change-password'),
    path('users/', UserListView.as_view(), name='users'),
    path('departments/', DepartmentListView.as_view(), name='departments'),
    path('proctor-mappings/', ProctorStudentMappingView.as_view(), name='proctor-mappings'),
    path('my-students/', MyStudentsView.as_view(), name='my-students'),
    path('parent-mappings/', ParentStudentMappingView.as_view(), name='parent-mappings'),

    # ========================================================
    # CHAT USERS
    # ========================================================
    path('chat-users/', ChatUsersView.as_view(), name='chat-users'),

    # ========================================================
    # FORGOT PASSWORD
    # ========================================================
    path('forgot-password/', ForgotPasswordView.as_view(), name='forgot-password'),
    path('verify-reset-otp/', VerifyResetOTPView.as_view(), name='verify-reset-otp'),
    path('reset-password/', ResetPasswordView.as_view(), name='reset-password'),

    # ========================================================
    # ADMIN USER & ROLE MANAGEMENT
    # ========================================================
    path('admin/users/', AdminUserListView.as_view(), name='admin-user-list'),
    path('admin/upload-csv/', BulkCSVUserUploadView.as_view(), name='admin-upload-csv'),
    path('admin/assign-proctor/', AssignProctorView.as_view(), name='admin-assign-proctor'),
    path('admin/assign-hod/', AssignHODView.as_view(), name='admin-assign-hod'),
    path('admin/users/<int:user_id>/control/', AdminUserControlView.as_view(), name='admin-user-control'),
]