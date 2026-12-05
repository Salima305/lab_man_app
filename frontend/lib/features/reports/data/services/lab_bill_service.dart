import '../../../../core/network/api_client.dart';
import '../models/lab_bill.dart';

class LabBillService {
  Future<List<LabBill>> getBills({int page = 1, int limit = 10}) async {
    final response = await ApiClient.dio.get(
      '/bills',
      queryParameters: {'page': page, 'limit': limit},
    );

    final responseData = response.data as Map<String, dynamic>;
    final billsData = responseData['data'] as List<dynamic>;

    return billsData
        .map((bill) => LabBill.fromJson(bill as Map<String, dynamic>))
        .toList();
  }
}
