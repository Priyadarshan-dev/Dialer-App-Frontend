import 'package:hive_flutter/hive_flutter.dart';

class QueuedCallModel {
  String id;

  String clientNumber;
  DateTime createdAt;
  int retryCount;
  String status; // pending, retrying, failed

  QueuedCallModel({
    required this.id,
    required this.clientNumber,
    required this.createdAt,
    this.retryCount = 0,
    this.status = 'pending',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'clientNumber': clientNumber,
        'createdAt': createdAt.toIso8601String(),
        'retryCount': retryCount,
        'status': status,
      };

  factory QueuedCallModel.fromJson(Map<String, dynamic> json) {
    return QueuedCallModel(
      id: json['id'] ?? '',
      clientNumber: json['clientNumber'] ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt']) ?? DateTime.now()
          : DateTime.now(),
      retryCount: json['retryCount'] ?? 0,
      status: json['status'] ?? 'pending',
    );
  }

  QueuedCallModel copyWith({
    String? id,
    String? salesNumber,
    String? clientNumber,
    DateTime? createdAt,
    int? retryCount,
    String? status,
  }) {
    return QueuedCallModel(
      id: id ?? this.id,
      clientNumber: clientNumber ?? this.clientNumber,
      createdAt: createdAt ?? this.createdAt,
      retryCount: retryCount ?? this.retryCount,
      status: status ?? this.status,
    );
  }
}

class QueuedCallModelAdapter extends TypeAdapter<QueuedCallModel> {
  @override
  final int typeId = 1;

  @override
  QueuedCallModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return QueuedCallModel(
      id: fields[0] as String,
      clientNumber: fields[2] as String,
      createdAt: fields[3] as DateTime,
      retryCount: fields[4] as int,
      status: fields[5] as String,
    );
  }

  @override
  void write(BinaryWriter writer, QueuedCallModel obj) {
    writer.writeByte(6);
    writer.writeByte(0);
    writer.write(obj.id);

    writer.writeByte(2);
    writer.write(obj.clientNumber);
    writer.writeByte(3);
    writer.write(obj.createdAt);
    writer.writeByte(4);
    writer.write(obj.retryCount);
    writer.writeByte(5);
    writer.write(obj.status);
  }
}
