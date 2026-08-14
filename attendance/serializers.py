# apps/attendance/serializers.py

from rest_framework import serializers
from .models import Subject, AttendanceSession, AttendanceRecord


class SubjectSerializer(serializers.ModelSerializer):
    professor_name = serializers.CharField(source='professor.full_name', read_only=True)

    class Meta:
        model = Subject
        fields = '__all__'


class AttendanceRecordSerializer(serializers.ModelSerializer):
    student_name = serializers.CharField(source='student.full_name', read_only=True)

    class Meta:
        model = AttendanceRecord
        fields = '__all__'
        read_only_fields = ['marked_by']


class AttendanceSessionSerializer(serializers.ModelSerializer):
    records      = AttendanceRecordSerializer(many=True, read_only=True)
    subject_name = serializers.CharField(source='subject.name', read_only=True)
    subject_code = serializers.CharField(source='subject.code', read_only=True)

    class Meta:
        model = AttendanceSession
        fields = '__all__'
        read_only_fields = ['professor']


class BulkAttendanceSerializer(serializers.Serializer):
    """Take attendance for a whole class at once"""
    session_id = serializers.IntegerField()
    records = serializers.ListField(child=serializers.DictField())
    # records: [{student_id: 1, status: 'present'}, ...]


class AttendanceSummarySerializer(serializers.Serializer):
    subject_id   = serializers.IntegerField()
    subject_name = serializers.CharField()
    subject_code = serializers.CharField()
    total        = serializers.IntegerField()
    present      = serializers.IntegerField()
    absent       = serializers.IntegerField()
    percentage   = serializers.FloatField()
