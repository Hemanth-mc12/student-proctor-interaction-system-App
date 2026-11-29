// lib/features/chat/screens/chat_room_screen.dart

import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import '../../../core/api/api_client.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/common_widgets.dart';

class ChatRoomScreen extends StatefulWidget {
  const ChatRoomScreen({
    super.key,
  });

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  late ChatGroup _group;
  late ChatProvider _chat;

  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scroll = ScrollController();

  ChatMessage? _replyTo;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_initialized) {
      return;
    }

    _initialized = true;
    _chat = context.read<ChatProvider>();

    final arguments = ModalRoute.of(context)?.settings.arguments;

    if (arguments is ChatGroup) {
      _group = arguments;
      _chat.loadMessages(_group.id);
      _chat.connectSocket(_group.id);
    }
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scroll.dispose();
    _chat.disconnectSocket();
    super.dispose();
  }

  // ============================================================
  // SEND MESSAGE
  // ============================================================

  void _send() {
    final String text = _msgCtrl.text.trim();

    if (text.isEmpty) {
      return;
    }

    _chat.sendMessage(
      _group.id,
      text,
      replyTo: _replyTo?.id,
    );

    _msgCtrl.clear();

    setState(() {
      _replyTo = null;
    });

    Future.delayed(
      const Duration(milliseconds: 100),
      () {
        if (!mounted) {
          return;
        }
        _scrollBottom();
      },
    );
  }

  // ============================================================
  // SCROLL
  // ============================================================

  void _scrollBottom() {
    if (!_scroll.hasClients) {
      return;
    }

    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  // ============================================================
  // PICK IMAGE
  // ============================================================

  Future<void> _pickImage() async {
    final ChatProvider chat = context.read<ChatProvider>();

    try {
      final ImagePicker picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
      );

      if (file == null || !mounted) {
        return;
      }

      await chat.sendFile(
        _group.id,
        file.path,
        file.name,
      );

      if (!mounted) {
        return;
      }

      _scrollBottom();
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to select image: $e'),
        ),
      );
    }
  }

  // ============================================================
  // PICK FILE
  // ============================================================

  Future<void> _pickFile() async {
    final ChatProvider chat = context.read<ChatProvider>();

    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.any,
      );

      if (file == null) {
        return;
      }

      final String? path = file.path;

      if (path == null || path.isEmpty || !mounted) {
        return;
      }

      await chat.sendFile(
        _group.id,
        path,
        file.name,
      );

      if (!mounted) {
        return;
      }

      _scrollBottom();
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to select file: $e'),
        ),
      );
    }
  }

  // ============================================================
  // RESOLVE FULL FILE URL
  // ============================================================

  String _resolveUrl(String rawUrl) {
    if (rawUrl.startsWith('http://') || rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final baseOrigin = ApiClient.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
    return rawUrl.startsWith('/') ? '$baseOrigin$rawUrl' : '$baseOrigin/$rawUrl';
  }

  // ============================================================
  // DOWNLOAD FILE (WEB + MOBILE SAFE)
  // ============================================================

  Future<void> _downloadFile(ChatMessage msg) async {
    if (msg.fileUrl == null || msg.fileUrl!.isEmpty) {
      _showError('File URL is not available.');
      return;
    }

    final String fileName = msg.fileName ?? 'downloaded_file';
    final String fullUrl = _resolveUrl(msg.fileUrl!);

    if (kIsWeb) {
      try {
        final token = await ApiClient().getAccessToken();
        final response = await Dio().get<List<int>>(
          fullUrl,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {
              if (token != null) 'Authorization': 'Bearer $token',
            },
          ),
        );

        final bytes = Uint8List.fromList(response.data ?? <int>[]);
        final blob = html.Blob([bytes]);
        final blobUrl = html.Url.createObjectUrlFromBlob(blob);

        final anchor = html.AnchorElement(href: blobUrl)
          ..setAttribute('download', fileName)
          ..style.display = 'none';
        html.document.body?.children.add(anchor);
        anchor.click();
        anchor.remove();
        html.Url.revokeObjectUrl(blobUrl);

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$fileName downloaded.')),
        );
      } catch (_) {
        await launchUrl(Uri.parse(fullUrl), webOnlyWindowName: '_blank');
      }
      return;
    }

    _showLoading('Downloading $fileName...');

    final String? path = await _chat.downloadFile(
      msg.fileUrl!,
      fileName,
    );

    if (!mounted) {
      return;
    }

    Navigator.of(context).pop();

    if (path != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$fileName downloaded successfully.'),
          action: SnackBarAction(
            label: 'OPEN',
            onPressed: () {
              _chat.openDownloadedFile(path);
            },
          ),
        ),
      );
    } else {
      _showError(_chat.error ?? 'File download failed.');
    }
  }

  // ============================================================
  // DOWNLOAD + OPEN FILE (WEB + MOBILE SAFE)
  // ============================================================

  Future<void> _openFile(ChatMessage msg) async {
    if (msg.fileUrl == null || msg.fileUrl!.isEmpty) {
      _showError('File URL is not available.');
      return;
    }

    final String fileName = msg.fileName ?? 'file';
    final String fullUrl = _resolveUrl(msg.fileUrl!);

    if (kIsWeb) {
      final launched = await launchUrl(
        Uri.parse(fullUrl),
        webOnlyWindowName: '_blank',
      );
      if (!launched && mounted) {
        _showError('Unable to open file in browser.');
      }
      return;
    }

    _showLoading('Opening $fileName...');

    final bool success = await _chat.downloadAndOpenFile(
      msg.fileUrl!,
      fileName,
    );

    if (!mounted) {
      return;
    }

    Navigator.of(context).pop();

    if (!success) {
      _showError(_chat.error ?? 'Unable to open file.');
    }
  }

  // ============================================================
  // OPEN IMAGE
  // ============================================================

  void _openImage(String url) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (_) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(10),
          child: InteractiveViewer(
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white,
                    size: 60,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  // ============================================================
  // LOADING
  // ============================================================

  void _showLoading(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return AlertDialog(
          content: Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 16),
              Expanded(child: Text(message)),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // ERROR
  // ============================================================

  void _showError(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final AuthProvider auth = context.read<AuthProvider>();
    final user = auth.user;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('User not logged in'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),

      // ========================================================
      // APP BAR
      // ========================================================

      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Row(
          children: [
            UserAvatar(
              initials: _initials(_group.displayName),
              color: AppTheme.primary,
              size: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _group.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Consumer<ChatProvider>(
                    builder: (context, chat, child) {
                      if (chat.typingUsers.isNotEmpty) {
                        return const Text(
                          'typing…',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.primary,
                            fontStyle: FontStyle.italic,
                          ),
                        );
                      }

                      return Text(
                        _group.isDirect ? 'Direct Message' : 'Group Chat',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              _showGroupInfo(context);
            },
          ),
        ],
      ),

      // ========================================================
      // BODY
      // ========================================================

      body: Column(
        children: [
          Expanded(
            child: Consumer<ChatProvider>(
              builder: (context, chat, child) {
                if (chat.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (chat.messages.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 50,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No messages yet',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Start a conversation',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  itemCount: chat.messages.length,
                  itemBuilder: (context, index) {
                    final ChatMessage msg = chat.messages[index];
                    final bool isMe = msg.senderId == user.id;
                    final bool showDate = index == 0 ||
                        !_sameDay(
                          chat.messages[index - 1].sentAt,
                          msg.sentAt,
                        );

                    return Column(
                      children: [
                        if (showDate) _DateDivider(sentAt: msg.sentAt),
                        _MessageBubble(
                          msg: msg,
                          isMe: isMe,
                          onReply: () {
                            setState(() {
                              _replyTo = msg;
                            });
                          },
                          onOpenFile: () {
                            _openFile(msg);
                          },
                          onDownloadFile: () {
                            _downloadFile(msg);
                          },
                          onOpenImage: () {
                            if (msg.fileUrl != null &&
                                msg.fileUrl!.isNotEmpty) {
                              _openImage(msg.fileUrl!);
                            }
                          },
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // ======================================================
          // REPLY PREVIEW
          // ======================================================

          if (_replyTo != null)
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 36,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _replyTo!.senderName,
                          style: const TextStyle(
                            color: AppTheme.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          _replyTo!.content,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      setState(() {
                        _replyTo = null;
                      });
                    },
                  ),
                ],
              ),
            ),

          // ======================================================
          // INPUT
          // ======================================================

          Container(
            color: Colors.white,
            padding: EdgeInsets.fromLTRB(
              8,
              8,
              8,
              MediaQuery.of(context).viewInsets.bottom + 8,
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file_outlined),
                  onPressed: _pickFile,
                  color: Colors.grey,
                  tooltip: 'Attach file',
                ),
                IconButton(
                  icon: const Icon(Icons.image_outlined),
                  onPressed: _pickImage,
                  color: Colors.grey,
                  tooltip: 'Send image',
                ),
                Expanded(
                  child: TextField(
                    controller: _msgCtrl,
                    maxLines: null,
                    onChanged: (value) {
                      _chat.sendTyping(value.isNotEmpty);
                    },
                    decoration: InputDecoration(
                      hintText: 'Type a message…',
                      filled: true,
                      fillColor: const Color(0xFFF0F2F5),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: _send,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppTheme.primary,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // INITIALS
  // ============================================================

  String _initials(String name) {
    final String value = name.trim();

    if (value.isEmpty) {
      return '?';
    }

    final List<String> parts = value.split(' ');

    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }

    return value.substring(0, value.length >= 2 ? 2 : 1).toUpperCase();
  }

  // ============================================================
  // SAME DAY
  // ============================================================

  bool _sameDay(String first, String second) {
    try {
      final DateTime a = DateTime.parse(first);
      final DateTime b = DateTime.parse(second);

      return a.year == b.year && a.month == b.month && a.day == b.day;
    } catch (_) {
      return false;
    }
  }

  // ============================================================
  // GROUP INFO
  // ============================================================

  void _showGroupInfo(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _group.displayName,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _group.isDirect ? 'Direct Message' : 'Group Chat',
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ================================================================
// DATE DIVIDER
// ================================================================

class _DateDivider extends StatelessWidget {
  final String sentAt;

  const _DateDivider({
    required this.sentAt,
  });

  @override
  Widget build(BuildContext context) {
    String label = '';

    try {
      final DateTime date = DateTime.parse(sentAt).toLocal();
      final DateTime now = DateTime.now();

      if (date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        label = 'Today';
      } else {
        label = '${date.day}/${date.month}/${date.year}';
      }
    } catch (_) {
      label = '';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

// ================================================================
// MESSAGE BUBBLE
// ================================================================

class _MessageBubble extends StatelessWidget {
  final ChatMessage msg;
  final bool isMe;
  final VoidCallback onReply;
  final VoidCallback onOpenFile;
  final VoidCallback onDownloadFile;
  final VoidCallback onOpenImage;

  const _MessageBubble({
    required this.msg,
    required this.isMe,
    required this.onReply,
    required this.onOpenFile,
    required this.onDownloadFile,
    required this.onOpenImage,
  });

  @override
  Widget build(BuildContext context) {
    final Color bubbleColor = isMe ? AppTheme.primary : Colors.white;
    final Color textColor = isMe ? Colors.white : AppTheme.textPrimary;

    return GestureDetector(
      onLongPress: onReply,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: UserAvatar(
                  initials: msg.senderName.isNotEmpty
                      ? msg.senderName[0].toUpperCase()
                      : '?',
                  color: AppTheme.roleColor(msg.senderRole),
                  size: 30,
                ),
              ),
            Flexible(
              child: Container(
                constraints: BoxConstraints(
                  maxWidth: MediaQuery.of(context).size.width * 0.78,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isMe ? 18 : 4),
                    bottomRight: Radius.circular(isMe ? 4 : 18),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!isMe)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          msg.senderName,
                          style: TextStyle(
                            color: AppTheme.roleColor(msg.senderRole),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (msg.isDeleted)
                      Text(
                        'This message was deleted',
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.5),
                          fontStyle: FontStyle.italic,
                          fontSize: 14,
                        ),
                      )
                    else if (msg.isImage &&
                        msg.fileUrl != null &&
                        msg.fileUrl!.isNotEmpty)
                      _ImageMessage(
                        msg: msg,
                        onTap: onOpenImage,
                      )
                    else if (msg.isFile)
                      _FileMessage(
                        msg: msg,
                        isMe: isMe,
                        textColor: textColor,
                        onOpen: onOpenFile,
                        onDownload: onDownloadFile,
                      )
                    else
                      Text(
                        msg.content,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 15,
                          height: 1.4,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        _formatTime(msg.sentAt),
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.55),
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(String value) {
    try {
      return timeago.format(
        DateTime.parse(value).toLocal(),
        locale: 'en_short',
      );
    } catch (_) {
      return '';
    }
  }
}

// ================================================================
// IMAGE MESSAGE
// ================================================================

class _ImageMessage extends StatelessWidget {
  final ChatMessage msg;
  final VoidCallback onTap;

  const _ImageMessage({
    required this.msg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          msg.fileUrl!,
          width: 220,
          height: 220,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              return child;
            }

            return SizedBox(
              width: 220,
              height: 220,
              child: Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return Container(
              width: 220,
              height: 120,
              alignment: Alignment.center,
              color: Colors.grey.shade200,
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.broken_image_outlined,
                    size: 40,
                    color: Colors.grey,
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Unable to load image',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

// ================================================================
// FILE MESSAGE
// ================================================================

class _FileMessage extends StatelessWidget {
  final ChatMessage msg;
  final bool isMe;
  final Color textColor;
  final VoidCallback onOpen;
  final VoidCallback onDownload;

  const _FileMessage({
    required this.msg,
    required this.isMe,
    required this.textColor,
    required this.onOpen,
    required this.onDownload,
  });

  IconData _fileIcon(String fileName) {
    final String name = fileName.toLowerCase();

    if (name.endsWith('.pdf')) {
      return Icons.picture_as_pdf;
    }
    if (name.endsWith('.doc') || name.endsWith('.docx')) {
      return Icons.description;
    }
    if (name.endsWith('.xls') || name.endsWith('.xlsx')) {
      return Icons.table_chart;
    }
    if (name.endsWith('.ppt') || name.endsWith('.pptx')) {
      return Icons.slideshow;
    }
    if (name.endsWith('.zip') || name.endsWith('.rar')) {
      return Icons.archive;
    }
    if (name.endsWith('.txt')) {
      return Icons.text_snippet;
    }

    return Icons.insert_drive_file;
  }

  String _fileType(String fileName) {
    final int index = fileName.lastIndexOf('.');
    if (index == -1) {
      return 'FILE';
    }
    return fileName.substring(index + 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final String fileName = msg.fileName ?? 'File';

    return Container(
      width: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withValues(alpha: 0.12)
            : const Color(0xFFF3F5F8),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isMe
                      ? Colors.white.withValues(alpha: 0.15)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _fileIcon(fileName),
                  color: isMe ? Colors.white : AppTheme.primary,
                  size: 27,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _fileType(fileName),
                      style: TextStyle(
                        color: textColor.withValues(alpha: 0.65),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_new, size: 16),
                  label: const Text('Open'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        isMe ? Colors.white : AppTheme.primary,
                    side: BorderSide(
                      color: isMe
                          ? Colors.white.withValues(alpha: 0.5)
                          : AppTheme.primary,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text('Download'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        isMe ? Colors.white : AppTheme.primary,
                    side: BorderSide(
                      color: isMe
                          ? Colors.white.withValues(alpha: 0.5)
                          : AppTheme.primary,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}