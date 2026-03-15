class ContactModel {
  final String id;
  final String displayName;
  final String phoneNumber;
  final String? email;
  final bool isFromDevice;

  ContactModel({
    required this.id,
    required this.displayName,
    required this.phoneNumber,
    this.email,
    this.isFromDevice = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'phoneNumber': phoneNumber,
        'email': email,
        'isFromDevice': isFromDevice,
      };

  factory ContactModel.fromJson(Map<String, dynamic> json) {
    return ContactModel(
      id: json['id'] ?? '',
      displayName: json['displayName'] ?? '',
      phoneNumber: json['phoneNumber'] ?? '',
      email: json['email'],
      isFromDevice: json['isFromDevice'] ?? true,
    );
  }

  ContactModel copyWith({
    String? id,
    String? displayName,
    String? phoneNumber,
    String? email,
    bool? isFromDevice,
  }) {
    return ContactModel(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      isFromDevice: isFromDevice ?? this.isFromDevice,
    );
  }
}
