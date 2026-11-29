from django.contrib import admin
from .models import KeywordRule, ChatbotSession, ChatbotMessage
admin.site.register(KeywordRule)
admin.site.register(ChatbotSession)
admin.site.register(ChatbotMessage)
