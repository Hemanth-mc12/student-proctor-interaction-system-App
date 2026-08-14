# apps/accounts/permissions.py

from rest_framework.permissions import BasePermission
from .models import User


class IsAdminOrHOD(BasePermission):
    def has_permission(self, request, view):
        return request.user.role in [User.Role.ADMIN, User.Role.HOD]


class IsProctor(BasePermission):
    def has_permission(self, request, view):
        return request.user.role == User.Role.PROCTOR


class IsProfessor(BasePermission):
    def has_permission(self, request, view):
        return request.user.role == User.Role.PROFESSOR


class IsStudent(BasePermission):
    def has_permission(self, request, view):
        return request.user.role == User.Role.STUDENT


class IsParent(BasePermission):
    def has_permission(self, request, view):
        return request.user.role == User.Role.PARENT


class IsSelf(BasePermission):
    def has_object_permission(self, request, view, obj):
        return obj == request.user


class IsProctorOrHOD(BasePermission):
    def has_permission(self, request, view):
        return request.user.role in [
            User.Role.PROCTOR, User.Role.HOD, User.Role.ADMIN
        ]


class IsStaff(BasePermission):
    """Any staff member: proctor, professor, hod, admin"""
    def has_permission(self, request, view):
        return request.user.role in [
            User.Role.PROCTOR, User.Role.PROFESSOR,
            User.Role.HOD, User.Role.ADMIN
        ]
