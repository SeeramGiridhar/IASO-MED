import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/upload_queue.dart';
import 'patient_models.dart';

class _SelectedFile {
  final String path;
  final String name;
  final String mimeType;
  final int sizeBytes;

  const _SelectedFile({
    required this.path,
    required this.name,
    required this.mimeType,
    required this.sizeBytes,
  });
}

/// Bottom sheet allowing Camera scan, Gallery images, and multi-PDF picking,
/// metadata entry, automatic photo compression, and 4-language AI analysis selection.
class ReportUploadSheet extends StatefulWidget {
  final ReportUploadQueue queue;
  final String defaultLanguage;

  const ReportUploadSheet({
    super.key,
    required this.queue,
    this.defaultLanguage = 'en',
  });

  @override
  State<ReportUploadSheet> createState() => _ReportUploadSheetState();
}

class _ReportUploadSheetState extends State<ReportUploadSheet> {
  final _titleController = TextEditingController();
  final _clinicController = TextEditingController();
  final _notesController = TextEditingController();
  final _imagePicker = ImagePicker();

  String _category = 'Blood Test';
  late String _language = kSupportedLanguages.containsKey(widget.defaultLanguage)
      ? widget.defaultLanguage
      : 'en';
  final List<_SelectedFile> _files = [];
  String? _error;

  static const _categories = [
    'Blood Test',
    'Lab Report',
    'Prescription',
    'Scan / X-Ray',
    'General',
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _clinicController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickFromCamera() async {
    try {
      // Automatically compress large camera photos for faster mobile upload
      final shot = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1800,
        imageQuality: 82,
      );
      if (shot == null) return;
      final size = await File(shot.path).length();
      setState(() {
        _error = null;
        _files.add(_SelectedFile(
          path: shot.path,
          name: shot.name,
          mimeType: 'image/jpeg',
          sizeBytes: size,
        ));
      });
    } catch (_) {
      setState(() => _error = 'Could not open camera.');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final shots = await _imagePicker.pickMultiImage(
        maxWidth: 1800,
        imageQuality: 82,
      );
      if (shots.isEmpty) return;
      final added = <_SelectedFile>[];
      for (final shot in shots) {
        final size = await File(shot.path).length();
        added.add(_SelectedFile(
          path: shot.path,
          name: shot.name,
          mimeType: 'image/jpeg',
          sizeBytes: size,
        ));
      }
      setState(() {
        _error = null;
        _files.addAll(added);
      });
    } catch (_) {
      setState(() => _error = 'Could not open gallery.');
    }
  }

  Future<void> _pickPdfs() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: true,
      );
      if (res == null || res.files.isEmpty) return;
      final added = <_SelectedFile>[];
      for (final f in res.files) {
        if (f.path == null) continue;
        final size = f.size > 0 ? f.size : await File(f.path!).length();
        added.add(_SelectedFile(
          path: f.path!,
          name: f.name,
          mimeType: 'application/pdf',
          sizeBytes: size,
        ));
      }
      setState(() {
        _error = null;
        _files.addAll(added);
      });
    } catch (_) {
      setState(() => _error = 'Could not pick PDF files.');
    }
  }

  void _startUpload() {
    if (_files.isEmpty) {
      setState(() => _error = 'Select at least one photo or PDF report.');
      return;
    }

    for (var i = 0; i < _files.length; i++) {
      final f = _files[i];
      final baseTitle = _titleController.text.trim();
      final title = baseTitle.isEmpty
          ? f.name
          : (_files.length > 1 ? '$baseTitle (${i + 1})' : baseTitle);

      widget.queue.enqueue(
        UploadTaskItem(
          id: '${DateTime.now().microsecondsSinceEpoch}_$i',
          filePath: f.path,
          fileName: f.name,
          mimeType: f.mimeType,
          title: title,
          category: _category,
          hospitalClinic: _clinicController.text,
          notes: _notesController.text,
          preferredLanguage: _language,
          totalBytes: f.sizeBytes,
        ),
      );
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Upload Medical Report',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _pickFromCamera,
                  icon: const Icon(Icons.camera_alt_outlined, size: 18),
                  label: const Text('Camera'),
                ),
                OutlinedButton.icon(
                  onPressed: _pickFromGallery,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Gallery'),
                ),
                OutlinedButton.icon(
                  onPressed: _pickPdfs,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Multi-PDF'),
                ),
              ],
            ),
            if (_files.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (var i = 0; i < _files.length; i++)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _files[i].mimeType == 'application/pdf'
                        ? Icons.picture_as_pdf
                        : Icons.image_outlined,
                  ),
                  title: Text(_files[i].name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${(_files[i].sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB'),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() => _files.removeAt(i)),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Report Title (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _category = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _clinicController,
              decoration: const InputDecoration(
                labelText: 'Hospital / Lab (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            const Text('AI Analysis Language', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final entry in kSupportedLanguages.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _language == entry.key,
                    onSelected: (_) => setState(() => _language = entry.key),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _startUpload,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(
                _files.isEmpty ? 'Start Upload & AI Analysis' : 'Upload ${_files.length} File(s)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
