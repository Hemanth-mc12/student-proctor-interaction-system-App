import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/models/models.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/chat_provider.dart';
import '../../../core/theme/app_theme.dart';


// ============================================================
// CHAT LIST SCREEN
// ============================================================

class ChatListScreen extends StatefulWidget {
  final bool embedded;

  const ChatListScreen({
    super.key,
    this.embedded = false,
  });

  @override
  State<ChatListScreen> createState() =>
      _ChatListScreenState();
}

class _ChatListScreenState
    extends State<ChatListScreen> {

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      context.read<ChatProvider>().loadGroups();
    });
  }

  bool _canCreateChat(String? role) {
    final normalized = (role ?? '').trim().toLowerCase();
    return normalized == 'hod' ||
        normalized == 'proctor' ||
        normalized == 'professor' ||
        normalized == 'admin';
  }

  Future<void> _openCreateGroupSheet(String userRole) async {
    final chatProvider = context.read<ChatProvider>();
    await chatProvider.loadChatUsers();

    if (!mounted) return;

    final createdGroup = await showModalBottomSheet<ChatGroup>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CreateGroupSheet(
        users: chatProvider.chatUsers,
        userRole: userRole.toLowerCase(),
      ),
    );

    if (createdGroup != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(group: createdGroup),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;
    final canCreate = _canCreateChat(currentUser?.role);

    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text('Messages'),
              actions: [
                if (canCreate)
                  IconButton(
                    icon: const Icon(Icons.group_add_rounded),
                    tooltip: 'Create Group Chat',
                    onPressed: () =>
                        _openCreateGroupSheet(currentUser!.role),
                  ),
              ],
            ),

      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _openCreateGroupSheet(currentUser!.role),
              backgroundColor: AppTheme.proctorColor,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.group_add_rounded),
              label: const Text(
                'New Group',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,

      body: Consumer<ChatProvider>(
        builder: (context, chat, child) {

          if (chat.isLoading) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (chat.groups.isEmpty) {
            return RefreshIndicator(
              onRefresh: chat.loadGroups,

              child: ListView(
                physics:
                    const AlwaysScrollableScrollPhysics(),

                children: [
                  const SizedBox(height: 180),

                  const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size: 64,
                    color: Colors.grey,
                  ),

                  const SizedBox(height: 16),

                  const Center(
                    child: Text(
                      'No conversations yet',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  Center(
                    child: Text(
                      canCreate
                          ? 'Tap "New Group" to create a chat and add members.'
                          : 'Your conversations will appear here.',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: chat.loadGroups,

            child: ListView.builder(
              physics:
                  const AlwaysScrollableScrollPhysics(),

              padding:
                  const EdgeInsets.fromLTRB(12, 12, 12, 84),

              itemCount:
                  chat.groups.length,

              itemBuilder:
                  (context, index) {

                final group =
                    chat.groups[index];

                return _ChatTile(
                  group: group,
                );
              },
            ),
          );
        },
      ),
    );
  }
}


// ============================================================
// CREATE GROUP & MEMBER SELECTION SHEET (HOD / PROCTOR)
// ============================================================

class _CreateGroupSheet extends StatefulWidget {
  final List<User> users;
  final String userRole;

  const _CreateGroupSheet({
    required this.users,
    required this.userRole,
  });

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  final Set<int> _selectedIds = <int>{};
  String _groupType = 'group';
  String _roleFilter = 'all';
  String _search = '';
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<User> get _filteredUsers {
    return widget.users.where((u) {
      final matchesRole =
          _roleFilter == 'all' || u.role.toLowerCase() == _roleFilter;
      final q = _search.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q);
      return matchesRole && matchesQuery;
    }).toList();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a group name.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select at least one member to add.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    final chatProvider = context.read<ChatProvider>();
    chatProvider.clearError();

    final created = await chatProvider.createGroup(
      groupType: _groupType,
      memberIds: _selectedIds.toList(),
      name: name,
      description: _descController.text.trim(),
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (created != null) {
      Navigator.pop(context, created);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(chatProvider.error ?? 'Could not create group.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredUsers;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, bottomInset + 16),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Create Group Chat',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Group Name
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: 'Group Name *',
                hintText: 'e.g., Sem 7 Proctor Mentees / Dept Notice',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Description (optional)
            TextField(
              controller: _descController,
              decoration: InputDecoration(
                labelText: 'Description (Optional)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),

            // HOD can toggle Group vs Batch chat
            if (widget.userRole == 'hod') ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text(
                    'Chat Type:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(width: 10),
                  ChoiceChip(
                    label: const Text('Group'),
                    selected: _groupType == 'group',
                    onSelected: (_) => setState(() => _groupType = 'group'),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Batch'),
                    selected: _groupType == 'batch',
                    onSelected: (_) => setState(() => _groupType = 'batch'),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Search + Select All Filtered
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) => setState(() => _search = val),
                    decoration: InputDecoration(
                      hintText: 'Search members by name or USN...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: filtered.isEmpty
                      ? null
                      : () {
                          setState(() {
                            final allSelected = filtered
                                .every((u) => _selectedIds.contains(u.id));
                            if (allSelected) {
                              for (final u in filtered) {
                                _selectedIds.remove(u.id);
                              }
                            } else {
                              for (final u in filtered) {
                                _selectedIds.add(u.id);
                              }
                            }
                          });
                        },
                  child: Text(
                    filtered.isNotEmpty &&
                            filtered.every((u) => _selectedIds.contains(u.id))
                        ? 'Clear'
                        : 'Select All',
                  ),
                ),
              ],
            ),

            // Role filter chips for HOD / Faculty
            if (widget.userRole == 'hod' ||
                widget.userRole == 'professor' ||
                widget.userRole == 'admin') ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in const {
                      'all': 'All',
                      'student': 'Students',
                      'proctor': 'Proctors',
                      'professor': 'Professors',
                    }.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(entry.value),
                          selected: _roleFilter == entry.key,
                          onSelected: (_) =>
                              setState(() => _roleFilter = entry.key),
                        ),
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 6),
            Text(
              'Selected Members: ${_selectedIds.length}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.proctorColor,
              ),
            ),
            const SizedBox(height: 6),

            // Members List
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'No eligible members found.',
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final member = filtered[index];
                        final isSelected = _selectedIds.contains(member.id);
                        final displayName = member.fullName.trim().isNotEmpty
                            ? member.fullName
                            : member.username;

                        return CheckboxListTile(
                          value: isSelected,
                          activeColor: AppTheme.proctorColor,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            '${member.username} • ${member.role.toUpperCase()}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          onChanged: (checked) {
                            setState(() {
                              if (checked == true) {
                                _selectedIds.add(member.id);
                              } else {
                                _selectedIds.remove(member.id);
                              }
                            });
                          },
                        );
                      },
                    ),
            ),

            const SizedBox(height: 10),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: _submitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.proctorColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_circle_outline),
                label: Text(
                  _submitting
                      ? 'Creating...'
                      : 'Create Group (${_selectedIds.length})',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ============================================================
// CHAT TILE
// ============================================================

class _ChatTile extends StatelessWidget {
  final ChatGroup group;

  const _ChatTile({
    required this.group,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin:
          const EdgeInsets.only(
        bottom: 8,
      ),

      elevation: 0,

      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 7,
        ),

        leading: UserAvatar(
          initials:
              _getInitials(group.name),

          color:
              AppTheme.proctorColor,

          size: 48,
        ),

        title: Text(
          group.name.isEmpty
              ? 'Conversation'
              : group.name,

          maxLines: 1,

          overflow:
              TextOverflow.ellipsis,

          style:
              const TextStyle(
            fontWeight:
                FontWeight.w700,
            fontSize: 15,
          ),
        ),

        subtitle: Text(
          _getGroupType(
            group.groupType,
          ),

          style:
              const TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),

        trailing: Row(
          mainAxisSize:
              MainAxisSize.min,

          children: [

            if (group.unreadCount > 0)
              Container(
                padding:
                    const EdgeInsets
                        .symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),

                decoration:
                    BoxDecoration(
                  color:
                      AppTheme.primary,

                  borderRadius:
                      BorderRadius.circular(
                    12,
                  ),
                ),

                child: Text(
                  '${group.unreadCount}',

                  style:
                      const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight:
                        FontWeight.w700,
                  ),
                ),
              ),

            const SizedBox(
              width: 6,
            ),

            const Icon(
              Icons.chevron_right_rounded,
              color: Colors.grey,
            ),
          ],
        ),

        onTap: () {

          Navigator.push(
            context,

            MaterialPageRoute(
              builder: (_) =>
                  ChatRoomScreen(
                group: group,
              ),
            ),
          );
        },
      ),
    );
  }

  String _getInitials(
    String name,
  ) {
    if (name.trim().isEmpty) {
      return 'C';
    }

    final parts =
        name.trim().split(' ');

    if (parts.length == 1) {
      return parts.first[0]
          .toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'
        .toUpperCase();
  }

  String _getGroupType(
    String type,
  ) {
    switch (type) {

      case 'dm':
        return 'Direct Message';

      case 'group':
        return 'Group Chat';

      case 'batch':
        return 'Batch Chat';

      case 'department':
        return 'Department';

      case 'broadcast':
        return 'Broadcast';

      default:
        return type.isEmpty
            ? 'Conversation'
            : type;
    }
  }
}


// ============================================================
// CHAT ROOM SCREEN
// ============================================================

class ChatRoomScreen
    extends StatefulWidget {

  final ChatGroup group;

  const ChatRoomScreen({
    super.key,
    required this.group,
  });

  @override
  State<ChatRoomScreen> createState() =>
      _ChatRoomScreenState();
}


class _ChatRoomScreenState
    extends State<ChatRoomScreen> {

  final TextEditingController
      _controller =
      TextEditingController();

  bool _uploadingFile = false;


  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance
        .addPostFrameCallback((_) {

      if (!mounted) return;

      final provider =
          context.read<ChatProvider>();

      provider.loadMessages(
        widget.group.id,
      );

      provider.connectSocket(
        widget.group.id,
      );
    });
  }


  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }


  // ==========================================================
  // SEND TEXT MESSAGE
  // ==========================================================

  void _sendMessage() {

    final text =
        _controller.text.trim();

    if (text.isEmpty) {
      return;
    }

    context
        .read<ChatProvider>()
        .sendMessage(
          widget.group.id,
          text,
        );

    _controller.clear();
  }


  
// ==========================================================
  // PICK SINGLE FILE (WEB + MOBILE SAFE - file_picker 12.x)
  // ==========================================================

  Future<void> _pickFile() async {
    if (_uploadingFile) {
      return;
    }

    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.any,
      );

      if (file == null) {
        return;
      }

      if (kIsWeb) {
        final Uint8List bytes = await file.xFile.readAsBytes();

        if (bytes.isEmpty) {
          _showError('Unable to read selected file.');
          return;
        }

        await _sendFile(
          '',
          file.name,
          bytes: bytes,
        );
      } else {
        final String? path = file.path;

        if (path == null || path.isEmpty) {
          _showError('Unable to access selected file.');
          return;
        }

        await _sendFile(
          path,
          file.name,
        );
      }
    } catch (e) {
      debugPrint('File picker error: $e');
      _showError('Unable to select file.');
    }
  }

  // ==========================================================
  // PICK IMAGE (WEB + MOBILE SAFE)
  // ==========================================================

  Future<void> _pickImage() async {

    if (_uploadingFile) {
      return;
    }

    try {

      final ImagePicker picker =
          ImagePicker();

      final XFile? image =
          await picker.pickImage(
        source:
            ImageSource.gallery,
      );

      if (image == null) {
        return;
      }

      final Uint8List? bytes =
          kIsWeb ? await image.readAsBytes() : null;

      await _sendFile(
        image.path,
        image.name,
        bytes: bytes,
      );

    } catch (e) {

      debugPrint(
        'Image picker error: $e',
      );

      _showError(
        'Unable to select image.',
      );
    }
  }


  // ==========================================================
  // SEND FILE
  // ==========================================================

  Future<void> _sendFile(
    String path,
    String fileName, {
    Uint8List? bytes,
  }) async {

    if (_uploadingFile) {
      return;
    }

    setState(() {
      _uploadingFile = true;
    });

    try {

      await context
          .read<ChatProvider>()
          .sendFile(
            widget.group.id,
            path,
            fileName,
            fileBytes: bytes,
          );

      if (!mounted) {
        return;
      }

      final error =
          context
              .read<ChatProvider>()
              .error;

      if (error != null &&
          error.isNotEmpty) {

        _showError(error);

      } else {

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
          SnackBar(
            content: Text(
              '$fileName sent successfully.',
            ),
          ),
        );
      }

    } catch (e) {

      debugPrint(
        'Send file error: $e',
      );

      if (mounted) {

        _showError(
          'File upload failed.',
        );
      }

    } finally {

      if (mounted) {

        setState(() {
          _uploadingFile = false;
        });
      }
    }
  }


  // ==========================================================
  // DOWNLOAD FILE
  // ==========================================================

  Future<void> _downloadFile(
    ChatMessage message,
  ) async {

    final String? url =
        message.fileUrl;

    if (url == null ||
        url.isEmpty) {

      _showError(
        'File URL is not available.',
      );

      return;
    }

    final String fileName =
        message.fileName ??
            'downloaded_file';

    _showLoading(
      'Downloading $fileName...',
    );

    try {

      final path =
          await context
              .read<ChatProvider>()
              .downloadFile(
                url,
                fileName,
              );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      if (path == null) {

        _showError(
          context
                  .read<ChatProvider>()
                  .error ??
              'Download failed.',
        );

        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(
            '$fileName downloaded.',
          ),

          action:
              SnackBarAction(
            label: 'OPEN',

            onPressed: () {

              context
                  .read<ChatProvider>()
                  .openDownloadedFile(
                    path,
                  );
            },
          ),
        ),
      );

    } catch (e) {

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      _showError(
        'Download failed.',
      );
    }
  }


  // ==========================================================
  // OPEN FILE
  // ==========================================================

  Future<void> _openFile(
    ChatMessage message,
  ) async {

    final String? url =
        message.fileUrl;

    if (url == null ||
        url.isEmpty) {

      _showError(
        'File URL is not available.',
      );

      return;
    }

    final String fileName =
        message.fileName ??
            'file';

    _showLoading(
      'Opening $fileName...',
    );

    try {

      final success =
          await context
              .read<ChatProvider>()
              .downloadAndOpenFile(
                url,
                fileName,
              );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      if (!success) {

        _showError(
          context
                  .read<ChatProvider>()
                  .error ??
              'Unable to open file.',
        );
      }

    } catch (e) {

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop();

      _showError(
        'Unable to open file.',
      );
    }
  }


  // ==========================================================
  // OPEN IMAGE
  // ==========================================================

  void _openImage(
    ChatMessage message,
  ) {

    final String? url =
        message.fileUrl;

    if (url == null ||
        url.isEmpty) {
      return;
    }

    showDialog(
      context: context,

      barrierColor:
          Colors.black87,

      builder: (_) {

        return Dialog(
          backgroundColor:
              Colors.transparent,

          insetPadding:
              const EdgeInsets.all(
            10,
          ),

          child:
              InteractiveViewer(
            child:
                Image.network(
              url,

              fit:
                  BoxFit.contain,

              errorBuilder:
                  (
                context,
                error,
                stackTrace,
              ) {

                return const Icon(
                  Icons
                      .broken_image_outlined,
                  color:
                      Colors.white,
                  size: 60,
                );
              },
            ),
          ),
        );
      },
    );
  }


  // ==========================================================
  // LOADING DIALOG
  // ==========================================================

  void _showLoading(
    String text,
  ) {

    showDialog(
      context: context,

      barrierDismissible:
          false,

      builder: (_) {

        return AlertDialog(
          content:
              Row(
            children: [

              const SizedBox(
                width: 24,
                height: 24,

                child:
                    CircularProgressIndicator(
                  strokeWidth: 2,
                ),
              ),

              const SizedBox(
                width: 16,
              ),

              Expanded(
                child:
                    Text(text),
              ),
            ],
          ),
        );
      },
    );
  }


  // ==========================================================
  // ERROR
  // ==========================================================

  void _showError(
    String text,
  ) {

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(
      SnackBar(
        content:
            Text(text),

        backgroundColor:
            Colors.red.shade700,
      ),
    );
  }


  // ==========================================================
  // BUILD
  // ==========================================================

  @override
  Widget build(
    BuildContext context,
  ) {

    return Scaffold(
      backgroundColor:
          AppTheme.surface,

      appBar: AppBar(
        title: Text(
          widget.group.name.isEmpty
              ? 'Chat'
              : widget.group.name,
        ),
      ),

      body: Column(
        children: [

          // ==================================================
          // MESSAGES
          // ==================================================

          Expanded(
            child:
                Consumer<ChatProvider>(
              builder: (
                context,
                chat,
                child,
              ) {

                if (chat.isLoading &&
                    chat.messages.isEmpty) {

                  return const Center(
                    child:
                        CircularProgressIndicator(),
                  );
                }


                if (chat.messages.isEmpty) {

                  return const Center(
                    child:
                        Column(
                      mainAxisAlignment:
                          MainAxisAlignment
                              .center,

                      children: [

                        Icon(
                          Icons
                              .chat_bubble_outline,
                          size: 55,
                          color:
                              Colors.grey,
                        ),

                        SizedBox(
                          height: 12,
                        ),

                        Text(
                          'No messages yet',

                          style:
                              TextStyle(
                            color:
                                Colors.grey,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                }


                return ListView.builder(
                  padding:
                      const EdgeInsets.all(
                    12,
                  ),

                  itemCount:
                      chat.messages.length,

                  itemBuilder:
                      (
                    context,
                    index,
                  ) {

                    final message =
                        chat.messages[index];

                    return _MessageBubble(
                      message:
                          message,

                      onOpenFile:
                          () =>
                              _openFile(
                        message,
                      ),

                      onDownloadFile:
                          () =>
                              _downloadFile(
                        message,
                      ),

                      onOpenImage:
                          () =>
                              _openImage(
                        message,
                      ),
                    );
                  },
                );
              },
            ),
          ),


          // ==================================================
          // MESSAGE INPUT
          // ==================================================

          _MessageInput(
            controller:
                _controller,

            onSend:
                _sendMessage,

            onPickFile:
                _pickFile,

            onPickImage:
                _pickImage,

            uploading:
                _uploadingFile,
          ),
        ],
      ),
    );
  }
}


// ============================================================
// MESSAGE BUBBLE
// ============================================================

class _MessageBubble
    extends StatelessWidget {

  final ChatMessage message;

  final VoidCallback onOpenFile;
  final VoidCallback onDownloadFile;
  final VoidCallback onOpenImage;

  const _MessageBubble({
    required this.message,
    required this.onOpenFile,
    required this.onDownloadFile,
    required this.onOpenImage,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return Align(
      alignment:
          Alignment.centerLeft,

      child:
          Container(

        constraints:
            BoxConstraints(
          maxWidth:
              MediaQuery.of(
                    context,
                  ).size.width *
                  0.82,
        ),

        margin:
            const EdgeInsets.only(
          bottom: 8,
        ),

        padding:
            const EdgeInsets.all(
          12,
        ),

        decoration:
            BoxDecoration(
          color:
              Colors.white,

          borderRadius:
              BorderRadius.circular(
            14,
          ),

          border:
              Border.all(
            color:
                const Color(
              0xFFE8EAED,
            ),
          ),
        ),

        child:
            Column(
          crossAxisAlignment:
              CrossAxisAlignment
                  .start,

          children: [

            // SENDER NAME

            if (message.senderName
                .isNotEmpty)
              Text(
                message.senderName,

                style:
                    const TextStyle(
                  fontSize: 11,
                  fontWeight:
                      FontWeight.w700,
                  color:
                      AppTheme.primary,
                ),
              ),

            if (message.senderName
                .isNotEmpty)
              const SizedBox(
                height: 6,
              ),


            // IMAGE

            if (message.isImage &&
                message.fileUrl != null &&
                message.fileUrl!
                    .isNotEmpty)

              _ImageMessage(
                message:
                    message,

                onTap:
                    onOpenImage,
              )


            // FILE

            else if (message.isFile)

              _FileMessage(
                message:
                    message,

                onOpen:
                    onOpenFile,

                onDownload:
                    onDownloadFile,
              )


            // TEXT

            else

              Text(
                message.content,

                style:
                    const TextStyle(
                  fontSize: 14,
                ),
              ),
          ],
        ),
      ),
    );
  }
}


// ============================================================
// IMAGE MESSAGE
// ============================================================

class _ImageMessage
    extends StatelessWidget {

  final ChatMessage message;

  final VoidCallback onTap;

  const _ImageMessage({
    required this.message,
    required this.onTap,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return GestureDetector(
      onTap:
          onTap,

      child:
          ClipRRect(
        borderRadius:
            BorderRadius.circular(
          12,
        ),

        child:
            Image.network(
          message.fileUrl!,

          width:
              230,

          height:
              230,

          fit:
              BoxFit.cover,

          loadingBuilder:
              (
            context,
            child,
            progress,
          ) {

            if (progress == null) {
              return child;
            }

            return const SizedBox(
              width: 230,
              height: 230,

              child:
                  Center(
                child:
                    CircularProgressIndicator(),
              ),
            );
          },

          errorBuilder:
              (
            context,
            error,
            stackTrace,
          ) {

            return Container(
              width:
                  230,

              height:
                  120,

              color:
                  Colors.grey.shade200,

              child:
                  const Center(
                child:
                    Icon(
                  Icons
                      .broken_image_outlined,

                  size:
                      45,

                  color:
                      Colors.grey,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}


// ============================================================
// FILE MESSAGE
// ============================================================

class _FileMessage
    extends StatelessWidget {

  final ChatMessage message;

  final VoidCallback onOpen;
  final VoidCallback onDownload;

  const _FileMessage({
    required this.message,
    required this.onOpen,
    required this.onDownload,
  });


  IconData _getIcon(
    String name,
  ) {

    final lower =
        name.toLowerCase();


    if (lower.endsWith('.pdf')) {
      return Icons.picture_as_pdf;
    }


    if (lower.endsWith('.doc') ||
        lower.endsWith('.docx')) {
      return Icons.description;
    }


    if (lower.endsWith('.xls') ||
        lower.endsWith('.xlsx')) {
      return Icons.table_chart;
    }


    if (lower.endsWith('.ppt') ||
        lower.endsWith('.pptx')) {
      return Icons.slideshow;
    }


    if (lower.endsWith('.zip') ||
        lower.endsWith('.rar')) {
      return Icons.archive;
    }


    if (lower.endsWith('.txt')) {
      return Icons.text_snippet;
    }


    return Icons.insert_drive_file;
  }


  @override
  Widget build(
    BuildContext context,
  ) {

    final fileName =
        message.fileName ??
            'File';


    return Container(
      width:
          280,

      padding:
          const EdgeInsets.all(
        12,
      ),

      decoration:
          BoxDecoration(
        color:
            const Color(
          0xFFF4F6F8,
        ),

        borderRadius:
            BorderRadius.circular(
          12,
        ),
      ),

      child:
          Column(
        children: [

          Row(
            children: [

              Container(
                width:
                    46,

                height:
                    46,

                decoration:
                    BoxDecoration(
                  color:
                      Colors.white,

                  borderRadius:
                      BorderRadius.circular(
                    10,
                  ),
                ),

                child:
                    Icon(
                  _getIcon(
                    fileName,
                  ),

                  color:
                      AppTheme.primary,

                  size:
                      28,
                ),
              ),


              const SizedBox(
                width:
                    10,
              ),


              Expanded(
                child:
                    Text(
                  fileName,

                  maxLines:
                      2,

                  overflow:
                      TextOverflow.ellipsis,

                  style:
                      const TextStyle(
                    fontWeight:
                        FontWeight.w600,

                    fontSize:
                        14,
                  ),
                ),
              ),
            ],
          ),


          const SizedBox(
            height:
                10,
          ),


          Row(
            children: [

              Expanded(
                child:
                    OutlinedButton.icon(
                  onPressed:
                      onOpen,

                  icon:
                      const Icon(
                    Icons.open_in_new,
                    size: 17,
                  ),

                  label:
                      const Text(
                    'Open',
                  ),
                ),
              ),


              const SizedBox(
                width:
                    8,
              ),


              Expanded(
                child:
                    OutlinedButton.icon(
                  onPressed:
                      onDownload,

                  icon:
                      const Icon(
                    Icons.download,
                    size: 17,
                  ),

                  label:
                      const Text(
                    'Download',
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


// ============================================================
// MESSAGE INPUT
// ============================================================

class _MessageInput
    extends StatelessWidget {

  final TextEditingController
      controller;

  final VoidCallback onSend;

  final VoidCallback onPickFile;

  final VoidCallback onPickImage;

  final bool uploading;


  const _MessageInput({
    required this.controller,
    required this.onSend,
    required this.onPickFile,
    required this.onPickImage,
    required this.uploading,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return SafeArea(
      child:
          Container(

        padding:
            const EdgeInsets.all(
          10,
        ),

        color:
            Colors.white,

        child:
            Row(
          children: [

            // ==================================================
            // FILE BUTTON
            // ==================================================

            IconButton(
              onPressed:
                  uploading
                      ? null
                      : onPickFile,

              tooltip:
                  'Choose file',

              icon:
                  const Icon(
                Icons
                    .attach_file_rounded,
              ),

              color:
                  AppTheme.primary,
            ),


            // ==================================================
            // IMAGE BUTTON
            // ==================================================

            IconButton(
              onPressed:
                  uploading
                      ? null
                      : onPickImage,

              tooltip:
                  'Choose image',

              icon:
                  const Icon(
                Icons
                    .image_outlined,
              ),

              color:
                  AppTheme.primary,
            ),


            // ==================================================
            // TEXT FIELD
            // ==================================================

            Expanded(
              child:
                  TextField(

                controller:
                    controller,

                textInputAction:
                    TextInputAction.send,

                onSubmitted:
                    (_) {
                  onSend();
                },

                decoration:
                    InputDecoration(

                  hintText:
                      uploading
                          ? 'Uploading file...'
                          : 'Type a message...',

                  filled:
                      true,

                  fillColor:
                      const Color(
                    0xFFF1F3F4,
                  ),

                  border:
                      OutlineInputBorder(
                    borderRadius:
                        BorderRadius.circular(
                      24,
                    ),

                    borderSide:
                        BorderSide.none,
                  ),

                  contentPadding:
                      const EdgeInsets
                          .symmetric(
                    horizontal:
                        16,

                    vertical:
                        11,
                  ),
                ),
              ),
            ),


            const SizedBox(
              width:
                  8,
            ),


            // ==================================================
            // SEND BUTTON
            // ==================================================

            CircleAvatar(
              backgroundColor:
                  AppTheme.primary,

              child:
                  IconButton(

                onPressed:
                    uploading
                        ? null
                        : onSend,

                icon:
                    uploading

                        ? const SizedBox(
                            width:
                                18,

                            height:
                                18,

                            child:
                                CircularProgressIndicator(
                              strokeWidth:
                                  2,

                              color:
                                  Colors.white,
                            ),
                          )

                        : const Icon(
                            Icons
                                .send_rounded,

                            color:
                                Colors.white,

                            size:
                                20,
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ============================================================
// USER AVATAR
// ============================================================

class UserAvatar
    extends StatelessWidget {

  final String initials;

  final Color color;

  final double size;


  const UserAvatar({
    super.key,
    required this.initials,
    this.color =
        AppTheme.primary,
    this.size =
        42,
  });


  @override
  Widget build(
    BuildContext context,
  ) {

    return CircleAvatar(
      radius:
          size / 2,

      backgroundColor:
          color.withValues(
        alpha:
            0.12,
      ),

      child:
          Text(
        initials,

        style:
            TextStyle(
          color:
              color,

          fontSize:
              size * 0.34,

          fontWeight:
              FontWeight.w800,
        ),
      ),
    );
  }
}