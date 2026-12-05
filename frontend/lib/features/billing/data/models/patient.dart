class Patient {
  const Patient({
    required this.id,
    required this.patientId,
    required this.name,
    required this.age,
    required this.gender,
    required this.phone,
  });

  final String id;
  final String patientId;
  final String name;
  final int age;
  final String gender;
  final String phone;

  factory Patient.fromJson(Map<String, dynamic> json) {
    return Patient(
      id: json['id']?.toString() ?? '',
      patientId: json['patientId']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      age: (json['age'] as num?)?.toInt() ?? 0,
      gender: json['gender']?.toString() ?? 'other',
      phone: json['phone']?.toString() ?? '',
    );
  }
}
