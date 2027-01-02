import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../shared/messages_screen.dart';

class DoctorSummary {
  final String id;
  final String name;
  final String specialization;
  final String hospitalClinic;
  final int? experienceYears;
  final double? consultationFee;
  final double? rating;
  final bool isVerified;

  const DoctorSummary({
    required this.id,
    required this.name,
    required this.specialization,
    this.hospitalClinic = '',
    this.experienceYears,
    this.consultationFee,
    this.rating,
    this.isVerified = false,
  });

  factory DoctorSummary.fromJson(Map<String, dynamic> json) {
    final profile = json['profiles'] is Map<String, dynamic>
        ? json['profiles'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return DoctorSummary(
      id: (json['id'] ?? '').toString(),
      name: (profile['full_name'] ?? 'Doctor').toString(),
      specialization: (json['specialization'] ?? 'General Medicine').toString(),
      hospitalClinic: (json['hospital_clinic'] ?? '').toString(),
      experienceYears: json['experience_years'] is num
          ? (json['experience_years'] as num).toInt()
          : null,
      consultationFee: json['consultation_fee'] is num
          ? (json['consultation_fee'] as num).toDouble()
          : null,
      rating: json['rating'] is num ? (json['rating'] as num).toDouble() : null,
      isVerified: json['is_verified'] == true,
    );
  }
}

/// Doctors tab with 2 clean inner sub-tabs:
/// 1. Find Doctors (verified search + appointment booking + report sharing)
/// 2. Messages (realtime patient <-> doctor chat)
class DoctorsTab extends StatelessWidget {
  final String? userId;
  final String userRole;

  const DoctorsTab({
    super.key,
    required this.userId,
    required this.userRole,
  });

  @override
  Widget build(BuildContext context) {
    if (userRole == 'doctor') {
      return MessagesView(userId: userId, userRole: userRole);
    }

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.search_rounded), text: 'Find Doctors'),
              Tab(icon: Icon(Icons.chat_bubble_outline_rounded), text: 'Messages'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _DoctorDirectoryView(userId: userId),
                MessagesView(userId: userId, userRole: userRole),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorDirectoryView extends StatefulWidget {
  final String? userId;

  const _DoctorDirectoryView({required this.userId});

  @override
  State<_DoctorDirectoryView> createState() => _DoctorDirectoryViewState();
}

class _DoctorDirectoryViewState extends State<_DoctorDirectoryView> {
  bool _loading = false;
  String _search = '';
  List<DoctorSummary> _doctors = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDoctors();
  }

  Future<void> _loadDoctors() async {
    if (widget.userId == null || widget.userId!.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final rows = await Supabase.instance.client
          .from('doctors')
          .select(
            'id, specialization, hospital_clinic, experience_years, consultation_fee, rating, is_verified, profiles(full_name)',
          )
          .eq('is_verified', true)
          .order('rating', ascending: false);

      final parsed = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(DoctorSummary.fromJson)
          .toList();

      if (!mounted) return;
      setState(() => _doctors = parsed);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not load doctors. Pull to retry.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<DoctorSummary> get _filtered {
    final q = _search.trim().toLowerCase();
    if (q.isEmpty) return _doctors;
    return _doctors.where((d) {
      return d.name.toLowerCase().contains(q) ||
          d.specialization.toLowerCase().contains(q) ||
          d.hospitalClinic.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _openBookingSheet(DoctorSummary doctor) async {
    final patientId = widget.userId;
    if (patientId == null) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _BookAppointmentSheet(
        patientId: patientId,
        doctor: doctor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;

    return RefreshIndicator(
      onRefresh: _loadDoctors,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search doctor, specialty, or clinic…',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => setState(() => _search = v),
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (widget.userId == null)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('Sign in to browse verified doctors and book appointments.'),
              ),
            )
          else if (_loading && _doctors.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (filtered.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No verified doctors found right now.'),
              ),
            )
          else
            for (final doctor in filtered)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            child: Text(
                              doctor.name.isNotEmpty ? doctor.name[0].toUpperCase() : 'D',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  doctor.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                ),
                                Text(
                                  doctor.specialization,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (doctor.rating != null)
                            Chip(
                              avatar: const Icon(Icons.star_rounded, size: 16),
                              label: Text(doctor.rating!.toStringAsFixed(1)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        [
                          if (doctor.hospitalClinic.isNotEmpty) doctor.hospitalClinic,
                          if (doctor.experienceYears != null) '${doctor.experienceYears} yrs exp',
                          if (doctor.consultationFee != null) '₹${doctor.consultationFee!.toStringAsFixed(0)}',
                        ].join(' • '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: () => _openBookingSheet(doctor),
                          icon: const Icon(Icons.event_available_rounded, size: 18),
                          label: const Text('Book Visit'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _BookAppointmentSheet extends StatefulWidget {
  final String patientId;
  final DoctorSummary doctor;

  const _BookAppointmentSheet({
    required this.patientId,
    required this.doctor,
  });

  @override
  State<_BookAppointmentSheet> createState() => _BookAppointmentSheetState();
}

class _BookAppointmentSheetState extends State<_BookAppointmentSheet> {
  final _reasonController = TextEditingController();
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 10, minute: 0);
  bool _submitting = false;
  List<Map<String, dynamic>> _myReports = const [];
  final Set<String> _sharedReportIds = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    try {
      final rows = await Supabase.instance.client
          .from('reports')
          .select('id, title')
          .eq('patient_id', widget.patientId)
          .order('created_at', ascending: false)
          .limit(10);
      if (mounted) {
        setState(() {
          _myReports = (rows as List<dynamic>).whereType<Map<String, dynamic>>().toList();
        });
      }
    } catch (_) {
      // Optional sharing list; ignore silently
    }
  }

  Future<void> _submit() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Please enter a short reason for your visit.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final dt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      await Supabase.instance.client.from('appointments').insert({
        'patient_id': widget.patientId,
        'doctor_id': widget.doctor.id,
        'appointment_date': dt.toUtc().toIso8601String(),
        'reason': reason,
        'status': 'pending',
        'reports_shared': _sharedReportIds.toList(),
      });

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appointment requested with ${widget.doctor.name}!')),
      );
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not book appointment. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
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
              'Book with ${widget.doctor.name}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                        maxLines: 1,
                      ),
                    ),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _selectedDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 90)),
                      );
                      if (picked != null) setState(() => _selectedDate = picked);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.access_time, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _selectedTime.format(context),
                        maxLines: 1,
                      ),
                    ),
                    onPressed: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: _selectedTime,
                      );
                      if (picked != null) setState(() => _selectedTime = picked);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Reason for visit',
                border: OutlineInputBorder(),
              ),
            ),
            if (_myReports.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Share Reports (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
              for (final r in _myReports)
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: _sharedReportIds.contains(r['id'].toString()),
                  title: Text((r['title'] ?? 'Report').toString()),
                  onChanged: (checked) {
                    final id = r['id'].toString();
                    setState(() {
                      if (checked == true) {
                        _sharedReportIds.add(id);
                      } else {
                        _sharedReportIds.remove(id);
                      }
                    });
                  },
                ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Confirm Appointment'),
            ),
          ],
        ),
      ),
    );
  }
}
