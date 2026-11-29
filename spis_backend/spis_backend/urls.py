"""
URL configuration for spis_backend project.
"""

from django.contrib import admin
from django.urls import path, include

from django.conf import settings
from django.conf.urls.static import static


# ============================================================
# URL PATTERNS
# ============================================================

urlpatterns = [

    # ========================================================
    # DJANGO ADMIN
    # ========================================================

    path(
        'admin/',
        admin.site.urls,
    ),


    # ========================================================
    # AUTHENTICATION
    # ========================================================

    path(
        'api/v1/auth/',
        include('accounts.urls'),
    ),


    # ========================================================
    # ATTENDANCE
    # ========================================================

    path(
        'api/v1/attendance/',
        include('attendance.urls'),
    ),


    # ========================================================
    # MARKS
    # ========================================================

    path(
        'api/v1/marks/',
        include('marks.urls'),
    ),


    # ========================================================
    # NOTES
    # ========================================================

    path(
        'api/v1/notes/',
        include('notes.urls'),
    ),


    # ========================================================
    # STUDENTS
    # ========================================================

    path(
        'api/v1/students/',
        include('students.urls'),
    ),


    # ========================================================
    # HOD
    # ========================================================

    path(
        'api/v1/hod/',
        include('hod.urls'),
    ),


    # ========================================================
    # CHAT
    # ========================================================

    path(
        'api/v1/chat/',
        include('chat.urls'),
    ),


    # ========================================================
    # CHATBOT
    # ========================================================

    path(
        'api/v1/chatbot/',
        include('chatbot.urls'),
    ),


    # ========================================================
    # PROCTOR
    # ========================================================

    path(
        'api/v1/proctor/',
        include('proctor.urls'),
    ),
]


# ============================================================
# MEDIA FILES
# ============================================================
#
# During local development, Django will serve uploaded files
# from MEDIA_ROOT using MEDIA_URL.
#
# Example:
#
# /media/chat_files/example.pdf
#
# ============================================================

if settings.DEBUG:

    urlpatterns += static(
        settings.MEDIA_URL,
        document_root=settings.MEDIA_ROOT,
    )