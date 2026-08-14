# apps/notes/models.py

from django.db import models
from accounts.models import User, Department
from attendance.models import Subject


class NoteCategory(models.TextChoices):
    NOTES      = 'notes',      'Class Notes'
    LAB_MANUAL = 'lab',        'Lab Manual'
    ASSIGNMENT = 'assignment', 'Assignment'
    SYLLABUS   = 'syllabus',   'Syllabus'
    REFERENCE  = 'reference',  'Reference Material'
    OTHER      = 'other',      'Other'


class Note(models.Model):
    title        = models.CharField(max_length=200)
    description  = models.TextField(blank=True)
    category     = models.CharField(max_length=20, choices=NoteCategory.choices, default=NoteCategory.NOTES)
    subject      = models.ForeignKey(Subject, on_delete=models.CASCADE, related_name='notes')
    semester     = models.IntegerField()
    department   = models.ForeignKey(Department, on_delete=models.SET_NULL, null=True)
    uploaded_by  = models.ForeignKey(User, on_delete=models.CASCADE, related_name='uploaded_notes')
    file         = models.FileField(upload_to='notes/')
    file_size    = models.BigIntegerField(default=0)   # bytes
    download_count = models.IntegerField(default=0)
    is_published = models.BooleanField(default=True)
    created_at   = models.DateTimeField(auto_now_add=True)
    updated_at   = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-created_at']

    def __str__(self):
        return f"{self.title} ({self.subject.code})"

    def save(self, *args, **kwargs):
        if self.file:
            try:
                self.file_size = self.file.size
            except Exception:
                pass
        super().save(*args, **kwargs)

    @property
    def file_size_display(self):
        size = self.file_size
        if size < 1024:        return f"{size} B"
        elif size < 1048576:   return f"{size/1024:.1f} KB"
        else:                  return f"{size/1048576:.1f} MB"


class NoteDownload(models.Model):
    """Track who downloaded what"""
    note        = models.ForeignKey(Note, on_delete=models.CASCADE, related_name='downloads')
    user        = models.ForeignKey(User, on_delete=models.CASCADE)
    downloaded_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-downloaded_at']
