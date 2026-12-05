import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/lab_bill.dart';
import '../data/services/lab_bill_service.dart';

final labBillServiceProvider = Provider<LabBillService>((ref) {
  return LabBillService();
});

final labBillsProvider = FutureProvider<List<LabBill>>((ref) async {
  final service = ref.watch(labBillServiceProvider);
  return service.getBills();
});
