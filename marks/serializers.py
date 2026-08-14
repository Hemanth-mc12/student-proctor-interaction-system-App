# apps/marks/serializers.py

from rest_framework import serializers
from .models import SubjectMark, SemesterResult


class SubjectMarkSerializer(serializers.ModelSerializer):
    student_name = serializers.CharField(source='student.full_name', read_only=True)
    subject_name = serializers.CharField(source='subject.name', read_only=True)
    subject_code = serializers.CharField(source='subject.code', read_only=True)
    percentage   = serializers.SerializerMethodField()

    class Meta:
        model  = SubjectMark
        fields = '__all__'
        read_only_fields = ['grade', 'entered_by', 'entered_at']

    def get_percentage(self, obj):
        return round(float(obj.marks) / float(obj.max_marks) * 100, 1)

    def create(self, validated_data):
        validated_data['entered_by'] = self.context['request'].user
        return super().create(validated_data)


class SemesterResultSerializer(serializers.ModelSerializer):
    student_name = serializers.CharField(source='student.full_name', read_only=True)

    class Meta:
        model  = SemesterResult
        fields = '__all__'


class BulkMarkSerializer(serializers.Serializer):
    """Enter marks for multiple students at once"""
    subject_id  = serializers.IntegerField()
    semester    = serializers.IntegerField()
    exam_type   = serializers.CharField()
    max_marks   = serializers.DecimalField(max_digits=5, decimal_places=2)
    entries     = serializers.ListField(child=serializers.DictField())
    # entries: [{student_id, marks}, ...]
