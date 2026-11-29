# apps/chat/consumers.py
# WebSocket consumer for real-time messaging

import json
from channels.generic.websocket import AsyncWebsocketConsumer
from channels.db import database_sync_to_async
from django.utils import timezone
from .models import ChatGroup, Message, MessageReadStatus
from accounts.models import User


class ChatConsumer(AsyncWebsocketConsumer):
    async def connect(self):
        self.group_id   = self.scope['url_route']['kwargs']['group_id']
        self.room_group = f'chat_{self.group_id}'
        self.user       = self.scope['user']

        if not self.user.is_authenticated:
            await self.close()
            return

        await self.channel_layer.group_add(self.room_group, self.channel_name)
        await self.accept()

        # Send last 50 messages on connect
        messages = await self.get_recent_messages()
        await self.send(text_data=json.dumps({
            'type':     'history',
            'messages': messages,
        }))

    async def disconnect(self, close_code):
        await self.channel_layer.group_discard(self.room_group, self.channel_name)

    async def receive(self, text_data):
        data     = json.loads(text_data)
        msg_type = data.get('type', 'text_message')

        if msg_type == 'text_message':
            content  = data.get('content', '').strip()
            reply_to = data.get('reply_to')
            if not content:
                return

            msg = await self.save_message(content, 'text', reply_to)
            await self.channel_layer.group_send(
                self.room_group,
                {
                    'type':       'chat_message',
                    'id':         msg['id'],
                    'content':    msg['content'],
                    'sender_id':  msg['sender_id'],
                    'sender':     msg['sender'],
                    'sender_role': msg['sender_role'],
                    'msg_type':   'text',
                    'reply_to':   reply_to,
                    'sent_at':    msg['sent_at'],
                }
            )

        elif msg_type == 'typing':
            await self.channel_layer.group_send(
                self.room_group,
                {
                    'type':    'typing_indicator',
                    'user':    self.user.full_name,
                    'user_id': self.user.id,
                    'is_typing': data.get('is_typing', False),
                }
            )

        elif msg_type == 'read_receipt':
            msg_id = data.get('message_id')
            await self.mark_read(msg_id)
            await self.channel_layer.group_send(
                self.room_group,
                {
                    'type':       'read_receipt',
                    'message_id': msg_id,
                    'user_id':    self.user.id,
                    'user':       self.user.full_name,
                }
            )

    async def chat_message(self, event):
        await self.send(text_data=json.dumps({
            'type':       'message',
            'id':         event['id'],
            'content':    event['content'],
            'sender_id':  event['sender_id'],
            'sender':     event['sender'],
            'sender_role': event['sender_role'],
            'msg_type':   event['msg_type'],
            'reply_to':   event.get('reply_to'),
            'sent_at':    event['sent_at'],
        }))

    async def typing_indicator(self, event):
        if event['user_id'] != self.user.id:
            await self.send(text_data=json.dumps({
                'type':      'typing',
                'user':      event['user'],
                'user_id':   event['user_id'],
                'is_typing': event['is_typing'],
            }))

    async def read_receipt(self, event):
        await self.send(text_data=json.dumps({
            'type':       'read',
            'message_id': event['message_id'],
            'user_id':    event['user_id'],
            'user':       event['user'],
        }))

    @database_sync_to_async
    def save_message(self, content, msg_type, reply_to_id=None):
        group = ChatGroup.objects.get(id=self.group_id)
        msg   = Message.objects.create(
            group       = group,
            sender      = self.user,
            content     = content,
            msg_type    = msg_type,
            reply_to_id = reply_to_id,
        )
        group.save()
        return {
            'id':         msg.id,
            'content':    msg.content,
            'sender_id':  self.user.id,
            'sender':     self.user.full_name,
            'sender_role': self.user.role,
            'sent_at':    msg.sent_at.isoformat(),
        }

    @database_sync_to_async
    def get_recent_messages(self):
        msgs = Message.objects.filter(
            group_id  = self.group_id,
            is_deleted = False,
        ).select_related('sender', 'reply_to').order_by('-sent_at')[:50]

        return [{
            'id':         m.id,
            'content':    m.content,
            'sender_id':  m.sender.id,
            'sender':     m.sender.full_name,
            'sender_role': m.sender.role,
            'msg_type':   m.msg_type,
            'file_name':  m.file_name,
            'sent_at':    m.sent_at.isoformat(),
            'reply_to':   {
                'id':     m.reply_to.id,
                'sender': m.reply_to.sender.full_name,
                'content': m.reply_to.content[:60],
            } if m.reply_to else None,
        } for m in reversed(list(msgs))]

    @database_sync_to_async
    def mark_read(self, message_id):
        msg = Message.objects.filter(id=message_id).first()
        if msg:
            MessageReadStatus.objects.get_or_create(
                message=msg, user=self.user)
