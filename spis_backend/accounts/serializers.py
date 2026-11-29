# apps/accounts/serializers.py

from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer
from django.contrib.auth.password_validation import validate_password
from .models import User, Department, ProctorStudentMapping, ParentStudentMapping


class DepartmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Department
        fields = ['id', 'name', 'code']


class UserSerializer(serializers.ModelSerializer):
    department_name = serializers.CharField(
        source='department.name', read_only=True)
    profile_pic_url = serializers.SerializerMethodField()
    is_proctor = serializers.SerializerMethodField()
    is_professor = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = [
            'id', 'username', 'email', 'first_name', 'last_name',
            'full_name', 'role', 'is_proctor', 'is_professor',
            'phone', 'profile_pic', 'profile_pic_url',
            'department', 'department_name', 'employee_id', 'is_active',
            'created_at',
        ]
        read_only_fields = ['id', 'created_at', 'full_name']

    def get_profile_pic_url(self, obj):
        request = self.context.get('request')
        if obj.profile_pic and request:
            return request.build_absolute_uri(obj.profile_pic.url)
        return None

    def get_is_proctor(self, obj):
        if obj.role == 'proctor':
            return True
        if obj.role == 'professor':
            return ProctorStudentMapping.objects.filter(proctor=obj).exists()
        return False

    def get_is_professor(self, obj):
        return obj.role in ('professor', 'proctor')


class RegisterSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True, validators=[validate_password])
    password2 = serializers.CharField(write_only=True)

    class Meta:
        model = User
        fields = [
            'username', 'email', 'password', 'password2',
            'first_name', 'last_name', 'role', 'phone',
            'department', 'employee_id',
        ]

    def validate(self, attrs):
        if attrs['password'] != attrs.pop('password2'):
            raise serializers.ValidationError({'password': 'Passwords do not match.'})
        return attrs

    def create(self, validated_data):
        user = User.objects.create_user(**validated_data)
        return user


class CustomTokenObtainPairSerializer(TokenObtainPairSerializer):
    """Adds user info to JWT token response"""
    def validate(self, attrs):
        data = super().validate(attrs)
        data['user'] = UserSerializer(self.user, context=self.context).data
        return data


class ProctorStudentMappingSerializer(serializers.ModelSerializer):
    student_name = serializers.CharField(source='student.full_name', read_only=True)
    proctor_name = serializers.CharField(source='proctor.full_name', read_only=True)
    student_detail = UserSerializer(source='student', read_only=True)

    class Meta:
        model = ProctorStudentMapping
        fields = ['id', 'proctor', 'proctor_name', 'student',
                  'student_name', 'student_detail', 'assigned_at']


class ParentStudentMappingSerializer(serializers.ModelSerializer):
    student_name = serializers.CharField(source='student.full_name', read_only=True)

    class Meta:
        model = ParentStudentMapping
        fields = ['id', 'parent', 'student', 'student_name']


class ChangePasswordSerializer(serializers.Serializer):
    old_password = serializers.CharField(required=True)
    new_password = serializers.CharField(required=True, validators=[validate_password])


# ============================================================
# FORGOT PASSWORD SERIALIZERS
# ============================================================

class ForgotPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField(required=True)


class VerifyResetOTPSerializer(serializers.Serializer):
    email = serializers.EmailField(required=True)
    otp = serializers.CharField(
        required=True,
        min_length=6,
        max_length=6
    )


class ResetPasswordSerializer(serializers.Serializer):
    email = serializers.EmailField(required=True)
    otp = serializers.CharField(
        required=True,
        min_length=6,
        max_length=6
    )
    new_password = serializers.CharField(
        required=True,
        write_only=True,
        validators=[validate_password]
    )
    confirm_password = serializers.CharField(
        required=True,
        write_only=True
    )

    def validate(self, attrs):
        if attrs['new_password'] != attrs['confirm_password']:
            raise serializers.ValidationError({
                'new_password': 'Passwords do not match.'
            })

        return attrs