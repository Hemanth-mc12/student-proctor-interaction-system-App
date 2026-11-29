# apps/marks/serializers.py

from rest_framework import serializers

from .models import (
    SubjectMark,
    SemesterResult,
    StudentSubjectResult,
)


# ============================================================
# SUBJECT MARK SERIALIZER
# ============================================================

class SubjectMarkSerializer(
    serializers.ModelSerializer
):

    student_name = serializers.CharField(
        source='student.full_name',
        read_only=True
    )

    subject_name = serializers.CharField(
        source='subject.name',
        read_only=True
    )

    subject_code = serializers.CharField(
        source='subject.code',
        read_only=True
    )

    percentage = serializers.SerializerMethodField()

    class Meta:
        model = SubjectMark

        fields = '__all__'

        read_only_fields = [
            'id',
            'grade',
            'entered_by',
            'entered_at',
        ]

    def get_percentage(self, obj):

        if not obj.max_marks:
            return 0

        return round(
            float(obj.marks)
            / float(obj.max_marks)
            * 100,
            1
        )

    def create(self, validated_data):

        validated_data['entered_by'] = (
            self.context['request'].user
        )

        return super().create(
            validated_data
        )


# ============================================================
# FINAL SUBJECT RESULT SERIALIZER
# ============================================================

class StudentSubjectResultSerializer(
    serializers.ModelSerializer
):

    student_name = serializers.CharField(
        source='student.full_name',
        read_only=True
    )

    usn = serializers.CharField(
        source='student.student_profile.usn',
        read_only=True
    )

    subject_name = serializers.CharField(
        source='subject.name',
        read_only=True
    )

    subject_code = serializers.CharField(
        source='subject.code',
        read_only=True
    )

    class Meta:
        model = StudentSubjectResult

        fields = [
            'id',

            'student',
            'student_name',
            'usn',

            'subject',
            'subject_name',
            'subject_code',

            'semester',

            'ia1',
            'ia2',

            'total_internal',

            'external',

            'total_marks',

            'result',

            'updated_at',
        ]

        read_only_fields = [
            'id',
            'student_name',
            'usn',
            'subject_name',
            'subject_code',
            'total_internal',
            'total_marks',
            'result',
            'updated_at',
        ]


# ============================================================
# SEMESTER RESULT SERIALIZER
# ============================================================

class SemesterResultSerializer(
    serializers.ModelSerializer
):

    student_name = serializers.CharField(
        source='student.full_name',
        read_only=True
    )

    class Meta:
        model = SemesterResult

        fields = '__all__'


# ============================================================
# BULK MARK SERIALIZER
# ============================================================

class BulkMarkSerializer(
    serializers.Serializer
):

    subject_id = serializers.IntegerField()

    semester = serializers.IntegerField()

    exam_type = serializers.ChoiceField(
        choices=[
            'ia1',
            'ia2',
            'semester',
        ]
    )

    max_marks = serializers.DecimalField(
        max_digits=5,
        decimal_places=2
    )

    entries = serializers.ListField(
        child=serializers.DictField()
    )

    def validate(self, attrs):

        exam_type = attrs['exam_type']
        max_marks = attrs['max_marks']

        # IA1 and IA2 are out of 25
        if exam_type in ['ia1', 'ia2']:

            if max_marks != 25:

                raise serializers.ValidationError({
                    'max_marks':
                        'IA1 and IA2 must be out of 25.'
                })

        # External is out of 100
        if exam_type == 'semester':

            if max_marks != 100:

                raise serializers.ValidationError({
                    'max_marks':
                        'External marks must be out of 100.'
                })

        return attrs