// lib/core/providers/chat_provider.dart

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../models/models.dart';


class ChatProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient();

  // --------------------------------------------------
  // State
  // --------------------------------------------------

  List<ChatGroup> _groups = [];

  // Users available for creating a new chat/group
  List<User> _chatUsers = [];

  List<ChatMessage> _messages = [];

  WebSocketChannel? _socket;

  int? _activeGroupId;

  bool _isLoading = false;

  Set<int> _typingUsers = {};

  String? _error;


  // --------------------------------------------------
  // Getters
  // --------------------------------------------------

  List<ChatGroup> get groups => _groups;

  List<User> get chatUsers => _chatUsers;

  List<ChatMessage> get messages => _messages;

  bool get isLoading => _isLoading;

  Set<int> get typingUsers => _typingUsers;

  String? get error => _error;


  int get totalUnread {
    return _groups.fold(
      0,
      (sum, group) => sum + group.unreadCount,
    );
  }


  // ==================================================
  // LOAD ALL CHAT GROUPS
  // ==================================================

  Future<void> loadGroups() async {
    _isLoading = true;
    _error = null;

    notifyListeners();

    try {
      final response = await _api.dio.get(
        '/chat/',
      );

      final dynamic data = response.data;

      final List<dynamic> results;

      if (data is Map<String, dynamic>) {
        results = (data['results'] as List?) ?? [];
      } else if (data is List) {
        results = data;
      } else {
        results = [];
      }

      _groups = results
          .map(
            (group) => ChatGroup.fromJson(
              Map<String, dynamic>.from(group),
            ),
          )
          .toList();
    } catch (e) {
      _error = e.toString();

      debugPrint(
        'Load groups error: $e',
      );
    }

    _isLoading = false;

    notifyListeners();
  }


  // ==================================================
  // LOAD USERS AVAILABLE FOR CHAT
  // ==================================================

  Future<void> loadChatUsers() async {
    try {
      _error = null;

      debugPrint(
        'Loading users available for chat...',
      );

      final response = await _api.dio.get(
        '/auth/chat-users/',
      );

      final dynamic data = response.data;

      final List<dynamic> results;

      if (data is Map<String, dynamic>) {
        results = (data['results'] as List?) ?? [];
      } else if (data is List) {
        results = data;
      } else {
        results = [];
      }

      _chatUsers = results
          .map(
            (item) => User.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();

      debugPrint(
        'Chat users loaded: ${_chatUsers.length}',
      );

      notifyListeners();
    } on DioException catch (e) {
      _error =
          e.response?.data?.toString() ??
          e.message ??
          'Failed to load chat users';

      debugPrint(
        'Load chat users Dio error: $e',
      );

      notifyListeners();
    } catch (e) {
      _error = e.toString();

      debugPrint(
        'Load chat users error: $e',
      );

      notifyListeners();
    }
  }


  // ==================================================
  // LOAD MESSAGE HISTORY
  // ==================================================

  Future<void> loadMessages(
    int groupId,
  ) async {
    _isLoading = true;
    _error = null;

    _activeGroupId = groupId;

    _messages = [];

    notifyListeners();

    try {
      final response = await _api.dio.get(
        '/chat/groups/$groupId/messages/',
      );

      final dynamic data = response.data;

      final List<dynamic> results;

      if (data is Map<String, dynamic>) {
        results = (data['results'] as List?) ?? [];
      } else if (data is List) {
        results = data;
      } else {
        results = [];
      }

      _messages = results
          .map(
            (message) => ChatMessage.fromJson(
              Map<String, dynamic>.from(message),
            ),
          )
          .toList();
    } catch (e) {
      _error = e.toString();

      debugPrint(
        'Load messages error: $e',
      );
    }

    _isLoading = false;

    notifyListeners();
  }


  // ==================================================
  // CONNECT WEBSOCKET
  // ==================================================

  Future<void> connectSocket(
    int groupId,
  ) async {
    disconnectSocket();

    _activeGroupId = groupId;

    try {
      final token =
          await _api.getAccessToken();

      if (token == null || token.isEmpty) {
        debugPrint(
          'WebSocket: Access token not found',
        );
        return;
      }

      final url =
          '${_api.wsUrl(groupId)}?token=$token';

      debugPrint(
        'Connecting WebSocket: $url',
      );

      _socket =
          WebSocketChannel.connect(
        Uri.parse(url),
      );

      _socket!.stream.listen(
        (data) {
          try {
            final decoded =
                jsonDecode(
              data.toString(),
            );

            if (decoded
                is Map<String, dynamic>) {
              _handleSocketMessage(
                decoded,
              );
            }
          } catch (e) {
            debugPrint(
              'WebSocket message parse error: $e',
            );
          }
        },
        onError: (error) {
          debugPrint(
            'WebSocket error: $error',
          );
        },
        onDone: () {
          debugPrint(
            'WebSocket closed',
          );
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint(
        'WebSocket connection error: $e',
      );
    }
  }


  // ==================================================
  // HANDLE WEBSOCKET MESSAGES
  // ==================================================

  void _handleSocketMessage(
    Map<String, dynamic> data,
  ) {
    final String? type = data['type'];

    if (type == 'history') {
      final List<dynamic> messages =
          (data['messages'] as List?) ?? [];

      _messages = messages
          .map<ChatMessage>(
            (message) =>
                ChatMessage.fromJson({
              'id': message['id'],
              'group':
                  _activeGroupId ?? 0,
              'sender':
                  message['sender_id'] ?? 0,
              'sender_name':
                  message['sender'] ?? '',
              'sender_role':
                  message['sender_role'] ?? '',
              'content':
                  message['content'] ?? '',
              'msg_type':
                  message['msg_type'] ?? 'text',
              'file_name':
                  message['file_name'],
              'file_url':
                  message['file_url'],
              'sent_at':
                  message['sent_at'] ?? '',
              'is_deleted':
                  false,
              'reply_preview':
                  message['reply_to'],
            }),
          )
          .toList();

      notifyListeners();

      return;
    }

    if (type == 'message') {
      final ChatMessage message =
          ChatMessage.fromJson({
        'id': data['id'] ?? 0,
        'group':
            _activeGroupId ?? 0,
        'sender':
            data['sender_id'] ?? 0,
        'sender_name':
            data['sender'] ?? '',
        'sender_role':
            data['sender_role'] ?? '',
        'content':
            data['content'] ?? '',
        'msg_type':
            data['msg_type'] ?? 'text',
        'file_url':
            data['file_url'],
        'file_name':
            data['file_name'],
        'sent_at':
            data['sent_at'] ?? '',
        'is_deleted':
            false,
        'reply_preview':
            data['reply_to'],
      });

      final alreadyExists =
          _messages.any(
        (m) => m.id == message.id,
      );

      if (!alreadyExists) {
        _messages.add(message);
      }

      final senderId =
          data['sender_id'];

      if (senderId is int) {
        _typingUsers.remove(
          senderId,
        );
      }

      notifyListeners();

      return;
    }

    if (type == 'typing') {
      final userId =
          data['user_id'];

      if (userId is int) {
        if (data['is_typing'] == true) {
          _typingUsers.add(userId);
        } else {
          _typingUsers.remove(userId);
        }
      }

      notifyListeners();

      return;
    }

    if (type == 'read') {
      notifyListeners();

      return;
    }
  }


  // ==================================================
  // SEND TEXT MESSAGE
  // ==================================================

  Future<void> sendMessage(
    int groupId,
    String content, {
    int? replyTo,
  }) async {
    if (content.trim().isEmpty) {
      return;
    }

    try {
      debugPrint(
        'Sending message to group $groupId...',
      );

      final response =
          await _api.dio.post(
        '/chat/groups/$groupId/messages/send/',
        data: {
          'content':
              content.trim(),
          'msg_type':
              'text',
          if (replyTo != null)
            'reply_to':
                replyTo,
        },
      );

      final messageData =
          Map<String, dynamic>.from(
        response.data,
      );

      final ChatMessage message =
          ChatMessage.fromJson(
        messageData,
      );

      final alreadyExists =
          _messages.any(
        (m) => m.id == message.id,
      );

      if (!alreadyExists) {
        _messages.add(message);
      }

      notifyListeners();

      await loadGroups();
    } on DioException catch (e) {
      _error =
          e.response?.data?.toString() ??
          e.message ??
          'Failed to send message';

      notifyListeners();
    } catch (e) {
      _error = e.toString();

      notifyListeners();
    }
  }


  // ==================================================
  // SEND TYPING STATUS
  // ==================================================

  void sendTyping(
    bool isTyping,
  ) {
    if (_socket == null) {
      return;
    }

    _socket!.sink.add(
      jsonEncode({
        'type': 'typing',
        'is_typing': isTyping,
      }),
    );
  }


  // ==================================================
  // SEND FILE (WEB + MOBILE SAFE)
  // ==================================================

  Future<void> sendFile(
    int groupId,
    String filePath,
    String fileName, {
    Uint8List? fileBytes,
  }) async {
    try {
      _error = null;

      final String lowerName =
          fileName.toLowerCase();

      final bool isImage =
          lowerName.endsWith('.jpg') ||
          lowerName.endsWith('.jpeg') ||
          lowerName.endsWith('.png') ||
          lowerName.endsWith('.gif') ||
          lowerName.endsWith('.webp');

      final MultipartFile filePart;

      if (kIsWeb || fileBytes != null) {
        if (fileBytes == null || fileBytes.isEmpty) {
          _error = 'Unable to read selected file bytes.';
          notifyListeners();
          return;
        }
        filePart = MultipartFile.fromBytes(
          fileBytes,
          filename: fileName,
        );
      } else {
        filePart = await MultipartFile.fromFile(
          filePath,
          filename: fileName,
        );
      }

      final FormData form =
          FormData.fromMap({
        'msg_type':
            isImage
                ? 'image'
                : 'file',
        'file': filePart,
      });

      final response =
          await _api.dio.post(
        '/chat/groups/$groupId/messages/send/',
        data: form,
        options: Options(
          contentType:
              'multipart/form-data',
        ),
      );

      final messageData =
          Map<String, dynamic>.from(
        response.data,
      );

      final ChatMessage message =
          ChatMessage.fromJson(
        messageData,
      );

      final alreadyExists =
          _messages.any(
        (m) => m.id == message.id,
      );

      if (!alreadyExists) {
        _messages.add(message);
      }

      notifyListeners();

      await loadGroups();
    } on DioException catch (e) {
      _error =
          e.response?.data?.toString() ??
          e.message ??
          'File send failed';

      notifyListeners();
    } catch (e) {
      _error = e.toString();

      notifyListeners();
    }
  }


  // ==================================================
  // DOWNLOAD FILE (WEB + MOBILE SAFE)
  // ==================================================

  Future<String?> downloadFile(
    String fileUrl,
    String fileName,
  ) async {
    try {
      if (fileUrl.trim().isEmpty) {
        _error = 'File URL is empty.';
        notifyListeners();
        return null;
      }

      if (kIsWeb) {
        final baseOrigin =
            ApiClient.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
        final fullUrl = fileUrl.startsWith('http')
            ? fileUrl
            : (fileUrl.startsWith('/')
                ? '$baseOrigin$fileUrl'
                : '$baseOrigin/$fileUrl');
        await launchUrl(Uri.parse(fullUrl), webOnlyWindowName: '_blank');
        return fullUrl;
      }

      final Directory directory =
          await getApplicationDocumentsDirectory();

      final String safeFileName =
          fileName
              .replaceAll(
                RegExp(r'[\\/:*?"<>|]'),
                '_',
              )
              .trim();

      final String finalFileName =
          safeFileName.isEmpty
              ? 'downloaded_file'
              : safeFileName;

      final String filePath =
          '${directory.path}/$finalFileName';

      await _api.dio.download(
        fileUrl,
        filePath,
        options: Options(
          responseType:
              ResponseType.bytes,
        ),
        deleteOnError: true,
      );

      return filePath;
    } on DioException catch (e) {
      _error =
          e.response?.data?.toString() ??
          e.message ??
          'File download failed';

      notifyListeners();

      return null;
    } catch (e) {
      _error = e.toString();

      notifyListeners();

      return null;
    }
  }


  // ==================================================
  // DOWNLOAD AND OPEN FILE
  // ==================================================

  Future<bool> downloadAndOpenFile(
    String fileUrl,
    String fileName,
  ) async {
    try {
      final String? filePath =
          await downloadFile(
        fileUrl,
        fileName,
      );

      if (filePath == null) {
        return false;
      }

      if (kIsWeb) {
        return true;
      }

      final File file =
          File(filePath);

      if (!await file.exists()) {
        _error =
            'Downloaded file was not found.';

        notifyListeners();

        return false;
      }

      final result =
          await OpenFile.open(
        filePath,
      );

      if (result.type !=
          ResultType.done) {
        _error =
            result.message;

        notifyListeners();

        return false;
      }

      return true;
    } catch (e) {
      _error =
          'Unable to open file: $e';

      notifyListeners();

      return false;
    }
  }


  // ==================================================
  // OPEN DOWNLOADED FILE
  // ==================================================

  Future<bool> openDownloadedFile(
    String filePath,
  ) async {
    try {
      if (kIsWeb) {
        return await launchUrl(
          Uri.parse(filePath),
          webOnlyWindowName: '_blank',
        );
      }

      final File file =
          File(filePath);

      if (!await file.exists()) {
        _error =
            'File not found.';

        notifyListeners();

        return false;
      }

      final result =
          await OpenFile.open(
        filePath,
      );

      if (result.type !=
          ResultType.done) {
        _error =
            result.message;

        notifyListeners();

        return false;
      }

      return true;
    } catch (e) {
      _error =
          'Unable to open file: $e';

      notifyListeners();

      return false;
    }
  }


  // ==================================================
  // CREATE GROUP / DIRECT MESSAGE
  // ==================================================

  Future<ChatGroup?> createGroup({
    required String groupType,
    required List<int> memberIds,
    String name = '',
    String description = '',
  }) async {
    try {
      final response =
          await _api.dio.post(
        '/chat/groups/',
        data: {
          'group_type':
              groupType,
          'member_ids':
              memberIds,
          'name':
              name,
          'description':
              description,
        },
      );

      final ChatGroup group =
          ChatGroup.fromJson(
        Map<String, dynamic>.from(
          response.data,
        ),
      );

      _groups.insert(
        0,
        group,
      );

      notifyListeners();

      return group;
    } on DioException catch (e) {
      _error =
          e.response?.data?.toString() ??
          e.message ??
          'Failed to create group';

      notifyListeners();

      return null;
    } catch (e) {
      _error = e.toString();

      notifyListeners();

      return null;
    }
  }


  // ==================================================
  // CLEAR ERROR
  // ==================================================

  void clearError() {
    _error = null;
    notifyListeners();
  }


  // ==================================================
  // DISCONNECT WEBSOCKET
  // ==================================================

  void disconnectSocket() {
    try {
      _socket?.sink.close();
    } catch (e) {
      debugPrint(
        'WebSocket close error: $e',
      );
    }

    _socket = null;

    _activeGroupId = null;

    _typingUsers.clear();
  }


  // ==================================================
  // DISPOSE
  // ==================================================

  @override
  void dispose() {
    disconnectSocket();

    super.dispose();
  }
}