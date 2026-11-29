# apps/attendance/serializers.py

from rest_framework import serializers

from .models import (
    Subject,
    AttendanceSession,
    AttendanceRecord,
)


# ============================================================
# SUBJECT SERIALIZER
# ============================================================

class SubjectSerializer(serializers.ModelSerializer):

    professor_name = serializers.CharField(
        source='professor.full_name',
        read_only=True
    )

    department_name = serializers.CharField(
        source='department.name',
        read_only=True
    )

    class Meta:
        model = Subject

        fields = [
            'id',
            'name',
            'code',
            'semester',
            'section',
            'department',
            'department_name',
            'professor',
            'professor_name',
            'credits',
            'is_lab',
        ]

        read_only_fields = [
            'id',
            'professor',
        ]


# ============================================================
# ATTENDANCE RECORD SERIALIZER
# ============================================================

class AttendanceRecordSerializer(
    serializers.ModelSerializer
):

    student_name = serializers.CharField(
        source='student.full_name',
        read_only=True
    )

    student_username = serializers.CharField(
        source='student.username',
        read_only=True
    )

    class Meta:
        model = AttendanceRecord

        fields = [
            'id',
            'session',
            'student',
            'student_name',
            'student_username',
            'subject',
            'status',
            'marked_by',
            'remark',
            'created_at',
        ]

        read_only_fields = [
            'id',
            'marked_by',
            'created_at',
        ]


# ============================================================
# ATTENDANCE SESSION SERIALIZER
# ============================================================

class AttendanceSessionSerializer(
    serializers.ModelSerializer
):

    # Records belonging to this session
    records = AttendanceRecordSerializer(
        many=True,
        read_only=True
    )

    # Display subject name
    subject_name = serializers.CharField(
        source='subject.name',
        read_only=True
    )

    # Display subject code
    subject_code = serializers.CharField(
        source='subject.code',
        read_only=True
    )

    # Display section
    section = serializers.CharField(
        source='subject.section',
        read_only=True
    )

    # Display professor name
    professor_name = serializers.CharField(
        source='professor.full_name',
        read_only=True
    )

    class Meta:
        model = AttendanceSession

        fields = [
            'id',

            # Subject
            'subject',
            'subject_name',
            'subject_code',
            'section',

            # Professor
            'professor',
            'professor_name',

            # Session
            'date',
            'hour',
            'topic',

            # Attendance records
            'records',

            # Time
            'created_at',
        ]

        # These are automatically assigned by the backend.
        #
        # subject comes from:
        # /attendance/subjects/<subject_id>/sessions/
        #
        # professor comes from:
        # request.user
        read_only_fields = [
            'id',
            'subject',
            'professor',
            'created_at',
        ]


# ============================================================
# BULK ATTENDANCE SERIALIZER
# ============================================================

class BulkAttendanceSerializer(
    serializers.Serializer
):

    session_id = serializers.IntegerField()

    records = serializers.ListField(
        child=serializers.DictField()
    )

    def validate_records(self, value):

        valid_statuses = [
            'present',
            'absent',
            'late',
            'od',
        ]

        for record in value:

            if 'student_id' not in record:
                raise serializers.ValidationError(
                    'Each attendance record must contain student_id.'
                )

            status_value = record.get(
                'status',
                'absent'
            )

            if status_value not in valid_statuses:
                raise serializers.ValidationError(
                    f'Invalid attendance status: '
                    f'{status_value}. '
                    f'Allowed values are: '
                    f'{", ".join(valid_statuses)}.'
                )

        return value


# ============================================================
# ATTENDANCE SUMMARY SERIALIZER
# ============================================================

class AttendanceSummarySerializer(
    serializers.Serializer
):

    subject_id = serializers.IntegerField()

    subject_name = serializers.CharField()

    subject_code = serializers.CharField()

    total = serializers.IntegerField()

    present = serializers.IntegerField()

    absent = serializers.IntegerField()

    percentage = serializers.FloatField()