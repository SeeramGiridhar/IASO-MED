import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/features/patient/doctors_tab.dart';

void main() {
  test('DoctorSummary.fromJson parses verified doctor and nested profile name', () {
    final json = <String, dynamic>{
      'id': 'doc-001',
      'specialization': 'Cardiology',
      'hospital_clinic': 'Care Hospital',
      'experience_years': 12,
      'consultation_fee': 800,
      'rating': 4.8,
      'is_verified': true,
      'profiles': {'full_name': 'Dr. Sarah Jenkins'},
    };

    final doctor = DoctorSummary.fromJson(json);
    expect(doctor.id, 'doc-001');
    expect(doctor.name, 'Dr. Sarah Jenkins');
    expect(doctor.specialization, 'Cardiology');
    expect(doctor.experienceYears, 12);
    expect(doctor.consultationFee, 800.0);
    expect(doctor.rating, 4.8);
    expect(doctor.isVerified, isTrue);
  });
}
