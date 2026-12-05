import 'package:frontend/core/network/api_client.dart';
import 'package:frontend/features/billing/data/models/patient.dart';

class PatientService {
  Future<List<Patient>> searchByPhone(String phone) async {
    final normalizedPhone = phone.trim();

    if (normalizedPhone.isEmpty) {
      return const [];
    }

    final response = await ApiClient.dio.get(
      '/patients/search',
      queryParameters: {'phone': normalizedPhone, 'page': 1, 'limit': 10},
    );

    final responseData = response.data as Map<String, dynamic>;
    final patientsJson = responseData['data'];

    if (patientsJson is! List) {
      return const [];
    }

    return patientsJson
        .whereType<Map<String, dynamic>>()
        .map(Patient.fromJson)
        .toList();
  }
}
