// lib/features/professor/screens/professor_notes_screen.dart

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../services/professor_service.dart';

class ProfessorNotesScreen extends StatefulWidget {
  const ProfessorNotesScreen({super.key});

  @override
  State<ProfessorNotesScreen> createState() =>
      _ProfessorNotesScreenState();
}

class _ProfessorNotesScreenState
    extends State<ProfessorNotesScreen> {
  final ProfessorService _service =
      ProfessorService();

  final TextEditingController _titleController =
      TextEditingController();

  final TextEditingController _descriptionController =
      TextEditingController();

  List<dynamic> _subjects = [];
  List<dynamic> _notes = [];

  int? _selectedSubjectId;

  PlatformFile? _selectedFile;
  Uint8List? _selectedFileBytes;

  String _selectedCategory = 'notes';

  bool _loadingSubjects = true;
  bool _loadingNotes = true;
  bool _uploading = false;

  // ============================================================
  // CATEGORIES
  // ============================================================

  final Map<String, String> _categories = {
    'notes': 'Class Notes',
    'lab': 'Lab Manual',
    'assignment': 'Assignment',
    'syllabus': 'Syllabus',
    'reference': 'Reference Material',
    'other': 'Other',
  };

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  // ============================================================
  // LOAD DATA
  // ============================================================

  Future<void> _loadData() async {
    await Future.wait([
      _loadSubjects(),
      _loadNotes(),
    ]);
  }

  // ============================================================
  // LOAD SUBJECTS
  // ============================================================

  Future<void> _loadSubjects() async {
    try {
      final subjects =
          await _service.getMySubjects();

      if (!mounted) return;

      setState(() {
        _subjects = subjects;
        _loadingSubjects = false;

        if (_subjects.isNotEmpty) {
          _selectedSubjectId =
              int.tryParse(
            _subjects.first['id'].toString(),
          );
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingSubjects = false;
      });

      _showMessage(
        e.toString(),
        isError: true,
      );
    }
  }

  // ============================================================
  // LOAD PROFESSOR UPLOADS
  // ============================================================

  Future<void> _loadNotes() async {
    try {
      final notes =
          await _service.getProfessorNotes();

      if (!mounted) return;

      setState(() {
        _notes = notes;
        _loadingNotes = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loadingNotes = false;
      });

      _showMessage(
        e.toString(),
        isError: true,
      );
    }
  }

  // ============================================================
  // SELECT FILE (WEB + MOBILE SAFE - file_picker 12.x)
  // ============================================================

  Future<void> _selectFile() async {
    try {
      final PlatformFile? file =
          await FilePicker.pickFile(
        type: FileType.any,
      );

      if (file == null) {
        return;
      }

      Uint8List? bytes;
      if (kIsWeb) {
        bytes = await file.xFile.readAsBytes();
        if (bytes.isEmpty) {
          if (!mounted) return;
          _showMessage(
            'Unable to read selected file.',
            isError: true,
          );
          return;
        }
      }

      if (!mounted) return;

      setState(() {
        _selectedFile = file;
        _selectedFileBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Unable to select file: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // UPLOAD
  // ============================================================

  Future<void> _uploadNote() async {
    final title =
        _titleController.text.trim();

    if (_selectedSubjectId == null) {
      _showMessage(
        'Please select a subject.',
        isError: true,
      );
      return;
    }

    if (title.isEmpty) {
      _showMessage(
        'Please enter a material title.',
        isError: true,
      );
      return;
    }

    if (_selectedFile == null) {
      _showMessage(
        'Please select a file.',
        isError: true,
      );
      return;
    }

    setState(() {
      _uploading = true;
    });

    try {
      await _service.uploadNote(
        subjectId: _selectedSubjectId!,
        title: title,
        description:
            _descriptionController.text.trim(),
        category: _selectedCategory,
        file: _selectedFile!,
        fileBytes: _selectedFileBytes,
      );

      if (!mounted) return;

      _titleController.clear();
      _descriptionController.clear();

      setState(() {
        _selectedFile = null;
        _selectedFileBytes = null;
        _selectedCategory = 'notes';
      });

      _showMessage(
        'Material uploaded successfully.',
      );

      await _loadNotes();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString(),
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
        });
      }
    }
  }

  // ============================================================
  // GET LOCAL FILE PATH
  // ============================================================

  Future<String> _getLocalFilePath(
    Map<String, dynamic> note,
  ) async {
    final noteId =
        int.tryParse(
      note['id']?.toString() ?? '',
    );

    final title =
        note['title']?.toString() ??
            'download';

    final directory =
        await getApplicationDocumentsDirectory();

    String extension = 'pdf';

    final fileUrl =
        note['file']?.toString() ?? '';

    if (fileUrl.contains('.')) {
      final lastPart =
          fileUrl.split('/').last;

      if (lastPart.contains('.')) {
        extension = lastPart
            .split('.')
            .last
            .split('?')
            .first;

        if (extension.isEmpty) {
          extension = 'pdf';
        }
      }
    }

    final safeTitle = title
        .replaceAll(
          RegExp(r'[\\/:*?"<>|]'),
          '_',
        )
        .trim();

    final fileName =
        '${safeTitle.isEmpty ? 'note_$noteId' : safeTitle}.$extension';

    return '${directory.path}/$fileName';
  }

  String _resolveNoteUrl(Map<String, dynamic> note) {
    final raw = (note['file_url'] ?? note['file'] ?? '').toString().trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http')) return raw;
    final baseOrigin =
        ApiClient.baseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
    return raw.startsWith('/') ? '$baseOrigin$raw' : '$baseOrigin/$raw';
  }

  // ============================================================
  // DOWNLOAD
  // ============================================================

  Future<void> _downloadNote(
    Map<String, dynamic> note,
  ) async {
    final noteId =
        int.tryParse(
      note['id']?.toString() ?? '',
    );

    if (noteId == null) {
      _showMessage(
        'Invalid note ID.',
        isError: true,
      );
      return;
    }

    if (kIsWeb) {
      final url = _resolveNoteUrl(note);
      if (url.isEmpty) {
        _showMessage('File URL is not available.', isError: true);
        return;
      }
      await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
      return;
    }

    _showMessage(
      'Downloading...',
    );

    try {
      final path =
          await _getLocalFilePath(note);

      final token =
          await ApiClient()
              .getAccessToken();

      await Dio().download(
        '${ApiClient.baseUrl}/notes/$noteId/download/',
        path,
        options: Options(
          headers: {
            'Authorization':
                'Bearer $token',
          },
        ),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .hideCurrentSnackBar();

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: const Text(
            'Material downloaded successfully.',
          ),
          action: SnackBarAction(
            label: 'OPEN',
            onPressed: () {
              OpenFile.open(path);
            },
          ),
        ),
      );

      await _loadNotes();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .hideCurrentSnackBar();

      _showMessage(
        'Download failed: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // OPEN DOWNLOADED FILE
  // ============================================================

  Future<void> _openDownloadedNote(
    Map<String, dynamic> note,
  ) async {
    if (kIsWeb) {
      final url = _resolveNoteUrl(note);
      if (url.isEmpty) {
        _showMessage('File URL is not available.', isError: true);
        return;
      }
      await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
      return;
    }

    try {
      final path =
          await _getLocalFilePath(note);

      final file = File(path);

      if (!await file.exists()) {
        _showMessage(
          'File is not downloaded yet. Please download it first.',
          isError: true,
        );
        return;
      }

      final result =
          await OpenFile.open(path);

      if (result.type != ResultType.done) {
        if (!mounted) return;

        _showMessage(
          'Unable to open this file.',
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Unable to open file: $e',
        isError: true,
      );
    }
  }

  // ============================================================
  // DELETE
  // ============================================================

  Future<void> _deleteNote(
    int noteId,
  ) async {
    final confirm =
        await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            'Delete Material',
          ),
          content: const Text(
            'Are you sure you want to delete this uploaded material?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  context,
                  true,
                );
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirm != true) {
      return;
    }

    try {
      await _service.deleteNote(
        noteId,
      );

      if (!mounted) return;

      _showMessage(
        'Material deleted successfully.',
      );

      await _loadNotes();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString(),
        isError: true,
      );
    }
  }

  // ============================================================
  // MESSAGE
  // ============================================================

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        content: Text(
          message.replaceFirst(
            'Exception: ',
            '',
          ),
        ),
        backgroundColor:
            isError
                ? Colors.red
                : Colors.green,
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor:
          const Color(0xFFF7F8FA),

      appBar: AppBar(
        title: const Text(
          'Professor Notes',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor:
            Colors.blue,
        foregroundColor:
            Colors.white,
      ),

      body: RefreshIndicator(
        onRefresh: _loadData,

        child: SingleChildScrollView(
          physics:
              const AlwaysScrollableScrollPhysics(),

          padding:
              const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              // ==================================================
              // UPLOAD MATERIAL
              // ==================================================

              const Text(
                'Upload Material',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              Container(
                width: double.infinity,

                padding:
                    const EdgeInsets.all(20),

                decoration:
                    BoxDecoration(
                  color: Colors.white,

                  borderRadius:
                      BorderRadius.circular(
                    18,
                  ),

                  boxShadow: [
                    BoxShadow(
                      color:
                          Colors.black.withValues(
                        alpha: 0.06,
                      ),
                      blurRadius: 10,
                      offset:
                          const Offset(0, 4),
                    ),
                  ],
                ),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    // ==================================================
                    // CATEGORY
                    // ==================================================

                    const Text(
                      'Category',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    DropdownButtonFormField<
                        String>(
                      value:
                          _selectedCategory,

                      decoration:
                          InputDecoration(
                        prefixIcon:
                            const Icon(
                          Icons
                              .category_outlined,
                        ),
                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),

                      items:
                          _categories.entries
                              .map(
                        (entry) {
                          return DropdownMenuItem<
                              String>(
                            value:
                                entry.key,
                            child: Text(
                              entry.value,
                            ),
                          );
                        },
                      ).toList(),

                      onChanged:
                          (value) {
                        if (value ==
                            null) {
                          return;
                        }

                        setState(() {
                          _selectedCategory =
                              value;
                        });
                      },
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    // ==================================================
                    // SUBJECT
                    // ==================================================

                    const Text(
                      'Subject',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    _loadingSubjects
                        ? const LinearProgressIndicator()
                        : DropdownButtonFormField<
                            int>(
                            value:
                                _selectedSubjectId,

                            decoration:
                                InputDecoration(
                              prefixIcon:
                                  const Icon(
                                Icons
                                    .book_outlined,
                              ),
                              border:
                                  OutlineInputBorder(
                                borderRadius:
                                    BorderRadius.circular(
                                  12,
                                ),
                              ),
                            ),

                            hint:
                                const Text(
                              'Select subject',
                            ),

                            items:
                                _subjects.map(
                              (subject) {
                                final id =
                                    int.tryParse(
                                  subject[
                                          'id']
                                      .toString(),
                                );

                                return DropdownMenuItem<
                                    int>(
                                  value: id,
                                  child: Text(
                                    '${subject['code']} - ${subject['name']}',
                                    overflow:
                                        TextOverflow
                                            .ellipsis,
                                  ),
                                );
                              },
                            ).toList(),

                            onChanged:
                                (value) {
                              setState(() {
                                _selectedSubjectId =
                                    value;
                              });
                            },
                          ),

                    const SizedBox(
                      height: 18,
                    ),

                    // ==================================================
                    // TITLE
                    // ==================================================

                    const Text(
                      'Title',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    TextField(
                      controller:
                          _titleController,

                      decoration:
                          InputDecoration(
                        hintText:
                            'Example: Big Data Unit 1',

                        prefixIcon:
                            const Icon(
                          Icons.title,
                        ),

                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    // ==================================================
                    // DESCRIPTION
                    // ==================================================

                    const Text(
                      'Description',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    TextField(
                      controller:
                          _descriptionController,

                      maxLines: 3,

                      decoration:
                          InputDecoration(
                        hintText:
                            'Enter a short description',

                        prefixIcon:
                            const Icon(
                          Icons
                              .description_outlined,
                        ),

                        border:
                            OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(
                            12,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    // ==================================================
                    // FILE
                    // ==================================================

                    const Text(
                      'File',
                      style: TextStyle(
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    InkWell(
                      onTap:
                          _selectFile,

                      borderRadius:
                          BorderRadius.circular(
                        14,
                      ),

                      child: Container(
                        width:
                            double.infinity,

                        padding:
                            const EdgeInsets.all(
                          18,
                        ),

                        decoration:
                            BoxDecoration(
                          color: Colors.blue
                              .withValues(
                            alpha: 0.06,
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            14,
                          ),

                          border:
                              Border.all(
                            color: Colors.blue
                                .withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),

                        child: Row(
                          children: [
                            const Icon(
                              Icons
                                  .cloud_upload_outlined,
                              color:
                                  Colors.blue,
                              size: 35,
                            ),

                            const SizedBox(
                              width: 15,
                            ),

                            Expanded(
                              child:
                                  Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,

                                children: [
                                  Text(
                                    _selectedFile
                                            ?.name ??
                                        'Choose a file',

                                    style:
                                        const TextStyle(
                                      fontWeight:
                                          FontWeight.bold,
                                      fontSize:
                                          16,
                                    ),
                                  ),

                                  const SizedBox(
                                    height: 5,
                                  ),

                                  Text(
                                    _selectedFile ==
                                            null
                                        ? 'PDF, DOC, DOCX, PPT, PPTX'
                                        : 'Ready to upload',

                                    style:
                                        TextStyle(
                                      color: Colors
                                          .grey
                                          .shade600,
                                      fontSize:
                                          13,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const Icon(
                              Icons
                                  .folder_open_outlined,
                              color:
                                  Colors.blue,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    // ==================================================
                    // UPLOAD BUTTON
                    // ==================================================

                    SizedBox(
                      width:
                          double.infinity,

                      height: 52,

                      child:
                          ElevatedButton.icon(
                        onPressed:
                            _uploading
                                ? null
                                : _uploadNote,

                        icon:
                            _uploading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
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
                                        .cloud_upload,
                                  ),

                        label:
                            Text(
                          _uploading
                              ? 'Uploading...'
                              : 'UPLOAD',
                        ),

                        style:
                            ElevatedButton
                                .styleFrom(
                          backgroundColor:
                              Colors.blue,
                          foregroundColor:
                              Colors.white,

                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                              12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(
                height: 30,
              ),

              // ==================================================
              // MY UPLOADED MATERIALS
              // ==================================================

              const Text(
                'My Uploaded Materials',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(
                height: 15,
              ),

              _buildNotesList(),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // NOTES LIST
  // ============================================================

  Widget _buildNotesList() {
    if (_loadingNotes) {
      return const Center(
        child: Padding(
          padding:
              EdgeInsets.all(30),
          child:
              CircularProgressIndicator(),
        ),
      );
    }

    if (_notes.isEmpty) {
      return Container(
        width: double.infinity,

        padding:
            const EdgeInsets.all(35),

        decoration:
            BoxDecoration(
          color: Colors.white,

          borderRadius:
              BorderRadius.circular(
            18,
          ),
        ),

        child: Column(
          children: [
            Icon(
              Icons
                  .folder_open_outlined,
              size: 55,
              color:
                  Colors.grey.shade400,
            ),

            const SizedBox(
              height: 12,
            ),

            Text(
              'No materials uploaded yet.',
              style: TextStyle(
                fontSize: 16,
                color:
                    Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children:
          _notes.map(
        (rawNote) {
          final note =
              Map<String, dynamic>.from(
            rawNote as Map,
          );

          final noteId =
              int.tryParse(
            note['id']?.toString() ??
                '',
          );

          final title =
              note['title']
                      ?.toString() ??
                  'Untitled Material';

          final description =
              note['description']
                      ?.toString() ??
                  '';

          final subject =
              note['subject_name']
                      ?.toString() ??
                  '';

          final code =
              note['subject_code']
                      ?.toString() ??
                  '';

          final category =
              note['category']
                      ?.toString() ??
                  'notes';

          final downloadCount =
              note['download_count']
                      ?.toString() ??
                  '0';

          final fileSize =
              note['file_size_display']
                      ?.toString() ??
                  '';

          return Card(
            margin:
                const EdgeInsets.only(
              bottom: 14,
            ),

            elevation: 1,

            shape:
                RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(
                16,
              ),
            ),

            child: Padding(
              padding:
                  const EdgeInsets.all(
                16,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,

                children: [
                  Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      Container(
                        width: 52,
                        height: 52,

                        decoration:
                            BoxDecoration(
                          color: Colors.blue
                              .withValues(
                            alpha: 0.10,
                          ),

                          borderRadius:
                              BorderRadius.circular(
                            14,
                          ),
                        ),

                        child:
                            const Icon(
                          Icons
                              .description_outlined,
                          color:
                              Colors.blue,
                          size: 28,
                        ),
                      ),

                      const SizedBox(
                        width: 14,
                      ),

                      Expanded(
                        child:
                            Column(
                          crossAxisAlignment:
                              CrossAxisAlignment
                                  .start,

                          children: [
                            Text(
                              title,

                              maxLines: 2,

                              overflow:
                                  TextOverflow
                                      .ellipsis,

                              style:
                                  const TextStyle(
                                fontSize: 17,
                                fontWeight:
                                    FontWeight
                                        .bold,
                              ),
                            ),

                            const SizedBox(
                              height: 5,
                            ),

                            Text(
                              '$code${subject.isNotEmpty ? ' • $subject' : ''}',

                              maxLines: 1,

                              overflow:
                                  TextOverflow
                                      .ellipsis,

                              style:
                                  TextStyle(
                                color: Colors
                                    .grey
                                    .shade600,
                                fontSize: 13,
                              ),
                            ),

                            const SizedBox(
                              height: 8,
                            ),

                            Wrap(
                              spacing: 8,
                              runSpacing: 6,

                              children: [
                                _infoBadge(
                                  category
                                      .toUpperCase(),
                                  Colors.blue,
                                ),

                                if (fileSize
                                    .isNotEmpty)
                                  _infoBadge(
                                    fileSize,
                                    Colors.grey,
                                  ),

                                _infoBadge(
                                  'Downloads: $downloadCount',
                                  Colors.green,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (description
                      .isNotEmpty) ...[
                    const SizedBox(
                      height: 12,
                    ),

                    Text(
                      description,

                      maxLines: 2,

                      overflow:
                          TextOverflow.ellipsis,

                      style: TextStyle(
                        color: Colors
                            .grey
                            .shade700,
                        fontSize: 13,
                      ),
                    ),
                  ],

                  const SizedBox(
                    height: 14,
                  ),

                  const Divider(
                    height: 1,
                  ),

                  const SizedBox(
                    height: 12,
                  ),

                  Row(
                    children: [
                      Expanded(
                        child:
                            OutlinedButton.icon(
                          onPressed:
                              noteId == null
                                  ? null
                                  : () {
                                      _downloadNote(
                                        note,
                                      );
                                    },

                          icon:
                              const Icon(
                            Icons
                                .download_rounded,
                          ),

                          label:
                              const Text(
                            'DOWNLOAD',
                          ),

                          style:
                              OutlinedButton
                                  .styleFrom(
                            foregroundColor:
                                Colors.blue,

                            side:
                                const BorderSide(
                              color:
                                  Colors.blue,
                            ),

                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                10,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        width: 10,
                      ),

                      Expanded(
                        child:
                            OutlinedButton.icon(
                          onPressed:
                              noteId == null
                                  ? null
                                  : () {
                                      _openDownloadedNote(
                                        note,
                                      );
                                    },

                          icon:
                              const Icon(
                            Icons
                                .open_in_new_rounded,
                          ),

                          label:
                              const Text(
                            'OPEN',
                          ),

                          style:
                              OutlinedButton
                                  .styleFrom(
                            foregroundColor:
                                Colors.green,

                            side:
                                const BorderSide(
                              color:
                                  Colors.green,
                            ),

                            shape:
                                RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius
                                      .circular(
                                10,
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        width: 10,
                      ),

                      IconButton(
                        tooltip:
                            'Delete',

                        onPressed:
                            noteId == null
                                ? null
                                : () {
                                    _deleteNote(
                                      noteId,
                                    );
                                  },

                        icon:
                            const Icon(
                          Icons
                              .delete_outline,
                          color:
                              Colors.red,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ).toList(),
    );
  }

  Widget _infoBadge(
    String text,
    Color color,
  ) {
    return Container(
      padding:
          const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 4,
      ),

      decoration:
          BoxDecoration(
        color:
            color.withValues(
          alpha: 0.10,
        ),

        borderRadius:
            BorderRadius.circular(
          7,
        ),
      ),

      child: Text(
        text,

        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight:
              FontWeight.w600,
        ),
      ),
    );
  }
}