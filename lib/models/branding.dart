class Branding {
  final String schoolName;
  final String? logoUrl;
  final int primaryColor; // Color value as int
  final int secondaryColor;
  final int accentColor;
  final int textColor;
  final String? pdfLogoUrl; // PDF-specific logo URL
  final String? pdfSchoolName; // PDF-specific school name

  Branding({
    required this.schoolName,
    this.logoUrl,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.textColor,
    this.pdfLogoUrl,
    this.pdfSchoolName,
  });

  Map<String, dynamic> toMap() {
    return {
      'schoolName': schoolName,
      'logoUrl': logoUrl,
      'primaryColor': primaryColor,
      'secondaryColor': secondaryColor,
      'accentColor': accentColor,
      'textColor': textColor,
      'pdfLogoUrl': pdfLogoUrl,
      'pdfSchoolName': pdfSchoolName,
    };
  }

  factory Branding.fromMap(Map<String, dynamic> map) {
    return Branding(
      schoolName: map['schoolName'] ?? '',
      logoUrl: map['logoUrl'],
      primaryColor: map['primaryColor'] ?? 0xFF1976D2, // Default blue
      secondaryColor: map['secondaryColor'] ?? 0xFF0D47A1, // Default dark blue
      accentColor: map['accentColor'] ?? 0xFF42A5F5, // Default light blue
      textColor: map['textColor'] ?? 0xFF212121, // Default dark gray
      pdfLogoUrl: map['pdfLogoUrl'],
      pdfSchoolName: map['pdfSchoolName'],
    );
  }
}
