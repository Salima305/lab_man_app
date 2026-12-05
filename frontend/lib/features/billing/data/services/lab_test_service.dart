import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/billing/data/models/lab_test.dart';

class LabTestService {
  Future<List<LabTest>> getTests() async {
    final response = await ApiClient.dio.get('/tests');

    final responseData = response.data as Map<String, dynamic>;
    final testsJson = responseData['data'] as List<dynamic>;

    return testsJson
        .map((item) => LabTest.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> createTest({
    required String code,
    required String name,
    required String category,
    required double price,
    required List<Map<String, dynamic>> parameters,
  }) async {
    await ApiClient.dio.post(
      '/admin/tests',
      data: {
        'code': code.trim(),
        'name': name.trim(),
        'category': category.trim(),
        'price': price,
        'parameters': parameters,
      },
    );
  }

  Future<void> updateTest({
    required String id,
    required String code,
    required String name,
    required String category,
    required double price,
    required List<Map<String, dynamic>> parameters,
  }) async {
    await ApiClient.dio.put(
      '/admin/tests/$id',
      data: {
        'code': code.trim(),
        'name': name.trim(),
        'category': category.trim(),
        'price': price,
        'parameters': parameters,
      },
    );
  }

  Future<void> deleteTest(String id) async {
    await ApiClient.dio.delete('/admin/tests/$id');
  }
}
