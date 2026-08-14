from django.contrib import admin
from .models import Subject, AttendanceSession, AttendanceRecord
admin.site.register(Subject)
admin.site.register(AttendanceSession)
admin.site.register(AttendanceRecord)
