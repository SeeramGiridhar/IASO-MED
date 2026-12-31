/// Shared Patient models matching Supabase `public.reports` and `/api/analyze` JSON.
class ReportMarker {
  final String name;
  final String value;
  final String unit;
  final String range;
  final String status; // 'normal' | 'warning' | 'critical'

  const ReportMarker({
    required this.name,
    required this.value,
    this.unit = '',
    this.range = '',
    this.status = 'normal',
  });

  factory ReportMarker.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] ?? 'normal').toString().toLowerCase();
    final status = (rawStatus == 'warning' || rawStatus == 'critical')
        ? rawStatus
        : 'normal';
    return ReportMarker(
      name: (json['name'] ?? 'Biomarker').toString(),
      value: (json['value'] ?? '').toString(),
      unit: (json['unit'] ?? '').toString(),
      range: (json['range'] ?? '').toString(),
      status: status,
    );
  }
}

class MedicalReport {
  final String id;
  final String title;
  final String category;
  final String hospitalClinic;
  final String status; // 'normal' | 'warning' | 'critical' | 'pending'
  final String reportDate;
  final String summary;
  final List<String> keyFindings;
  final List<String> recommendations;
  final List<ReportMarker> markers;

  const MedicalReport({
    required this.id,
    required this.title,
    this.category = 'General',
    this.hospitalClinic = '',
    this.status = 'pending',
    this.reportDate = '',
    this.summary = '',
    this.keyFindings = const [],
    this.recommendations = const [],
    this.markers = const [],
  });

  factory MedicalReport.fromJson(Map<String, dynamic> json) {
    final analysis = json['ai_analysis'] is Map<String, dynamic>
        ? json['ai_analysis'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawFindings = analysis['keyFindings'];
    final rawRecs = analysis['recommendations'];
    final rawMarkers = analysis['markers'];

    final severity = (analysis['severity'] ?? json['status'] ?? 'pending')
        .toString()
        .toLowerCase();

    return MedicalReport(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Medical Report').toString(),
      category: (json['category'] ?? json['report_type'] ?? 'General').toString(),
      hospitalClinic: (json['hospital_clinic'] ?? '').toString(),
      status: severity,
      reportDate: (json['report_date'] ?? json['created_at'] ?? '').toString().split('T').first,
      summary: (analysis['summary'] ?? json['ai_summary'] ?? '').toString(),
      keyFindings: rawFindings is List
          ? rawFindings.map((e) => e.toString()).toList()
          : const [],
      recommendations: rawRecs is List
          ? rawRecs.map((e) => e.toString()).toList()
          : const [],
      markers: rawMarkers is List
          ? rawMarkers
              .whereType<Map<String, dynamic>>()
              .map(ReportMarker.fromJson)
              .toList()
          : const [],
    );
  }
}

/// Supported AI languages matching `/api/analyze` and `/api/chat`.
const Map<String, String> kSupportedLanguages = {
  'en': 'English',
  'te-en': 'Teluglish',
  'te': 'తెలుగు',
  'hi': 'हिन्दी',
};
