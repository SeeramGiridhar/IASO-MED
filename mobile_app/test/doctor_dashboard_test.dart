import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/features/doctor/doctor_home_tab.dart';

void main() {
  test('allowedDoctorActions returns correct transitions for each status', () {
    expect(allowedDoctorActions('pending'), ['confirmed', 'cancelled']);
    expect(allowedDoctorActions('confirmed'), ['completed', 'cancelled']);
    expect(allowedDoctorActions('completed'), isEmpty);
    expect(allowedDoctorActions('cancelled'), isEmpty);
  });

  test('actionLabel maps statuses to readable buttons', () {
    expect(actionLabel('confirmed'), 'Accept');
    expect(actionLabel('completed'), 'Complete');
    expect(actionLabel('cancelled'), 'Cancel');
  });
}
