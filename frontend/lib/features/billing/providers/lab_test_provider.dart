import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/features/billing/data/models/lab_test.dart';
import 'package:frontend/features/billing/data/services/lab_test_service.dart';

final labTestServiceProvider = Provider<LabTestService>((ref) {
  return LabTestService();
});

final labTestsProvider = FutureProvider<List<LabTest>>((ref) async {
  final service = ref.read(labTestServiceProvider);

  return service.getTests();
});
