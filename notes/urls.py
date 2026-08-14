# apps/notes/urls.py
from django.urls import path
from .views import NoteListCreateView, NoteDetailView, NoteDownloadView, MyUploadedNotesView

urlpatterns = [
    path('',              NoteListCreateView.as_view(),  name='notes'),
    path('<int:pk>/',     NoteDetailView.as_view(),      name='note-detail'),
    path('<int:pk>/download/', NoteDownloadView.as_view(), name='note-download'),
    path('my-uploads/',   MyUploadedNotesView.as_view(), name='my-uploads'),
]
