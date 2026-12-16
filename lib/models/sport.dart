class Sport {
  const Sport({required this.id, required this.name});

  factory Sport.fromJson(Map<String, dynamic> json) =>
      Sport(id: json['id'] as String, name: json['name'] as String);

  final String id;
  final String name;
}
