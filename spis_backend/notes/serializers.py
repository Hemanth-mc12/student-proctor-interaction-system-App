from rest_framework import serializers

from .models import Note


class NoteSerializer(serializers.ModelSerializer):

    uploaded_by_name = serializers.CharField(
        source='uploaded_by.full_name',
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

    file_url = serializers.SerializerMethodField()

    file_size_display = serializers.ReadOnlyField()

    class Meta:
        model = Note

        fields = [
            'id',

            'title',
            'description',
            'category',

            'subject',
            'subject_name',
            'subject_code',

            'semester',
            'department',

            'uploaded_by',
            'uploaded_by_name',

            'file',
            'file_url',

            'file_size',
            'file_size_display',

            'download_count',

            'is_published',

            'created_at',
            'updated_at',
        ]

        read_only_fields = [
            'id',

            'uploaded_by',
            'uploaded_by_name',

            'subject_name',
            'subject_code',

            'semester',
            'department',

            'download_count',
            'file_size',

            'file_url',
            'file_size_display',

            'created_at',
            'updated_at',
        ]

    # ============================================================
    # FILE URL
    # ============================================================

    def get_file_url(self, obj):

        request = self.context.get('request')

        if obj.file and request:
            return request.build_absolute_uri(
                obj.file.url
            )

        return None

    # ============================================================
    # CREATE NOTE
    # ============================================================

    def create(self, validated_data):

        request = self.context.get('request')

        if request is None:
            raise serializers.ValidationError(
                'Request context is required.'
            )

        user = request.user

        subject = validated_data.get('subject')

        if subject is None:
            raise serializers.ValidationError({
                'subject': 'Subject is required.'
            })

        # --------------------------------------------------------
        # Get semester and department from Subject
        # --------------------------------------------------------

        validated_data['semester'] = subject.semester

        validated_data['department'] = subject.department

        # --------------------------------------------------------
        # Automatically set uploader
        # --------------------------------------------------------

        validated_data['uploaded_by'] = user

        # --------------------------------------------------------
        # Automatically publish uploaded material
        #
        # Professor uploads:
        #     is_published = True
        #
        # Therefore Student and Proctor can see it immediately.
        # --------------------------------------------------------

        validated_data['is_published'] = True

        return super().create(
            validated_data
        )

    # ============================================================
    # UPDATE NOTE
    # ============================================================

    def update(
        self,
        instance,
        validated_data
    ):

        # These fields are controlled automatically.

        validated_data.pop(
            'semester',
            None
        )

        validated_data.pop(
            'department',
            None
        )

        validated_data.pop(
            'uploaded_by',
            None
        )

        return super().update(
            instance,
            validated_data
        )