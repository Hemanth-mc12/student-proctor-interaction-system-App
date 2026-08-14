from rest_framework import serializers
from .models import StudentProfile


class StudentProfileSerializer(serializers.ModelSerializer):
    full_name = serializers.ReadOnlyField()
    email = serializers.ReadOnlyField()

    # Return the User ID connected to this StudentProfile
    user = serializers.IntegerField(
        source='user.id',
        read_only=True
    )

    class Meta:
        model = StudentProfile
        fields = [
            'id',
            'user',
            'full_name',
            'email',
            'roll_number',
            'usn',
            'semester',
            'section',
            'batch_year',
            'date_of_birth',
            'gender',
            'blood_group',
            'address',
            'parent_name',
            'parent_phone',
            'cgpa',
            'created_at',
            'updated_at',
        ]