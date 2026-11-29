# apps/notes/urls.py

from django.urls import path

from .views import (
    NoteListCreateView,
    NoteDetailView,
    NoteDownloadView,
    MyUploadedNotesView,
)


urlpatterns = [

    # --------------------------------------------------------
    # List published notes
    # Student / Proctor / Professor
    # --------------------------------------------------------

    path(
        '',
        NoteListCreateView.as_view(),
        name='notes',
    ),

    # --------------------------------------------------------
    # Professor's own uploads
    # --------------------------------------------------------

    path(
        'my-uploads/',
        MyUploadedNotesView.as_view(),
        name='my-uploads',
    ),

    # --------------------------------------------------------
    # Note detail
    # --------------------------------------------------------

    path(
        '<int:pk>/',
        NoteDetailView.as_view(),
        name='note-detail',
    ),

    # --------------------------------------------------------
    # Download
    # --------------------------------------------------------

    path(
        '<int:pk>/download/',
        NoteDownloadView.as_view(),
        name='note-download',
    ),
]