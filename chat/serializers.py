# apps/chat/serializers.py

from rest_framework import serializers
from .models import ChatGroup, GroupMembership, Message, MessageReadStatus
from accounts.serializers import UserSerializer


class MessageSerializer(serializers.ModelSerializer):
    sender_name   = serializers.CharField(source='sender.full_name', read_only=True)
    sender_role   = serializers.CharField(source='sender.role',      read_only=True)
    file_url      = serializers.SerializerMethodField()
    reply_preview = serializers.SerializerMethodField()

    class Meta:
        model  = Message
        fields = [
            'id', 'group', 'sender', 'sender_name', 'sender_role',
            'content', 'msg_type', 'file', 'file_url', 'file_name',
            'reply_to', 'reply_preview', 'is_deleted', 'sent_at', 'edited_at',
        ]
        read_only_fields = ['sender', 'sent_at', 'edited_at']

    def get_file_url(self, obj):
        request = self.context.get('request')
        if obj.file and request:
            return request.build_absolute_uri(obj.file.url)
        return None

    def get_reply_preview(self, obj):
        if obj.reply_to:
            return {
                'id':      obj.reply_to.id,
                'sender':  obj.reply_to.sender.full_name,
                'content': obj.reply_to.content[:80],
            }
        return None


class GroupMembershipSerializer(serializers.ModelSerializer):
    user_detail = UserSerializer(source='user', read_only=True)

    class Meta:
        model  = GroupMembership
        fields = ['id', 'user', 'user_detail', 'role', 'joined_at', 'is_muted']


class ChatGroupSerializer(serializers.ModelSerializer):
    members_detail  = UserSerializer(source='members', many=True, read_only=True)
    last_message    = serializers.SerializerMethodField()
    unread_count    = serializers.SerializerMethodField()
    display_name    = serializers.SerializerMethodField()

    class Meta:
        model  = ChatGroup
        fields = [
            'id', 'name', 'display_name', 'group_type', 'members_detail',
            'created_by', 'description', 'created_at', 'updated_at',
            'last_message', 'unread_count',
        ]
        read_only_fields = ['created_by', 'created_at', 'updated_at']

    def get_last_message(self, obj):
        msg = obj.messages.filter(is_deleted=False).last()
        if msg:
            return {
                'id':        msg.id,
                'sender':    msg.sender.full_name,
                'content':   msg.content[:60] if msg.msg_type == 'text' else f'[{msg.msg_type}]',
                'sent_at':   msg.sent_at,
                'msg_type':  msg.msg_type,
            }
        return None

    def get_unread_count(self, obj):
        request = self.context.get('request')
        if not request:
            return 0
        read_ids = MessageReadStatus.objects.filter(
            user=request.user
        ).values_list('message_id', flat=True)
        return obj.messages.exclude(
            id__in=read_ids
        ).exclude(sender=request.user).count()

    def get_display_name(self, obj):
        request = self.context.get('request')
        if request and obj.group_type == 'direct':
            other = obj.members.exclude(id=request.user.id).first()
            return other.full_name if other else obj.name
        return obj.name


class CreateGroupSerializer(serializers.Serializer):
    name        = serializers.CharField(required=False, allow_blank=True)
    group_type  = serializers.ChoiceField(choices=['direct', 'group', 'batch'])
    member_ids  = serializers.ListField(child=serializers.IntegerField())
    description = serializers.CharField(required=False, allow_blank=True)
