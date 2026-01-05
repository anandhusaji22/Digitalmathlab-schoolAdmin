import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../models/teacher.dart';
import '../models/permissions.dart';
import '../models/class_model.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/loading_widget.dart';

class AddEditTeacherPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final Teacher? teacher;

  const AddEditTeacherPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    this.teacher,
  });

  @override
  State<AddEditTeacherPage> createState() => _AddEditTeacherPageState();
}

class _AddEditTeacherPageState extends State<AddEditTeacherPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _assignedClassController = TextEditingController();
  final _subjectController = TextEditingController();

  List<String> _subjects = [];
  List<String>? _selectedTeachingClassIds;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String _selectedCountryCode = '+91'; // Default to India
  String? _selectedState;
  String? _selectedDistrict;

  // Getter to ensure we always have a valid list
  List<String> get selectedTeachingClassIds {
    return _selectedTeachingClassIds ?? <String>[];
  }

  // Country codes with names
  static const Map<String, String> _countryCodes = {
    '+1': 'USA/Canada',
    '+44': 'United Kingdom',
    '+91': 'India',
    '+61': 'Australia',
    '+27': 'South Africa',
    '+971': 'UAE',
    '+966': 'Saudi Arabia',
    '+65': 'Singapore',
    '+60': 'Malaysia',
    '+62': 'Indonesia',
    '+84': 'Vietnam',
    '+86': 'China',
    '+81': 'Japan',
    '+82': 'South Korea',
    '+33': 'France',
    '+49': 'Germany',
    '+39': 'Italy',
    '+34': 'Spain',
    '+31': 'Netherlands',
    '+32': 'Belgium',
    '+41': 'Switzerland',
    '+46': 'Sweden',
    '+47': 'Norway',
    '+45': 'Denmark',
    '+358': 'Finland',
    '+351': 'Portugal',
    '+353': 'Ireland',
    '+30': 'Greece',
    '+48': 'Poland',
    '+420': 'Czech Republic',
    '+36': 'Hungary',
    '+40': 'Romania',
    '+7': 'Russia/Kazakhstan',
    '+90': 'Turkey',
    '+20': 'Egypt',
    '+234': 'Nigeria',
    '+254': 'Kenya',
    '+52': 'Mexico',
    '+55': 'Brazil',
    '+54': 'Argentina',
    '+56': 'Chile',
    '+57': 'Colombia',
    '+51': 'Peru',
    '+64': 'New Zealand',
  };

  // States/Provinces mapped by country code
  static const Map<String, List<String>> _statesByCountry = {
    '+91': [ // India
      'Andhra Pradesh',
      'Arunachal Pradesh',
      'Assam',
      'Bihar',
      'Chhattisgarh',
      'Goa',
      'Gujarat',
      'Haryana',
      'Himachal Pradesh',
      'Jharkhand',
      'Karnataka',
      'Kerala',
      'Madhya Pradesh',
      'Maharashtra',
      'Manipur',
      'Meghalaya',
      'Mizoram',
      'Nagaland',
      'Odisha',
      'Punjab',
      'Rajasthan',
      'Sikkim',
      'Tamil Nadu',
      'Telangana',
      'Tripura',
      'Uttar Pradesh',
      'Uttarakhand',
      'West Bengal',
      'Andaman and Nicobar Islands',
      'Chandigarh',
      'Dadra and Nagar Haveli and Daman and Diu',
      'Delhi',
      'Jammu and Kashmir',
      'Ladakh',
      'Lakshadweep',
      'Puducherry',
    ],
    '+1': [ // USA/Canada
      // USA States
      'Alabama',
      'Alaska',
      'Arizona',
      'Arkansas',
      'California',
      'Colorado',
      'Connecticut',
      'Delaware',
      'Florida',
      'Georgia',
      'Hawaii',
      'Idaho',
      'Illinois',
      'Indiana',
      'Iowa',
      'Kansas',
      'Kentucky',
      'Louisiana',
      'Maine',
      'Maryland',
      'Massachusetts',
      'Michigan',
      'Minnesota',
      'Mississippi',
      'Missouri',
      'Montana',
      'Nebraska',
      'Nevada',
      'New Hampshire',
      'New Jersey',
      'New Mexico',
      'New York',
      'North Carolina',
      'North Dakota',
      'Ohio',
      'Oklahoma',
      'Oregon',
      'Pennsylvania',
      'Rhode Island',
      'South Carolina',
      'South Dakota',
      'Tennessee',
      'Texas',
      'Utah',
      'Vermont',
      'Virginia',
      'Washington',
      'West Virginia',
      'Wisconsin',
      'Wyoming',
      // Canada Provinces
      'Alberta',
      'British Columbia',
      'Manitoba',
      'New Brunswick',
      'Newfoundland and Labrador',
      'Northwest Territories',
      'Nova Scotia',
      'Nunavut',
      'Ontario',
      'Prince Edward Island',
      'Quebec',
      'Saskatchewan',
      'Yukon',
    ],
    '+61': [ // Australia
      'Australian Capital Territory',
      'New South Wales',
      'Northern Territory',
      'Queensland',
      'South Australia',
      'Tasmania',
      'Victoria',
      'Western Australia',
    ],
    '+44': [ // United Kingdom
      'England',
      'Scotland',
      'Wales',
      'Northern Ireland',
    ],
    '+971': [ // UAE
      'Abu Dhabi',
      'Ajman',
      'Dubai',
      'Fujairah',
      'Ras Al Khaimah',
      'Sharjah',
      'Umm Al Quwain',
    ],
    '+966': [ // Saudi Arabia
      'Al Bahah',
      'Al Jawf',
      'Al Madinah',
      'Al Qassim',
      'Al Riyadh',
      'Eastern Province',
      'Hail',
      'Jazan',
      'Makkah',
      'Najran',
      'Northern Borders',
      'Tabuk',
    ],
    '+65': [ // Singapore
      'Central Region',
      'East Region',
      'North Region',
      'North-East Region',
      'West Region',
    ],
    '+60': [ // Malaysia
      'Johor',
      'Kedah',
      'Kelantan',
      'Kuala Lumpur',
      'Labuan',
      'Malacca',
      'Negeri Sembilan',
      'Pahang',
      'Penang',
      'Perak',
      'Perlis',
      'Putrajaya',
      'Sabah',
      'Sarawak',
      'Selangor',
      'Terengganu',
    ],
    '+62': [ // Indonesia
      'Aceh',
      'Bali',
      'Banten',
      'Bengkulu',
      'Central Java',
      'Central Kalimantan',
      'Central Sulawesi',
      'East Java',
      'East Kalimantan',
      'East Nusa Tenggara',
      'Gorontalo',
      'Jakarta',
      'Jambi',
      'Lampung',
      'Maluku',
      'North Kalimantan',
      'North Maluku',
      'North Sulawesi',
      'North Sumatra',
      'Papua',
      'Riau',
      'Riau Islands',
      'South Kalimantan',
      'South Sulawesi',
      'South Sumatra',
      'Southeast Sulawesi',
      'West Java',
      'West Kalimantan',
      'West Nusa Tenggara',
      'West Papua',
      'West Sulawesi',
      'West Sumatra',
      'Yogyakarta',
    ],
    '+84': [ // Vietnam
      'An Giang',
      'Ba Ria-Vung Tau',
      'Bac Lieu',
      'Bac Giang',
      'Bac Kan',
      'Bac Ninh',
      'Ben Tre',
      'Binh Dinh',
      'Binh Duong',
      'Binh Phuoc',
      'Binh Thuan',
      'Ca Mau',
      'Can Tho',
      'Cao Bang',
      'Da Nang',
      'Dak Lak',
      'Dak Nong',
      'Dien Bien',
      'Dong Nai',
      'Dong Thap',
      'Gia Lai',
      'Ha Giang',
      'Ha Nam',
      'Ha Noi',
      'Ha Tinh',
      'Hai Duong',
      'Hai Phong',
      'Hau Giang',
      'Hoa Binh',
      'Hung Yen',
      'Khanh Hoa',
      'Kien Giang',
      'Kon Tum',
      'Lai Chau',
      'Lam Dong',
      'Lang Son',
      'Lao Cai',
      'Long An',
      'Nam Dinh',
      'Nghe An',
      'Ninh Binh',
      'Ninh Thuan',
      'Phu Tho',
      'Phu Yen',
      'Quang Binh',
      'Quang Nam',
      'Quang Ngai',
      'Quang Ninh',
      'Quang Tri',
      'Soc Trang',
      'Son La',
      'Tay Ninh',
      'Thai Binh',
      'Thai Nguyen',
      'Thanh Hoa',
      'Thua Thien Hue',
      'Tien Giang',
      'Ho Chi Minh City',
      'Tra Vinh',
      'Tuyen Quang',
      'Vinh Long',
      'Vinh Phuc',
      'Yen Bai',
    ],
    '+86': [ // China
      'Anhui',
      'Beijing',
      'Chongqing',
      'Fujian',
      'Gansu',
      'Guangdong',
      'Guangxi',
      'Guizhou',
      'Hainan',
      'Hebei',
      'Heilongjiang',
      'Henan',
      'Hong Kong',
      'Hubei',
      'Hunan',
      'Inner Mongolia',
      'Jiangsu',
      'Jiangxi',
      'Jilin',
      'Liaoning',
      'Macau',
      'Ningxia',
      'Qinghai',
      'Shaanxi',
      'Shandong',
      'Shanghai',
      'Shanxi',
      'Sichuan',
      'Tianjin',
      'Tibet',
      'Xinjiang',
      'Yunnan',
      'Zhejiang',
    ],
    '+81': [ // Japan
      'Aichi',
      'Akita',
      'Aomori',
      'Chiba',
      'Ehime',
      'Fukui',
      'Fukuoka',
      'Fukushima',
      'Gifu',
      'Gunma',
      'Hiroshima',
      'Hokkaido',
      'Hyogo',
      'Ibaraki',
      'Ishikawa',
      'Iwate',
      'Kagawa',
      'Kagoshima',
      'Kanagawa',
      'Kochi',
      'Kumamoto',
      'Kyoto',
      'Mie',
      'Miyagi',
      'Miyazaki',
      'Nagano',
      'Nagasaki',
      'Nara',
      'Niigata',
      'Oita',
      'Okayama',
      'Okinawa',
      'Osaka',
      'Saga',
      'Saitama',
      'Shiga',
      'Shimane',
      'Shizuoka',
      'Tochigi',
      'Tokushima',
      'Tokyo',
      'Tottori',
      'Toyama',
      'Wakayama',
      'Yamagata',
      'Yamaguchi',
      'Yamanashi',
    ],
    '+82': [ // South Korea
      'Busan',
      'Chungbuk',
      'Chungnam',
      'Daegu',
      'Daejeon',
      'Gangwon',
      'Gwangju',
      'Gyeongbuk',
      'Gyeonggi',
      'Gyeongnam',
      'Incheon',
      'Jeju',
      'Jeonbuk',
      'Jeonnam',
      'Seoul',
      'Ulsan',
    ],
  };

  // Get states for selected country
  List<String> get _availableStates {
    return _statesByCountry[_selectedCountryCode] ?? ['Other'];
  }

  // Districts mapped by state name
  static const Map<String, List<String>> _districtsByState = {
    // Kerala
    'Kerala': [
      'Alappuzha',
      'Ernakulam',
      'Idukki',
      'Kannur',
      'Kasaragod',
      'Kollam',
      'Kottayam',
      'Kozhikode',
      'Malappuram',
      'Palakkad',
      'Pathanamthitta',
      'Thiruvananthapuram',
      'Thrissur',
      'Wayanad',
    ],
    // Tamil Nadu
    'Tamil Nadu': [
      'Ariyalur',
      'Chengalpattu',
      'Chennai',
      'Coimbatore',
      'Cuddalore',
      'Dharmapuri',
      'Dindigul',
      'Erode',
      'Kallakurichi',
      'Kanchipuram',
      'Kanyakumari',
      'Karur',
      'Krishnagiri',
      'Madurai',
      'Mayiladuthurai',
      'Nagapattinam',
      'Namakkal',
      'Nilgiris',
      'Perambalur',
      'Pudukkottai',
      'Ramanathapuram',
      'Ranipet',
      'Salem',
      'Sivaganga',
      'Tenkasi',
      'Thanjavur',
      'Theni',
      'Thoothukudi',
      'Tiruchirappalli',
      'Tirunelveli',
      'Tirupattur',
      'Tiruppur',
      'Tiruvallur',
      'Tiruvannamalai',
      'Tiruvarur',
      'Vellore',
      'Viluppuram',
      'Virudhunagar',
    ],
    // Karnataka
    'Karnataka': [
      'Bagalkot',
      'Ballari',
      'Belagavi',
      'Bengaluru Rural',
      'Bengaluru Urban',
      'Bidar',
      'Chamarajanagar',
      'Chikballapur',
      'Chikkamagaluru',
      'Chitradurga',
      'Dakshina Kannada',
      'Davangere',
      'Dharwad',
      'Gadag',
      'Hassan',
      'Haveri',
      'Kalaburagi',
      'Kodagu',
      'Kolar',
      'Koppal',
      'Mandya',
      'Mysuru',
      'Raichur',
      'Ramanagara',
      'Shivamogga',
      'Tumakuru',
      'Udupi',
      'Uttara Kannada',
      'Vijayapura',
      'Vijayanagara',
      'Yadgir',
    ],
    // Maharashtra
    'Maharashtra': [
      'Ahmednagar',
      'Akola',
      'Amravati',
      'Aurangabad',
      'Beed',
      'Bhandara',
      'Buldhana',
      'Chandrapur',
      'Dhule',
      'Gadchiroli',
      'Gondia',
      'Hingoli',
      'Jalgaon',
      'Jalna',
      'Kolhapur',
      'Latur',
      'Mumbai City',
      'Mumbai Suburban',
      'Nagpur',
      'Nanded',
      'Nandurbar',
      'Nashik',
      'Osmanabad',
      'Palghar',
      'Parbhani',
      'Pune',
      'Raigad',
      'Ratnagiri',
      'Sangli',
      'Satara',
      'Sindhudurg',
      'Solapur',
      'Thane',
      'Wardha',
      'Washim',
      'Yavatmal',
    ],
    // Andhra Pradesh
    'Andhra Pradesh': [
      'Anantapur',
      'Chittoor',
      'East Godavari',
      'Guntur',
      'Krishna',
      'Kurnool',
      'Nellore',
      'Prakasam',
      'Srikakulam',
      'Visakhapatnam',
      'Vizianagaram',
      'West Godavari',
      'YSR Kadapa',
    ],
    // Telangana
    'Telangana': [
      'Adilabad',
      'Bhadradri Kothagudem',
      'Hyderabad',
      'Jagtial',
      'Jangaon',
      'Jayashankar Bhupalpally',
      'Jogulamba Gadwal',
      'Kamareddy',
      'Karimnagar',
      'Khammam',
      'Komaram Bheem',
      'Mahabubabad',
      'Mahabubnagar',
      'Mancherial',
      'Medak',
      'Medchal–Malkajgiri',
      'Mulugu',
      'Nagarkurnool',
      'Nalgonda',
      'Narayanpet',
      'Nirmal',
      'Nizamabad',
      'Peddapalli',
      'Rajanna Sircilla',
      'Rangareddy',
      'Sangareddy',
      'Siddipet',
      'Suryapet',
      'Vikarabad',
      'Wanaparthy',
      'Warangal Urban',
      'Warangal Rural',
      'Yadadri Bhuvanagiri',
    ],
    // Gujarat
    'Gujarat': [
      'Ahmedabad',
      'Amreli',
      'Anand',
      'Aravalli',
      'Banaskantha',
      'Bharuch',
      'Bhavnagar',
      'Botad',
      'Chhota Udaipur',
      'Dahod',
      'Dang',
      'Devbhoomi Dwarka',
      'Gandhinagar',
      'Gir Somnath',
      'Jamnagar',
      'Junagadh',
      'Kheda',
      'Kutch',
      'Mahisagar',
      'Mehsana',
      'Morbi',
      'Narmada',
      'Navsari',
      'Panchmahal',
      'Patan',
      'Porbandar',
      'Rajkot',
      'Sabarkantha',
      'Surat',
      'Surendranagar',
      'Tapi',
      'Vadodara',
      'Valsad',
    ],
    // West Bengal
    'West Bengal': [
      'Alipurduar',
      'Bankura',
      'Birbhum',
      'Cooch Behar',
      'Dakshin Dinajpur',
      'Darjeeling',
      'Hooghly',
      'Howrah',
      'Jalpaiguri',
      'Jhargram',
      'Kalimpong',
      'Kolkata',
      'Malda',
      'Murshidabad',
      'Nadia',
      'North 24 Parganas',
      'Paschim Bardhaman',
      'Paschim Medinipur',
      'Purba Bardhaman',
      'Purba Medinipur',
      'Purulia',
      'South 24 Parganas',
      'Uttar Dinajpur',
    ],
    // Uttar Pradesh
    'Uttar Pradesh': [
      'Agra',
      'Aligarh',
      'Allahabad',
      'Ambedkar Nagar',
      'Amethi',
      'Amroha',
      'Auraiya',
      'Azamgarh',
      'Baghpat',
      'Bahraich',
      'Ballia',
      'Balrampur',
      'Banda',
      'Barabanki',
      'Bareilly',
      'Basti',
      'Bhadohi',
      'Bijnor',
      'Budaun',
      'Bulandshahr',
      'Chandauli',
      'Chitrakoot',
      'Deoria',
      'Etah',
      'Etawah',
      'Faizabad',
      'Farrukhabad',
      'Fatehpur',
      'Firozabad',
      'Gautam Buddha Nagar',
      'Ghaziabad',
      'Ghazipur',
      'Gonda',
      'Gorakhpur',
      'Hamirpur',
      'Hapur',
      'Hardoi',
      'Hathras',
      'Jalaun',
      'Jaunpur',
      'Jhansi',
      'Kannauj',
      'Kanpur Dehat',
      'Kanpur Nagar',
      'Kasganj',
      'Kaushambi',
      'Kheri',
      'Kushinagar',
      'Lalitpur',
      'Lucknow',
      'Maharajganj',
      'Mahoba',
      'Mainpuri',
      'Mathura',
      'Mau',
      'Meerut',
      'Mirzapur',
      'Moradabad',
      'Muzaffarnagar',
      'Pilibhit',
      'Pratapgarh',
      'Rae Bareli',
      'Rampur',
      'Saharanpur',
      'Sambhal',
      'Sant Kabir Nagar',
      'Shahjahanpur',
      'Shamli',
      'Shravasti',
      'Siddharthnagar',
      'Sitapur',
      'Sonbhadra',
      'Sultanpur',
      'Unnao',
      'Varanasi',
    ],
    // Delhi
    'Delhi': [
      'Central Delhi',
      'East Delhi',
      'New Delhi',
      'North Delhi',
      'North East Delhi',
      'North West Delhi',
      'Shahdara',
      'South Delhi',
      'South East Delhi',
      'South West Delhi',
      'West Delhi',
    ],
  };

  // Get districts for selected state
  List<String> get _availableDistricts {
    if (_selectedState == null) return [];
    return _districtsByState[_selectedState] ?? ['Other'];
  }

  // Phone number lengths for each country (excluding country code)
  static const Map<String, int> _countryPhoneLengths = {
    '+1': 10,      // USA/Canada
    '+44': 10,     // United Kingdom
    '+91': 10,     // India
    '+61': 9,      // Australia
    '+27': 9,      // South Africa
    '+971': 9,     // UAE
    '+966': 9,     // Saudi Arabia
    '+65': 8,      // Singapore
    '+60': 9,      // Malaysia
    '+62': 9,      // Indonesia
    '+84': 9,      // Vietnam
    '+86': 11,     // China
    '+81': 10,     // Japan
    '+82': 9,      // South Korea
    '+33': 9,      // France
    '+49': 10,     // Germany
    '+39': 10,     // Italy
    '+34': 9,      // Spain
    '+31': 9,      // Netherlands
    '+32': 9,      // Belgium
    '+41': 9,      // Switzerland
    '+46': 9,      // Sweden
    '+47': 8,      // Norway
    '+45': 8,      // Denmark
    '+358': 9,     // Finland
    '+351': 9,     // Portugal
    '+353': 9,     // Ireland
    '+30': 10,     // Greece
    '+48': 9,      // Poland
    '+420': 9,     // Czech Republic
    '+36': 9,      // Hungary
    '+40': 10,     // Romania
    '+7': 10,      // Russia/Kazakhstan
    '+90': 10,     // Turkey
    '+20': 10,     // Egypt
    '+234': 10,    // Nigeria
    '+254': 9,     // Kenya
    '+52': 10,     // Mexico
    '+55': 11,     // Brazil
    '+54': 10,     // Argentina
    '+56': 9,      // Chile
    '+57': 10,     // Colombia
    '+51': 9,      // Peru
    '+64': 8,      // New Zealand
  };

  @override
  void initState() {
    super.initState();
    // Initialize _selectedTeachingClassIds first
    _selectedTeachingClassIds = <String>[];

    if (widget.teacher != null) {
      _nameController.text = widget.teacher!.name;
      _emailController.text = widget.teacher!.email;
      // Load country if available
      if (widget.teacher!.country != null && widget.teacher!.country!.isNotEmpty) {
        // Find country code from country name
        final countryName = widget.teacher!.country!;
        final matchingEntry = _countryCodes.entries.firstWhere(
          (entry) => entry.value == countryName,
          orElse: () => _countryCodes.entries.first,
        );
        _selectedCountryCode = matchingEntry.key;
      }
      
      // Load phone number
      final phone = widget.teacher!.phone ?? '';
      if (phone.isNotEmpty) {
        // If phone starts with country code, extract it
        if (phone.startsWith('+')) {
          final parts = phone.split(' ');
          if (parts.length > 1) {
            _phoneController.text = parts.sublist(1).join(' ');
          } else if (phone.length > 3) {
            // Try to detect country code
            for (int i = 1; i <= 4 && i < phone.length; i++) {
              final possibleCode = phone.substring(0, i + 1);
              if (_countryCodes.containsKey(possibleCode)) {
                _selectedCountryCode = possibleCode;
                _phoneController.text = phone.substring(i + 1);
                break;
              }
            }
          } else {
            _phoneController.text = phone;
          }
        } else {
          _phoneController.text = phone;
          }
      }
      _selectedState = widget.teacher!.state;
      _selectedDistrict = widget.teacher!.district;
      _addressController.text = widget.teacher!.address ?? '';
      _pincodeController.text = widget.teacher!.pincode ?? '';
      _passwordController.text = widget.teacher!.password ?? '';
      _assignedClassController.text = widget.teacher!.assignedClass ?? '';
      _subjects = List.from(widget.teacher!.subjects);
      _selectedTeachingClassIds = List<String>.from(
        widget.teacher!.teachingClassIds,
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
      _phoneController.dispose();
      _addressController.dispose();
      _pincodeController.dispose();
      _passwordController.dispose();
      _assignedClassController.dispose();
      _subjectController.dispose();
    super.dispose();
  }

  Future<List<Map<String, String>>> _getAllowedClasses() async {
    try {
      // Get school document to get currentPlan.planId
      final school = await widget.firestoreService.getSchool(widget.schoolId);
      if (school == null || school.currentPlan.planId.isEmpty) {
        // debugPrint('_getAllowedClasses: School is null or planId is empty');
        return [];
      }

      // debugPrint('_getAllowedClasses: School planId = ${school.currentPlan.planId}');

      // Get plan document to get allowedClassIds
      final plan = await widget.firestoreService.getPlan(
        school.currentPlan.planId,
      );
      if (plan == null || plan.allowedClassIds.isEmpty) {
        // debugPrint('_getAllowedClasses: Plan is null or allowedClassIds is empty');
        // debugPrint('_getAllowedClasses: Plan = $plan');
        // if (plan != null) {
        //   debugPrint('_getAllowedClasses: allowedClassIds = ${plan.allowedClassIds}');
        // }
        return [];
      }

      // debugPrint('_getAllowedClasses: Plan found - allowedClassIds = ${plan.allowedClassIds}');

      // Get all classes for the school
      final classesSnapshot = await widget.firestoreService
          .getClasses(widget.schoolId)
          .first;

      // debugPrint('_getAllowedClasses: Total classes found in school = ${classesSnapshot.length}');

      // Create a map of existing classes by ID for quick lookup
      final existingClassesMap = <String, ClassModel>{};
      for (var classModel in classesSnapshot) {
        existingClassesMap[classModel.classId] = classModel;
        // debugPrint('_getAllowedClasses: Existing class - ID: ${classModel.classId}, Name: ${classModel.className}');
      }

      // debugPrint('_getAllowedClasses: Looking for classes with IDs: ${plan.allowedClassIds}');

      // Build allowed classes list - use existing class names if available, otherwise use ID
      final allowedClasses = <Map<String, String>>[];

      for (var classId in plan.allowedClassIds) {
        if (existingClassesMap.containsKey(classId)) {
          // Class exists in school's collection, use its name
          final classModel = existingClassesMap[classId]!;
          // debugPrint('_getAllowedClasses: ✓ Found existing class - ID: $classId, Name: ${classModel.className}');
          allowedClasses.add({'id': classId, 'name': classModel.className});
        } else {
          // Class doesn't exist yet, but it's in the allowed list - show it with ID as name
          // debugPrint('_getAllowedClasses: ⚠ Class ID $classId is allowed but not created yet - showing with ID as name');
          // Extract class number from ID (e.g., "class_5" -> "Class 5")
          final classNumber = classId
              .replaceAll('class_', '')
              .replaceAll('_', ' ');
          final displayName =
              classNumber.isNotEmpty && RegExp(r'^\d+$').hasMatch(classNumber)
              ? 'Class $classNumber'
              : classId
                    .replaceAll('_', ' ')
                    .split(' ')
                    .map(
                      (word) => word.isEmpty
                          ? ''
                          : word[0].toUpperCase() + word.substring(1),
                    )
                    .join(' ');
          allowedClasses.add({'id': classId, 'name': displayName});
        }
      }

      // debugPrint('_getAllowedClasses: Final allowed classes count = ${allowedClasses.length}');
      // debugPrint('_getAllowedClasses: Allowed classes = $allowedClasses');

      return allowedClasses;
    } catch (
      e
      // , stackTrace
    ) {
      // debugPrint('Error fetching allowed classes: $e');
      // debugPrint('Stack trace: $stackTrace');
      return [];
    }
  }

  Future<void> _saveTeacher() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final teacherId =
            widget.teacher?.teacherId ??
            DateTime.now().millisecondsSinceEpoch.toString();

        final teacher = Teacher(
          teacherId: teacherId,
          teacherUniqueId:
              widget.teacher?.teacherUniqueId ??
              'TCH${DateTime.now().millisecondsSinceEpoch}',
          name: _nameController.text.trim(),
          email: _emailController.text.trim(),
          phone: _phoneController.text.trim().isEmpty
              ? null
              : '$_selectedCountryCode ${_phoneController.text.trim()}',
          country: _phoneController.text.trim().isEmpty
              ? null
              : _countryCodes[_selectedCountryCode],
          state: _selectedState,
          district: _selectedDistrict,
          address: _addressController.text.trim().isEmpty
              ? null
              : _addressController.text.trim(),
          pincode: _pincodeController.text.trim().isEmpty
              ? null
              : _pincodeController.text.trim(),
          password: _passwordController.text.trim().isEmpty
              ? null
              : _passwordController.text.trim(),
          assignedClass: _assignedClassController.text.trim().isEmpty
              ? null
              : _assignedClassController.text.trim(),
          teachingClassIds: selectedTeachingClassIds,
          subjects: _subjects,
          permissions: widget.teacher?.permissions ?? Permissions(),
          createdAt: widget.teacher?.createdAt ?? DateTime.now(),
          lastLogin: widget.teacher?.lastLogin,
        );

        if (widget.teacher == null) {
          await widget.firestoreService.createTeacher(widget.schoolId, teacher);
        } else {
          await widget.firestoreService.updateTeacher(
            widget.schoolId,
            teacherId,
            teacher.toMap(),
          );
        }

        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.teacher == null
                    ? 'Teacher added successfully'
                    : 'Teacher updated successfully',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.teacher == null ? 'Add Teacher' : 'Edit Teacher'),
        backgroundColor: widget.themeService.primaryColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              context.pop();
            },
            tooltip: 'Close',
          ),
        ],
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.teachers,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Name *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter teacher name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter email';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  // Country Code Dropdown
                  Container(
                    width: 180,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCountryCode,
                        isExpanded: true,
                        items: () {
                          // Sort entries to show India first
                          final entries = _countryCodes.entries.toList();
                          entries.sort((a, b) {
                            // India (+91) always comes first
                            if (a.key == '+91') return -1;
                            if (b.key == '+91') return 1;
                            // Then sort by country name
                            return a.value.compareTo(b.value);
                          });
                          return entries.map((entry) {
                            return DropdownMenuItem<String>(
                              value: entry.key,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  '${entry.value} (${entry.key})',
                                  style: const TextStyle(fontSize: 14),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            );
                          }).toList();
                        }(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedCountryCode = value;
                              // Reset state when country changes
                              _selectedState = null;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                    // Phone Number Input
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final maxLength = _countryPhoneLengths[_selectedCountryCode] ?? 15;
                          return TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(maxLength),
                            ],
                            decoration: InputDecoration(
                              labelText: 'Phone Number',
                              border: const OutlineInputBorder(),
                              prefixIcon: const Icon(Icons.phone),
                              hintText: _countryPhoneLengths.containsKey(_selectedCountryCode)
                                  ? 'Enter ${_countryPhoneLengths[_selectedCountryCode]} digits'
                                  : 'Enter phone number',
                             
                            ),
                            validator: (value) {
                              if (value != null && value.isNotEmpty) {
                                final expectedLength = _countryPhoneLengths[_selectedCountryCode];
                                if (expectedLength != null) {
                                  if (value.length != expectedLength) {
                                    final countryName = _countryCodes[_selectedCountryCode] ?? _selectedCountryCode;
                                    return '$countryName phone number must be exactly $expectedLength digits';
                                  }
                                } else {
                                  // Fallback validation if country code not in map
                                  if (value.length < 7) {
                                    return 'Phone number must be at least 7 digits';
                                  }
                                  if (value.length > 15) {
                                    return 'Phone number too long';
                                  }
                                }
                              }
                              return null;
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedState,
                decoration: const InputDecoration(
                  labelText: 'State/Province',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on),
                  hintText: 'Select state or province',
                ),
                items: _availableStates.map((state) {
                  return DropdownMenuItem<String>(
                    value: state,
                    child: Text(state),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedState = value;
                    // Reset district when state changes
                    _selectedDistrict = null;
                  });
                },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _selectedDistrict,
                decoration: const InputDecoration(
                  labelText: 'District',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.map),
                  hintText: 'Select district',
                ),
                items: _availableDistricts.map((district) {
                  return DropdownMenuItem<String>(
                    value: district,
                    child: Text(district),
                  );
                }).toList(),
                onChanged: _selectedState != null
                    ? (value) {
                        setState(() {
                          _selectedDistrict = value;
                        });
                      }
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.home),
                  hintText: 'Enter full address',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _pincodeController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10), // Max pincode length
                ],
                decoration: const InputDecoration(
                  labelText: 'Pincode/Postal Code',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.pin),
                  hintText: 'Enter pincode',
                ),
                validator: (value) {
                  if (value != null && value.isNotEmpty) {
                    if (value.length < 4) {
                      return 'Pincode must be at least 4 digits';
                    }
                    if (value.length > 10) {
                      return 'Pincode must be at most 10 digits';
                    }
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  hintText: 'Password for teacher login',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter a password for teacher login';
                  }
                  if (value.length < 4) {
                    return 'Password must be at least 4 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              // Teaching Classes Selection
              FutureBuilder<List<Map<String, String>>>(
                future: _getAllowedClasses(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: LoadingWidget(
                            color: widget.themeService.primaryColor,
                          ),
                        ),
                      ),
                    );
                  }

                  if (snapshot.hasError) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Error loading classes: ${snapshot.error}',
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    );
                  }

                  final allowedClasses = snapshot.data ?? [];

                  if (allowedClasses.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline,
                                  color: Colors.orange.shade700,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'No allowed classes found',
                                    style: TextStyle(
                                      color: Colors.orange.shade700,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Please ensure your plan has allowed classes configured.',
                              style: TextStyle(
                                color: Colors.orange.shade600,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.class_,
                                color: widget.themeService.primaryColor,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Teaching Classes',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Select which classes this teacher can teach (from plan\'s allowed classes)',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Builder(
                            builder: (context) {
                              // Use getter to ensure we always have a valid list
                              final selectedIds = List<String>.from(
                                selectedTeachingClassIds,
                              );

                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: allowedClasses
                                    .where((classData) {
                                      return classData['id'] != null &&
                                          classData['name'] != null;
                                    })
                                    .map((classData) {
                                      final classId = classData['id'] as String;
                                      final className =
                                          classData['name'] as String;
                                      final isSelected = selectedIds.contains(
                                        classId,
                                      );

                                      return FilterChip(
                                        label: Text(className),
                                        selected: isSelected,
                                        onSelected: (selected) {
                                          setState(() {
                                            // Ensure list is initialized
                                            _selectedTeachingClassIds ??=
                                                <String>[];
                                            if (selected) {
                                              if (!_selectedTeachingClassIds!
                                                  .contains(classId)) {
                                                _selectedTeachingClassIds!.add(
                                                  classId,
                                                );
                                              }
                                            } else {
                                              _selectedTeachingClassIds!.remove(
                                                classId,
                                              );
                                            }
                                          });
                                        },
                                        selectedColor: widget
                                            .themeService
                                            .primaryColor
                                            .withValues(alpha: 0.3),
                                        checkmarkColor:
                                            widget.themeService.primaryColor,
                                        labelStyle: TextStyle(
                                          color: isSelected
                                              ? widget.themeService.primaryColor
                                              : Colors.grey.shade700,
                                          fontWeight: isSelected
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      );
                                    })
                                    .toList(),
                              );
                            },
                          ),
                          if (selectedTeachingClassIds.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: widget.themeService.primaryColor
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    size: 16,
                                    color: widget.themeService.primaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Selected: ${selectedTeachingClassIds.length} class(es)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: widget.themeService.primaryColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveTeacher,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.themeService.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: LoadingWidget(
                          size: 20,
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        widget.teacher == null
                            ? 'Add Teacher'
                            : 'Update Teacher',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
