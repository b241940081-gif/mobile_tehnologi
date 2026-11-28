import 'package:cloud_firestore/cloud_firestore.dart';

class OrderModel {
  final String id;
  final String customerId;
  final String? providerId;
  final String serviceId;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String? arrivalTime;
  final String status;
  final int? rating;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.id,
    required this.customerId,
    this.providerId,
    required this.serviceId,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.arrivalTime,
    this.status = 'pending',
    this.rating,
    this.createdAt,
    this.updatedAt,
  });

  factory OrderModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;

    return OrderModel(
      id: doc.id,
      customerId: data['customerId'] as String,
      providerId: data['providerId'] as String?,
      serviceId: data['serviceId'] as String,
      date: (data['date'] as Timestamp).toDate(),
      startTime: data['startTime'] as String,
      endTime: data['endTime'] as String,
      arrivalTime: data['arrivalTime'] as String?,
      status: data['status'] as String,
      rating: data['rating'] as int?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'customerId': customerId,
      'providerId': providerId,
      'serviceId': serviceId,
      'date': Timestamp.fromDate(date),
      'startTime': startTime,
      'endTime': endTime,
      'arrivalTime': arrivalTime,
      'status': status,
      'rating': rating,
      'createdAt': createdAt == null
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(createdAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  bool get isPending => status == 'pending';

  bool get isAccepted => status == 'accepted';

  bool get isInProgress => status == 'in_progress';

  bool get isCompleted => status == 'completed';

  bool get isCancelled => status == 'cancelled';

  bool get canCancel => isPending || isAccepted;

  bool get canRate => isCompleted && rating == null;
}
