import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../models/student.dart';
import '../models/class_model.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';
import '../widgets/loading_widget.dart';

class AddEditStudentPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final Student? student;

  const AddEditStudentPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    this.student,
  });

  @override
  State<AddEditStudentPage> createState() => _AddEditStudentPageState();
}

class _AddEditStudentPageState extends State<AddEditStudentPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _passwordController = TextEditingController();
  final _rollNumberController = TextEditingController();

  String? _selectedEnrolledClassId;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String _selectedCountryCode = '+91'; // Default to India
  String? _selectedState;
  String? _selectedDistrict;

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
    '+1': 10,
    '+44': 10,
    '+91': 10,
    '+61': 9,
    '+27': 9,
    '+971': 9,
    '+966': 9,
    '+65': 8,
    '+60': 9,
    '+62': 9,
    '+84': 9,
    '+86': 11,
    '+81': 10,
    '+82': 9,
    '+33': 9,
    '+49': 10,
    '+39': 10,
    '+34': 9,
    '+31': 9,
    '+32': 9,
    '+41': 9,
    '+46': 9,
    '+47': 8,
    '+45': 8,
    '+358': 9,
    '+351': 9,
    '+353': 9,
    '+30': 10,
    '+48': 9,
    '+420': 9,
    '+36': 9,
    '+40': 10,
    '+7': 10,
    '+90': 10,
    '+20': 10,
    '+234': 10,
    '+254': 9,
    '+52': 10,
    '+55': 11,
    '+54': 10,
    '+56': 9,
    '+57': 10,
    '+51': 9,
    '+64': 8,
  };

  @override
  void initState() {
    super.initState();
    if (widget.student != null) {
      _nameController.text = widget.student!.name;
      _passwordController.text = widget.student!.password;
      _selectedEnrolledClassId = widget.student!.enrolledClass;
      _rollNumberController.text = widget.student!.rollNumber ?? '';
      
      // Load country if available
      if (widget.student!.country != null && widget.student!.country!.isNotEmpty) {
        final countryName = widget.student!.country!;
        final matchingEntry = _countryCodes.entries.firstWhere(
          (entry) => entry.value == countryName,
          orElse: () => _countryCodes.entries.first,
        );
        _selectedCountryCode = matchingEntry.key;
      }
      
      // Load phone number
      final phone = widget.student!.phone ?? '';
      if (phone.isNotEmpty) {
        if (phone.startsWith('+')) {
          final parts = phone.split(' ');
          if (parts.length > 1) {
            _phoneController.text = parts.sublist(1).join(' ');
          } else if (phone.length > 3) {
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
      
      _selectedState = widget.student!.state;
      _selectedDistrict = widget.student!.district;
      _addressController.text = widget.student!.address ?? '';
      _pincodeController.text = widget.student!.pincode ?? '';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _pincodeController.dispose();
    _passwordController.dispose();
    _rollNumberController.dispose();
    super.dispose();
  }

  Future<List<Map<String, String>>> _getAllowedClasses() async {
    try {
      final school = await widget.firestoreService.getSchool(widget.schoolId);
      if (school == null || school.currentPlan.planId.isEmpty) {
        return [];
      }

      final plan = await widget.firestoreService.getPlan(school.currentPlan.planId);
      if (plan == null || plan.allowedClassIds.isEmpty) {
        return [];
      }

      final classesSnapshot = await widget.firestoreService
          .getClasses(widget.schoolId)
          .first;

      final existingClassesMap = <String, ClassModel>{};
      for (var classModel in classesSnapshot) {
        existingClassesMap[classModel.classId] = classModel;
      }

      final allowedClasses = <Map<String, String>>[];

      for (var classId in plan.allowedClassIds) {
        if (existingClassesMap.containsKey(classId)) {
          final classModel = existingClassesMap[classId]!;
          allowedClasses.add({
            'id': classId,
            'name': classModel.className,
          });
        } else {
          final classNumber = classId.replaceAll('class_', '').replaceAll('_', ' ');
          final displayName = classNumber.isNotEmpty && RegExp(r'^\d+$').hasMatch(classNumber)
              ? 'Class $classNumber'
              : classId.replaceAll('_', ' ').split(' ').map((word) => 
                  word.isEmpty ? '' : word[0].toUpperCase() + word.substring(1)
                ).join(' ');
          allowedClasses.add({
            'id': classId,
            'name': displayName,
          });
        }
      }

      return allowedClasses;
    } catch (e) {
      return [];
    }
  }

  Future<void> _saveStudent() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final studentId = widget.student?.studentId ??
            DateTime.now().millisecondsSinceEpoch.toString();

        final student = Student(
          studentId: studentId,
          studentUniqueId: widget.student?.studentUniqueId ??
              'STU${DateTime.now().millisecondsSinceEpoch}',
          schoolId: widget.schoolId,
          name: _nameController.text.trim(),
          password: _passwordController.text.trim(),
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
          enrolledClass: _selectedEnrolledClassId,
          rollNumber: _rollNumberController.text.trim().isEmpty
              ? null
              : _rollNumberController.text.trim(),
          loginHistory: widget.student?.loginHistory ?? [],
          attendance: widget.student?.attendance ?? {},
          enrolledAt: widget.student?.enrolledAt ?? DateTime.now(),
          isActive: widget.student?.isActive ?? true,
        );

        if (widget.student == null) {
          await widget.firestoreService.createStudent(widget.schoolId, student);
        } else {
          await widget.firestoreService.updateStudent(
            widget.schoolId,
            studentId,
            student.toMap(),
          );
        }

        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.student == null
                    ? 'Student added successfully'
                    : 'Student updated successfully',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
            ),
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
        title: Text(widget.student == null ? 'Add Student' : 'Edit Student'),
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
        currentRoute: AppRouter.students,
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
                    return 'Please enter student name';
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
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility
                          : Icons.visibility_off,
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
                    return 'Please enter password';
                  }
                  if (value.length < 6) {
                    return 'Password must be at least 6 characters';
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
                            if (a.key == '+91') return -1;
                            if (b.key == '+91') return 1;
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
                              _selectedState = null;
                              _selectedDistrict = null;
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
                  LengthLimitingTextInputFormatter(10),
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
                controller: _rollNumberController,
                decoration: const InputDecoration(
                  labelText: 'Roll Number',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.numbers),
                ),
              ),
              const SizedBox(height: 16),
              // Enrolled Class Selection from Plan's Allowed Classes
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
                                Icon(Icons.info_outline, color: Colors.orange.shade700),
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

                  return DropdownButtonFormField<String>(
                    initialValue: _selectedEnrolledClassId,
                    decoration: const InputDecoration(
                      labelText: 'Enrolled Class',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.class_),
                      helperText: 'Select class from plan\'s allowed classes',
                    ),
                    hint: const Text('Select a class'),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('None'),
                      ),
                      ...allowedClasses.map((classData) {
                        final classId = classData['id'] as String;
                        final className = classData['name'] as String;
                        return DropdownMenuItem<String>(
                          value: classId,
                          child: Text(className),
                        );
                      }),
                    ],
                    selectedItemBuilder: (BuildContext context) {
                      return [
                        const Text('None', style: TextStyle(color: Colors.black87)),
                        ...allowedClasses.map((classData) {
                          return Text(
                            classData['name'] ?? '',
                            style: const TextStyle(color: Colors.black87),
                          );
                        }),
                      ];
                    },
                    onChanged: (value) {
                      setState(() {
                        _selectedEnrolledClassId = value;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveStudent,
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
                        widget.student == null
                            ? 'Add Student'
                            : 'Update Student',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

