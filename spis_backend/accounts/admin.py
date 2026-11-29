from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import User, Department, ProctorStudentMapping, ParentStudentMapping

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    list_display  = ['username', 'full_name', 'email', 'role', 'department', 'is_active']
    list_filter   = ['role', 'department', 'is_active']
    search_fields = ['username', 'first_name', 'last_name', 'email']
    fieldsets     = UserAdmin.fieldsets + (
        ('SPIS Info', {'fields': ('role', 'phone', 'department', 'employee_id', 'profile_pic')}),
    )

admin.site.register(Department)
admin.site.register(ProctorStudentMapping)
admin.site.register(ParentStudentMapping)
