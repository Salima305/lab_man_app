class LabTest {
  final String id;
  final String code;
  final String name;
  final String category;
  final double price;
  final List<TestParameter> parameters;

  const LabTest({
    required this.id,
    required this.code,
    required this.name,
    required this.category,
    required this.price,
    required this.parameters,
  });

  factory LabTest.fromJson(Map<String, dynamic> json) {
    return LabTest(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      category: json['category'] as String,
      price: (json['price'] as num).toDouble(),
      parameters: ((json['parameters'] as List<dynamic>?) ?? const [])
          .map((item) => TestParameter.fromJson(item as Map<String, dynamic>))
          .toList(),
    );
  }
}

class TestParameter {
  final String name;
  final String unit;
  final double minNormal;
  final double maxNormal;

  const TestParameter({
    required this.name,
    required this.unit,
    required this.minNormal,
    required this.maxNormal,
  });

  factory TestParameter.fromJson(Map<String, dynamic> json) {
    return TestParameter(
      name: json['name'] as String,
      unit: json['unit'] as String,
      minNormal: (json['minNormal'] as num).toDouble(),
      maxNormal: (json['maxNormal'] as num).toDouble(),
    );
  }
}
