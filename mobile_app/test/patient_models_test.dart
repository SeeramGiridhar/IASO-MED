import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/features/patient/patient_models.dart';

void main() {
  test('MedicalReport.fromJson parses markers, findings, recommendations, and severity', () {
    final json = <String, dynamic>{
      'id': 'rep-001',
      'title': 'CBC Blood Test',
      'category': 'Lab Report',
      'hospital_clinic': 'Apollo Diagnostics',
      'report_date': '2026-12-30',
      'status': 'normal',
      'ai_analysis': {
        'summary': 'Hemoglobin is slightly low.',
        'severity': 'warning',
        'keyFindings': ['Low hemoglobin'],
        'recommendations': ['Consult a physician'],
        'markers': [
          {
            'name': 'Hemoglobin',
            'value': '11.2',
            'unit': 'g/dL',
            'range': '13.0-17.0',
            'status': 'warning',
          }
        ],
      },
    };

    final report = MedicalReport.fromJson(json);
    expect(report.id, 'rep-001');
    expect(report.status, 'warning');
    expect(report.summary, 'Hemoglobin is slightly low.');
    expect(report.markers.length, 1);
    expect(report.markers.first.name, 'Hemoglobin');
    expect(report.keyFindings, ['Low hemoglobin']);
    expect(report.recommendations, ['Consult a physician']);
  });
}
