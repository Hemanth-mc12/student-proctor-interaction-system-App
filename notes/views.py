# apps/notes/views.py

from rest_framework import generics, permissions, status, filters
from rest_framework.views import APIView
from rest_framework.response import Response
from django.http import FileResponse
from django.shortcuts import get_object_or_404
from .models import Note, NoteDownload
from .serializers import NoteSerializer
import django_filters


class NoteFilter(django_filters.FilterSet):
    semester   = django_filters.NumberFilter(field_name='semester')
    category   = django_filters.CharFilter(field_name='category')
    subject    = django_filters.NumberFilter(field_name='subject')
    department = django_filters.CharFilter(field_name='department__code')

    class Meta:
        model  = Note
        fields = ['semester', 'category', 'subject', 'department']


class NoteListCreateView(generics.ListCreateAPIView):
    serializer_class   = NoteSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends    = [filters.SearchFilter, filters.OrderingFilter]
    search_fields      = ['title', 'description', 'subject__name', 'subject__code']
    ordering_fields    = ['created_at', 'title', 'download_count']

    def get_queryset(self):
        qs  = Note.objects.filter(is_published=True)
        sem = self.request.query_params.get('semester')
        cat = self.request.query_params.get('category')
        sub = self.request.query_params.get('subject')
        dept = self.request.query_params.get('department')
        if sem:  qs = qs.filter(semester=sem)
        if cat:  qs = qs.filter(category=cat)
        if sub:  qs = qs.filter(subject_id=sub)
        if dept: qs = qs.filter(department__code=dept)
        return qs


class NoteDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class   = NoteSerializer
    permission_classes = [permissions.IsAuthenticated]
    queryset           = Note.objects.all()


class NoteDownloadView(APIView):
    """Serve file and increment download count"""
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request, pk):
        note = get_object_or_404(Note, pk=pk)
        # Track download
        NoteDownload.objects.create(note=note, user=request.user)
        note.download_count += 1
        note.save(update_fields=['download_count'])

        response = FileResponse(
            note.file.open('rb'),
            content_type='application/octet-stream',
        )
        response['Content-Disposition'] = f'attachment; filename="{note.file.name.split("/")[-1]}"'
        return response


class MyUploadedNotesView(generics.ListAPIView):
    """Professor sees their own uploads"""
    serializer_class   = NoteSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return Note.objects.filter(uploaded_by=self.request.user)
