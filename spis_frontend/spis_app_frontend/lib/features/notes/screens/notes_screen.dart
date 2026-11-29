// lib/features/notes/screens/notes_screen.dart

import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import '../../../core/api/api_client.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/app_theme.dart';

class NotesScreen extends StatefulWidget {
  final bool embedded;

  const NotesScreen({
    super.key,
    this.embedded = false,
  });

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  List<Note> _notes = [];
  bool _loading = true;

  String _selCat = 'all';
  int? _selSem;

  final TextEditingController _search = TextEditingController();

  final Map<String, String> _categories = {
    'all': 'All',
    'notes': 'Notes',
    'lab': 'Lab Manual',
    'assignment': 'Assignment',
    'syllabus': 'Syllabus',
    'reference': 'Reference',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAD NOTES
  // ============================================================

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
      });
    }

    try {
      final Map<String, dynamic> params = <String, dynamic>{};

      if (_selCat != 'all') {
        params['category'] = _selCat;
      }

      if (_selSem != null) {
        params['semester'] = _selSem;
      }

      if (_search.text.trim().isNotEmpty) {
        params['search'] = _search.text.trim();
      }

      final response = await ApiClient().dio.get(
        '/notes/',
        queryParameters: params,
      );

      if (!mounted) return;

      final data = response.data;

      List<dynamic> rawNotes;

      if (data is Map<String, dynamic>) {
        rawNotes = (data['results'] as List?) ?? <dynamic>[];
      } else if (data is List) {
        rawNotes = data;
      } else {
        rawNotes = <dynamic>[];
      }

      setState(() {
        _notes = rawNotes
            .map<Note>(
              (item) => Note.fromJson(item),
            )
            .toList();

        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to load notes: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // DOWNLOAD + AUTOMATICALLY OPEN (WEB + MOBILE SAFE)
  // ============================================================

  Future<void> _download(Note note) async {
    final messenger = ScaffoldMessenger.of(context);

    messenger.showSnackBar(
      const SnackBar(
        content: Text('Downloading...'),
      ),
    );

    try {
      final safeName = note.title
          .replaceAll(
            RegExp(r'[\\/:*?"<>|]'),
            '_',
          )
          .trim();

      final fileName =
          safeName.isEmpty ? 'note_${note.id}.pdf' : '$safeName.pdf';

      final token = await ApiClient().getAccessToken();
      final downloadUrl = '${ApiClient.baseUrl}/notes/${note.id}/download/';

      if (kIsWeb) {
        final response = await Dio().get<List<int>>(
          downloadUrl,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {
              'Authorization': 'Bearer $token',
            },
          ),
        );

        final bytes = Uint8List.fromList(response.data ?? <int>[]);
        final blob = html.Blob([bytes], 'application/pdf');
        final blobUrl = html.Url.createObjectUrlFromBlob(blob);

        final anchor = html.AnchorElement(href: blobUrl)
          ..setAttribute('download', fileName)
          ..style.display = 'none';
        html.document.body?.children.add(anchor);
        anchor.click();
        anchor.remove();
        html.Url.revokeObjectUrl(blobUrl);

        if (!mounted) return;
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Downloaded $fileName'),
            duration: const Duration(seconds: 2),
          ),
        );
        return;
      }

      final directory = await getApplicationDocumentsDirectory();
      final path = '${directory.path}/$fileName';

      await Dio().download(
        downloadUrl,
        path,
        options: Options(
          headers: {
            'Authorization': 'Bearer $token',
          },
        ),
      );

      if (!mounted) return;

      messenger.hideCurrentSnackBar();

      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Downloaded successfully. Opening...',
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // ========================================================
      // AUTOMATICALLY OPEN THE DOWNLOADED FILE
      // ========================================================

      await OpenFile.open(path);
    } catch (e) {
      if (!mounted) return;

      messenger.hideCurrentSnackBar();

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Download error: $e',
          ),
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surface,

      appBar: widget.embedded
          ? null
          : AppBar(
              title: const Text(
                'Notes & Materials',
              ),
            ),

      body: Column(
        children: [
          // ==================================================
          // SEARCH AND FILTERS
          // ==================================================

          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(
              16,
              8,
              16,
              12,
            ),
            child: Column(
              children: [
                if (widget.embedded)
                  const Padding(
                    padding: EdgeInsets.only(
                      bottom: 10,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Notes & Materials',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),

                // ==================================================
                // SEARCH
                // ==================================================

                TextField(
                  controller: _search,

                  onSubmitted: (_) {
                    _load();
                  },

                  decoration: InputDecoration(
                    hintText: 'Search notes...',

                    prefixIcon: const Icon(
                      Icons.search,
                      size: 20,
                    ),

                    suffixIcon: _search.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.clear,
                              size: 18,
                            ),
                            onPressed: () {
                              _search.clear();

                              setState(() {});

                              _load();
                            },
                          )
                        : null,

                    filled: true,

                    fillColor: const Color(0xFFF1F3F4),

                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),

                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),

                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.primary,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // ==================================================
                // CATEGORY + SEMESTER FILTERS
                // ==================================================

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,

                  child: Row(
                    children: [
                      ..._categories.entries.map(
                        (entry) {
                          final selected = _selCat == entry.key;

                          return Padding(
                            padding: const EdgeInsets.only(
                              right: 8,
                            ),
                            child: FilterChip(
                              label: Text(
                                entry.value,
                              ),

                              selected: selected,

                              onSelected: (_) {
                                setState(() {
                                  _selCat = entry.key;
                                });

                                _load();
                              },

                              selectedColor: AppTheme.primary.withValues(
                                alpha: 0.15,
                              ),

                              labelStyle: TextStyle(
                                color: selected
                                    ? AppTheme.primary
                                    : Colors.grey,

                                fontWeight: FontWeight.w500,

                                fontSize: 12,
                              ),
                            ),
                          );
                        },
                      ),

                      // ==================================================
                      // SEMESTER
                      // ==================================================

                      DropdownButton<int?>(
                        value: _selSem,

                        hint: const Text(
                          'Sem',
                          style: TextStyle(
                            fontSize: 12,
                          ),
                        ),

                        underline: const SizedBox(),

                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('All Sem'),
                          ),

                          ...List.generate(
                            8,
                            (index) {
                              final semester = index + 1;

                              return DropdownMenuItem<int?>(
                                value: semester,
                                child: Text(
                                  'Sem $semester',
                                ),
                              );
                            },
                          ),
                        ],

                        onChanged: (value) {
                          setState(() {
                            _selSem = value;
                          });

                          _load();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ==================================================
          // NOTES LIST
          // ==================================================

          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _notes.isEmpty
                    ? const _NotesEmptyView(
                        icon: Icons.menu_book_outlined,
                        title: 'No notes found',
                        subtitle: 'Try changing filters or search terms',
                      )
                    : RefreshIndicator(
                        onRefresh: _load,

                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),

                          padding: const EdgeInsets.all(
                            12,
                          ),

                          itemCount: _notes.length,

                          itemBuilder: (context, index) {
                            final note = _notes[index];

                            return _NoteCard(
                              note: note,
                              onDownload: _download,
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// NOTE CARD
// ============================================================

class _NoteCard extends StatelessWidget {
  final Note note;

  final Future<void> Function(Note) onDownload;

  const _NoteCard({
    required this.note,
    required this.onDownload,
  });

  // ==========================================================
  // CATEGORY COLOR
  // ==========================================================

  Color get _catColor {
    switch (note.category) {
      case 'lab':
        return AppTheme.success;

      case 'assignment':
        return AppTheme.warning;

      case 'syllabus':
        return AppTheme.proctorColor;

      case 'reference':
        return AppTheme.secondary;

      default:
        return AppTheme.primary;
    }
  }

  // ==========================================================
  // CATEGORY ICON
  // ==========================================================

  IconData get _catIcon {
    switch (note.category) {
      case 'lab':
        return Icons.science_outlined;

      case 'assignment':
        return Icons.assignment_outlined;

      case 'syllabus':
        return Icons.list_alt_outlined;

      case 'reference':
        return Icons.library_books_outlined;

      default:
        return Icons.menu_book_outlined;
    }
  }

  // ==========================================================
  // BUILD NOTE CARD
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),

      elevation: 0,

      child: Padding(
        padding: const EdgeInsets.all(14),

        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            // ==================================================
            // CATEGORY ICON
            // ==================================================

            Container(
              width: 44,
              height: 44,

              decoration: BoxDecoration(
                color: _catColor.withValues(
                  alpha: 0.10,
                ),

                borderRadius: BorderRadius.circular(10),
              ),

              child: Icon(
                _catIcon,
                color: _catColor,
                size: 22,
              ),
            ),

            const SizedBox(width: 12),

            // ==================================================
            // NOTE INFORMATION
            // ==================================================

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  Text(
                    note.title,

                    maxLines: 2,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    '${note.subjectCode} • Sem ${note.semester}',

                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 6),

                  // ==================================================
                  // CATEGORY + DOWNLOAD COUNT + FILE SIZE
                  // ==================================================

                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),

                        decoration: BoxDecoration(
                          color: _catColor.withValues(
                            alpha: 0.10,
                          ),

                          borderRadius: BorderRadius.circular(6),
                        ),

                        child: Text(
                          note.category,

                          style: TextStyle(
                            color: _catColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),

                      const SizedBox(width: 8),

                      const Icon(
                        Icons.download_outlined,
                        size: 13,
                        color: Colors.grey,
                      ),

                      const SizedBox(width: 3),

                      Text(
                        '${note.downloadCount}',

                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 11,
                        ),
                      ),

                      const SizedBox(width: 8),

                      Flexible(
                        child: Text(
                          note.fileSizeDisplay,

                          overflow: TextOverflow.ellipsis,

                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 5),

                  // ==================================================
                  // UPLOADED BY
                  // ==================================================

                  Text(
                    'By ${note.uploadedByName}',

                    maxLines: 1,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 4),

            // ==================================================
            // DOWNLOAD BUTTON
            //
            // After download completes, PDF automatically opens.
            // ==================================================

            IconButton(
              icon: const Icon(
                Icons.download_rounded,
              ),

              color: AppTheme.primary,

              tooltip: 'Download and Open',

              onPressed: () {
                onDownload(note);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// EMPTY VIEW
// ============================================================

class _NotesEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _NotesEmptyView({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),

        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,

          children: [
            Icon(
              icon,
              size: 64,
              color: Colors.grey,
            ),

            const SizedBox(height: 16),

            Text(
              title,

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              subtitle,

              textAlign: TextAlign.center,

              style: const TextStyle(
                fontSize: 13,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}