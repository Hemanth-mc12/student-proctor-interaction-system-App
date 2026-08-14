# apps/chat/models.py

from django.db import models
from accounts.models import User


class ChatGroup(models.Model):
    """Represents both 1-on-1 DMs and group chats"""
    class GroupType(models.TextChoices):
        DIRECT  = 'direct',  'Direct Message'
        GROUP   = 'group',   'Group Chat'
        BATCH   = 'batch',   'Batch Broadcast'  # HOD → all

    name        = models.CharField(max_length=100, blank=True)
    group_type  = models.CharField(max_length=10, choices=GroupType.choices, default=GroupType.DIRECT)
    members     = models.ManyToManyField(User, through='GroupMembership', related_name='chat_groups')
    created_by  = models.ForeignKey(User, on_delete=models.SET_NULL, null=True, related_name='created_groups')
    avatar      = models.ImageField(upload_to='group_avatars/', null=True, blank=True)
    description = models.TextField(blank=True)
    created_at  = models.DateTimeField(auto_now_add=True)
    updated_at  = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ['-updated_at']

    def __str__(self):
        return self.name or f"DM-{self.id}"

    def get_display_name(self, for_user):
        """For DMs, return the other person's name"""
        if self.group_type == self.GroupType.DIRECT:
            other = self.members.exclude(id=for_user.id).first()
            return other.full_name if other else 'Unknown'
        return self.name

    def last_message(self):
        return self.messages.order_by('-sent_at').first()


class GroupMembership(models.Model):
    class Role(models.TextChoices):
        ADMIN  = 'admin',  'Admin'
        MEMBER = 'member', 'Member'

    group      = models.ForeignKey(ChatGroup, on_delete=models.CASCADE)
    user       = models.ForeignKey(User, on_delete=models.CASCADE)
    role       = models.CharField(max_length=10, choices=Role.choices, default=Role.MEMBER)
    joined_at  = models.DateTimeField(auto_now_add=True)
    is_muted   = models.BooleanField(default=False)

    class Meta:
        unique_together = ('group', 'user')


class Message(models.Model):
    class MessageType(models.TextChoices):
        TEXT     = 'text',     'Text'
        IMAGE    = 'image',    'Image'
        FILE     = 'file',     'File'
        SYSTEM   = 'system',   'System'

    group      = models.ForeignKey(ChatGroup, on_delete=models.CASCADE, related_name='messages')
    sender     = models.ForeignKey(User, on_delete=models.CASCADE, related_name='sent_messages')
    content    = models.TextField(blank=True)
    msg_type   = models.CharField(max_length=10, choices=MessageType.choices, default=MessageType.TEXT)
    file       = models.FileField(upload_to='chat_files/', null=True, blank=True)
    file_name  = models.CharField(max_length=255, blank=True)
    reply_to   = models.ForeignKey('self', on_delete=models.SET_NULL, null=True, blank=True, related_name='replies')
    is_deleted = models.BooleanField(default=False)
    sent_at    = models.DateTimeField(auto_now_add=True)
    edited_at  = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['sent_at']

    def __str__(self):
        return f"{self.sender.full_name}: {self.content[:40]}"


class MessageReadStatus(models.Model):
    message = models.ForeignKey(Message, on_delete=models.CASCADE, related_name='read_by')
    user    = models.ForeignKey(User, on_delete=models.CASCADE)
    read_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        unique_together = ('message', 'user')



