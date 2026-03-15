import 'package:hive_flutter/hive_flutter.dart';

class CallHistoryModel {
  String id;
  String? callSid;
  String phoneNumber;
  String? contactName;
  int duration; // seconds
  String status; // completed, missed, incoming
  DateTime timestamp;
  String? notes;
  String? callStartTime;
  String? callEndTime;

  CallHistoryModel({
    required this.id,
    this.callSid,
    required this.phoneNumber,
    this.contactName,
    this.duration = 0,
    required this.status,
    required this.timestamp,
    this.notes,
    this.callStartTime,
    this.callEndTime,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'callSid': callSid,
        'phoneNumber': phoneNumber,
        'contactName': contactName,
        'duration': duration,
        'status': status,
        'timestamp': timestamp.toIso8601String(),
        'notes': notes,
        'callStartTime': callStartTime,
        'callEndTime': callEndTime,
      };

  factory CallHistoryModel.fromJson(Map<String, dynamic> json) {
    return CallHistoryModel(
      id: json['id'] ?? '',
      callSid: json['callSid'],
      phoneNumber: json['phoneNumber'] ?? '',
      contactName: json['contactName'],
      duration: json['duration'] ?? 0,
      status: json['status'] ?? 'unknown',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      notes: json['notes'],
      callStartTime: json['callStartTime'],
      callEndTime: json['callEndTime'],
    );
  }

  factory CallHistoryModel.fromWebSocketEvent(Map<String, dynamic> event) {
    return CallHistoryModel(
      id: event['callSid']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      callSid: event['callSid']?.toString(),
      phoneNumber: event['phoneNumber']?.toString() ?? '',
      contactName: event['contactName'],
      duration: (event['duration'] as num?)?.toInt() ?? 0,
      status: event['status'] ?? 'completed',
      timestamp: DateTime.now(),
      callStartTime: event['callStartTime']?.toString(),
      callEndTime: event['callEndTime']?.toString(),
    );
  }

  String get formattedDuration {
    final m = duration ~/ 60;
    final s = duration % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class CallHistoryModelAdapter extends TypeAdapter<CallHistoryModel> {
  @override
  final int typeId = 0;

  @override
  CallHistoryModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CallHistoryModel(
      id: fields[0] as String,
      callSid: fields[1] as String?,
      phoneNumber: fields[2] as String,
      contactName: fields[3] as String?,
      duration: fields[4] as int,
      status: fields[5] as String,
      timestamp: fields[6] as DateTime,
      notes: fields[7] as String?,
      callStartTime: fields[8] as String?,
      callEndTime: fields[9] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, CallHistoryModel obj) {
    writer.writeByte(10);
    writer.writeByte(0);
    writer.write(obj.id);
    writer.writeByte(1);
    writer.write(obj.callSid);
    writer.writeByte(2);
    writer.write(obj.phoneNumber);
    writer.writeByte(3);
    writer.write(obj.contactName);
    writer.writeByte(4);
    writer.write(obj.duration);
    writer.writeByte(5);
    writer.write(obj.status);
    writer.writeByte(6);
    writer.write(obj.timestamp);
    writer.writeByte(7);
    writer.write(obj.notes);
    writer.writeByte(8);
    writer.write(obj.callStartTime);
    writer.writeByte(9);
    writer.write(obj.callEndTime);
  }
}
