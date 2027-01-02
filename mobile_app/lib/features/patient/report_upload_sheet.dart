import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/upload_queue.dart';
import '../shared/medical_disclaimer.dart';
import 'patient_models.dart';

/// Maps camera, gallery/photos, or PDF picker errors (including Android 13–17
/// runtime permission denials) to friendly inline error messages.
String friendlyPickerError(Object error, {required String source}) {
  final normalizedSource = source.trim().toLowerCase();
  var isPermissionDenied = false;

  if (error is PlatformException) {
    final code = error.code.toLowerCase();
    final msg = (error.message ?? '').toLowerCase();
    isPermissionDenied = code == 'camera_access_denied' ||
        code == 'camera_access_restricted' ||
        code == 'photo_access_denied' ||
        code == 'read_external_storage_denied' ||
        code == 'permission_denied' ||
        code.contains('denied') ||
        code.contains('permission') ||
        msg.contains('permission') ||
        msg.contains('denied');
  } else {
    final msg = error.toString().toLowerCase();
    isPermissionDenied = msg.contains('permission') || msg.contains('denied');
  }

  switch (normalizedSource) {
    case 'camera':
      return isPermissionDenied
          ? 'Camera permission was denied. Allow Camera in Android Settings to scan reports.'
          : 'Could not open camera. Please check camera availability and try again.';
    case 'gallery':
      return isPermissionDenied
          ? 'Photos access was denied. You can still pick PDF files or enable Photos in Settings.'
          : 'Could not open gallery. Please check Photos access and try again.';
    case 'pdf':
    default:
      return isPermissionDenied
          ? 'File access was denied or unavailable. Please grant access and try again.'
          : 'Could not pick PDF files. Please grant file access and try again.';
  }
}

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
      if (!mounted) return;
      if (shot == null) return;
      final size = await File(shot.path).length();
      if (!mounted) return;
      setState(() {
        _error = null;
        _files.add(_SelectedFile(
          path: shot.path,
          name: shot.name,
          mimeType: 'image/jpeg',
          sizeBytes: size,
        ));
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'camera'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'camera'));
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final shots = await _imagePicker.pickMultiImage(
        maxWidth: 1800,
        imageQuality: 82,
      );
      if (!mounted) return;
      if (shots.isEmpty) return;
      final added = <_SelectedFile>[];
      for (final shot in shots) {
        final size = await File(shot.path).length();
        if (!mounted) return;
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
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'gallery'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'gallery'));
    }
  }

  Future<void> _pickPdfs() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: true,
      );
      if (!mounted) return;
      if (res == null || res.files.isEmpty) return;
      final added = <_SelectedFile>[];
      for (final f in res.files) {
        if (f.path == null) continue;
        final size = f.size > 0 ? f.size : await File(f.path!).length();
        if (!mounted) return;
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
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'pdf'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = friendlyPickerError(e, source: 'pdf'));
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
    final theme = Theme.of(context);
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
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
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
              isExpanded: true,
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
              runSpacing: 6,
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
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            const MedicalDisclaimerBanner(compact: true),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _startUpload,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_upload_outlined),
                  const SizedBox(width: 8),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _files.isEmpty
                            ? 'Start Upload & AI Analysis'
                            : 'Upload ${_files.length} File(s)',
                        maxLines: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
