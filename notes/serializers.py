# apps/notes/serializers.py

from rest_framework import serializers
from .models import Note, NoteDownload


class NoteSerializer(serializers.ModelSerializer):
    uploaded_by_name = serializers.CharField(source='uploaded_by.full_name', read_only=True)
    subject_name     = serializers.CharField(source='subject.name',          read_only=True)
    subject_code     = serializers.CharField(source='subject.code',          read_only=True)
    file_url         = serializers.SerializerMethodField()
    file_size_display = serializers.ReadOnlyField()

    class Meta:
        model  = Note
        fields = '__all__'
        read_only_fields = ['uploaded_by', 'download_count', 'file_size']

    def get_file_url(self, obj):
        request = self.context.get('request')
        if obj.file and request:
            return request.build_absolute_uri(obj.file.url)
        return None

    def create(self, validated_data):
        validated_data['uploaded_by'] = self.context['request'].user
        return super().create(validated_data)
