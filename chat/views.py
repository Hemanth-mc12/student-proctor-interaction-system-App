# apps/chat/views.py

from rest_framework import generics, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework.parsers import MultiPartParser, FormParser, JSONParser
from django.db.models import Q
from django.shortcuts import get_object_or_404
from .models import ChatGroup, GroupMembership, Message, MessageReadStatus
from .serializers import (
    ChatGroupSerializer, MessageSerializer,
    GroupMembershipSerializer, CreateGroupSerializer,
)
from accounts.models import User


class MyChatsView(generics.ListAPIView):
    """All groups/DMs the current user belongs to"""
    serializer_class   = ChatGroupSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return ChatGroup.objects.filter(
            members=self.request.user
        ).prefetch_related('members', 'messages')


class CreateGroupView(APIView):
    """Create DM or group chat"""
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        ser = CreateGroupSerializer(data=request.data)
        ser.is_valid(raise_exception=True)
        d = ser.validated_data

        # For DMs: check if already exists
        if d['group_type'] == 'direct' and len(d['member_ids']) == 1:
            other_id = d['member_ids'][0]
            existing = ChatGroup.objects.filter(
                group_type='direct', members=request.user
            ).filter(members__id=other_id).first()
            if existing:
                return Response(ChatGroupSerializer(
                    existing, context={'request': request}).data)

        group = ChatGroup.objects.create(
            name        = d.get('name', ''),
            group_type  = d['group_type'],
            created_by  = request.user,
            description = d.get('description', ''),
        )
        # Add creator
        GroupMembership.objects.create(group=group, user=request.user, role='admin')
        # Add other members
        for uid in d['member_ids']:
            user = User.objects.filter(id=uid).first()
            if user:
                GroupMembership.objects.get_or_create(group=group, user=user)

        return Response(
            ChatGroupSerializer(group, context={'request': request}).data,
            status=status.HTTP_201_CREATED,
        )


class MessageListView(generics.ListAPIView):
    """Paginated message history for a group"""
    serializer_class   = MessageSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        group_id = self.kwargs['group_id']
        group    = get_object_or_404(ChatGroup, id=group_id)
        # Mark all as read
        msgs = group.messages.exclude(sender=self.request.user)
        for msg in msgs:
            MessageReadStatus.objects.get_or_create(
                message=msg, user=self.request.user)
        return group.messages.filter(is_deleted=False).order_by('sent_at')


class SendMessageView(APIView):
    """Send text or file message"""
    permission_classes = [permissions.IsAuthenticated]
    parser_classes     = [MultiPartParser, FormParser, JSONParser]

    def post(self, request, group_id):
        group    = get_object_or_404(ChatGroup, id=group_id, members=request.user)
        content  = request.data.get('content', '')
        msg_type = request.data.get('msg_type', 'text')
        reply_to = request.data.get('reply_to')
        file     = request.FILES.get('file')

        msg = Message.objects.create(
            group    = group,
            sender   = request.user,
            content  = content,
            msg_type = msg_type,
            file     = file,
            file_name = file.name if file else '',
            reply_to_id = reply_to,
        )
        group.save()  # Update updated_at for ordering

        return Response(
            MessageSerializer(msg, context={'request': request}).data,
            status=status.HTTP_201_CREATED,
        )


class DeleteMessageView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def delete(self, request, msg_id):
        msg = get_object_or_404(Message, id=msg_id, sender=request.user)
        msg.is_deleted = True
        msg.content    = 'This message was deleted.'
        msg.save()
        return Response({'detail': 'Message deleted.'})


class GroupMembersView(generics.ListAPIView):
    serializer_class   = GroupMembershipSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return GroupMembership.objects.filter(group_id=self.kwargs['group_id'])


class AddMemberView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, group_id):
        group  = get_object_or_404(ChatGroup, id=group_id)
        uid    = request.data.get('user_id')
        user   = get_object_or_404(User, id=uid)
        GroupMembership.objects.get_or_create(group=group, user=user)
        # Notify via system message
        Message.objects.create(
            group    = group,
            sender   = request.user,
            content  = f'{user.full_name} was added to the group.',
            msg_type = 'system',
        )
        return Response({'detail': f'{user.full_name} added.'})

