class ContactDetails {
  final String? phone;
  final String? address;
  final String? city;
  final String? state;
  final String? zipCode;
  final String? country;

  ContactDetails({
    this.phone,
    this.address,
    this.city,
    this.state,
    this.zipCode,
    this.country,
  });

  Map<String, dynamic> toMap() {
    return {
      'phone': phone,
      'address': address,
      'city': city,
      'state': state,
      'zipCode': zipCode,
      'country': country,
    };
  }

  factory ContactDetails.fromMap(Map<String, dynamic> map) {
    return ContactDetails(
      phone: map['phone'],
      address: map['address'],
      city: map['city'],
      state: map['state'],
      zipCode: map['zipCode'],
      country: map['country'],
    );
  }
}

