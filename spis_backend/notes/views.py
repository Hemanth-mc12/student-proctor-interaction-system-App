# apps/notes/views.py

from django.shortcuts import get_object_or_404
from django.http import FileResponse

from rest_framework import (
    generics,
    permissions,
    filters,
    status,
)
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework.parsers import (
    MultiPartParser,
    FormParser,
    JSONParser,
)

from .models import Note, NoteDownload
from .serializers import NoteSerializer


# ============================================================
# LIST + CREATE NOTES
# ============================================================

class NoteListCreateView(generics.ListCreateAPIView):

    serializer_class = NoteSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    parser_classes = [
        MultiPartParser,
        FormParser,
        JSONParser,
    ]

    filter_backends = [
        filters.SearchFilter,
        filters.OrderingFilter,
    ]

    search_fields = [
        'title',
        'description',
        'subject__name',
        'subject__code',
    ]

    ordering_fields = [
        'created_at',
        'title',
        'download_count',
    ]

    ordering = [
        '-created_at'
    ]

    def get_queryset(self):

        # ====================================================
        # ALL UPLOADED MATERIALS
        #
        # Student / Proctor / Professor can see materials.
        #
        # IMPORTANT:
        # Do NOT use:
        #
        #     .filter(is_published=True)
        #
        # because existing database files may have
        # is_published=False.
        # ====================================================

        queryset = (
            Note.objects
            .select_related(
                'subject',
                'department',
                'uploaded_by',
            )
        )

        # ----------------------------------------------------
        # Semester
        # ----------------------------------------------------

        semester = self.request.query_params.get(
            'semester'
        )

        if semester:
            queryset = queryset.filter(
                semester=semester
            )

        # ----------------------------------------------------
        # Category
        # ----------------------------------------------------

        category = self.request.query_params.get(
            'category'
        )

        if category:
            queryset = queryset.filter(
                category=category
            )

        # ----------------------------------------------------
        # Subject
        # ----------------------------------------------------

        subject = self.request.query_params.get(
            'subject'
        )

        if subject:
            queryset = queryset.filter(
                subject_id=subject
            )

        # ----------------------------------------------------
        # Department
        # ----------------------------------------------------

        department = self.request.query_params.get(
            'department'
        )

        if department:
            queryset = queryset.filter(
                department__code=department
            )

        return queryset

    # ========================================================
    # CREATE NOTE
    # ========================================================

    def create(
        self,
        request,
        *args,
        **kwargs
    ):

        serializer = self.get_serializer(
            data=request.data
        )

        serializer.is_valid(
            raise_exception=True
        )

        note = serializer.save()

        return Response(
            NoteSerializer(
                note,
                context={
                    'request': request
                },
            ).data,
            status=status.HTTP_201_CREATED,
        )


# ============================================================
# NOTE DETAIL
# ============================================================

class NoteDetailView(
    generics.RetrieveUpdateDestroyAPIView
):

    serializer_class = NoteSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    parser_classes = [
        MultiPartParser,
        FormParser,
        JSONParser,
    ]

    queryset = (
        Note.objects
        .select_related(
            'subject',
            'department',
            'uploaded_by',
        )
    )


# ============================================================
# DOWNLOAD NOTE
# ============================================================

class NoteDownloadView(APIView):

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get(
        self,
        request,
        pk
    ):

        # ----------------------------------------------------
        # Get the note
        # ----------------------------------------------------

        note = get_object_or_404(
            Note,
            pk=pk,
        )

        # ----------------------------------------------------
        # Check file
        # ----------------------------------------------------

        if not note.file:

            return Response(
                {
                    'detail':
                        'This material does not have a file.'
                },
                status=status.HTTP_404_NOT_FOUND,
            )

        # ----------------------------------------------------
        # Open actual uploaded file
        # ----------------------------------------------------

        try:

            file_handle = note.file.open('rb')

        except Exception:

            return Response(
                {
                    'detail':
                        'The uploaded file could not be found.'
                },
                status=status.HTTP_404_NOT_FOUND,
            )

        # ----------------------------------------------------
        # Record download
        # ----------------------------------------------------

        NoteDownload.objects.create(
            note=note,
            user=request.user,
        )

        # ----------------------------------------------------
        # Increase download count
        # ----------------------------------------------------

        note.download_count += 1

        note.save(
            update_fields=[
                'download_count'
            ]
        )

        # ----------------------------------------------------
        # Get original filename
        # ----------------------------------------------------

        filename = (
            note.file.name
            .split('/')[-1]
        )

        # ----------------------------------------------------
        # Return actual file
        # ----------------------------------------------------

        response = FileResponse(
            file_handle,
            content_type='application/octet-stream',
        )

        response[
            'Content-Disposition'
        ] = (
            f'attachment; '
            f'filename="{filename}"'
        )

        return response


# ============================================================
# PROFESSOR'S OWN UPLOADS
# ============================================================

class MyUploadedNotesView(
    generics.ListAPIView
):

    serializer_class = NoteSerializer

    permission_classes = [
        permissions.IsAuthenticated
    ]

    def get_queryset(self):

        return (
            Note.objects
            .filter(
                uploaded_by=self.request.user
            )
            .select_related(
                'subject',
                'department',
                'uploaded_by',
            )
        )