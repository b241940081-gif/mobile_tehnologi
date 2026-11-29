enum UrgentOfferStatus { waiting, accepted, rejected, expired, cancelled }

class UrgentOffer {
  final String id;
  final String orderId;
  final String customerId;
  final String providerId;
  final String serviceId;
  final double distanceKm;
  final int totalPrice;
  final DateTime createdAt;
  final DateTime expiresAt;
  final UrgentOfferStatus status;

  const UrgentOffer({
    required this.id,
    required this.orderId,
    required this.customerId,
    required this.providerId,
    required this.serviceId,
    required this.distanceKm,
    required this.totalPrice,
    required this.createdAt,
    required this.expiresAt,
    this.status = UrgentOfferStatus.waiting,
  });

  bool get isExpired => !DateTime.now().isBefore(expiresAt);

  bool get canAccept => status == UrgentOfferStatus.waiting && !isExpired;

  int get remainingSeconds {
    final milliseconds = expiresAt.difference(DateTime.now()).inMilliseconds;

    return milliseconds <= 0 ? 0 : (milliseconds / 1000).ceil();
  }
}
