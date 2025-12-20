class Transaction {
  final String transactionId;
  final String planId;
  final double amount;
  final String paymentMethod;
  final String status; // pending, completed, failed, refunded
  final DateTime purchaseDate;
  final String? invoiceUrl;

  Transaction({
    required this.transactionId,
    required this.planId,
    required this.amount,
    required this.paymentMethod,
    required this.status,
    required this.purchaseDate,
    this.invoiceUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'transactionId': transactionId,
      'planId': planId,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'status': status,
      'purchaseDate': purchaseDate.toIso8601String(),
      'invoiceUrl': invoiceUrl,
    };
  }

  factory Transaction.fromMap(String txnId, Map<String, dynamic> map) {
    return Transaction(
      transactionId: map['transactionId'] ?? txnId,
      planId: map['planId'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      paymentMethod: map['paymentMethod'] ?? '',
      status: map['status'] ?? 'pending',
      purchaseDate: map['purchaseDate'] != null
          ? DateTime.parse(map['purchaseDate'])
          : DateTime.now(),
      invoiceUrl: map['invoiceUrl'],
    );
  }
}

