from django.contrib import admin
from .models import StudentProfile


@admin.register(StudentProfile)
class StudentProfileAdmin(admin.ModelAdmin):
    list_display = (
        'id',
        'user',
        'usn',
        'roll_number',
        'semester',
        'section',
        'cgpa',
    )

    search_fields = (
        'user__username',
        'user__first_name',
        'user__last_name',
        'usn',
        'roll_number',
    )

    list_filter = (
        'semester',
        'section',
        'batch_year',
    )