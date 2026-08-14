
from django.contrib import admin
from .models import ChatGroup, GroupMembership, Message, MessageReadStatus
admin.site.register(ChatGroup)
admin.site.register(GroupMembership)
admin.site.register(Message)
