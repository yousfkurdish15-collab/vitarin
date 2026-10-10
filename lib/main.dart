import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'services/firebase_bootstrap.dart';
import 'services/firebase_backend.dart';
import 'services/backend_config.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await vitarinConfig.loadLocalSettings();
  await FirebaseBootstrap.initialize();
  if (BackendConfig.enabled) {
    final token = await VitarinNotificationService.token();
    if (token != null) await VitarinAuthService.updateUserDeviceToken(token);
  }
  runApp(const VitarinApp());
}

enum AppLanguage { kurdish, arabic, english }
enum FontChoice { kufi, amiri, sans }


enum RegistrationStatus { pending, approved, rejected, suspended }

enum RequestStatus { submitted, underReview, assigned, onTheWay, inProgress, completed, cancelled }

enum StaffWorkRole { nurse, residentDoctor, specialist, lab, admin, manager }

enum ChronicChoice { yes, no }

String canonicalStaffRole(String role) {
  switch (role) {
    case 'پەرستار': return 'nurse';
    case 'دکتۆری نیشتەجێی خولاوە': return 'resident';
    case 'دکتۆری پسپۆڕ / بۆرد': return 'specialist';
    case 'تاقیگە': return 'lab';
    case 'ئەدمین': return 'admin';
    case 'بەڕێوبەر': return 'manager';
    default: return role;
  }
}

String staffRoleLabel(String role, String Function(String, String, String) t) {
  switch (role) {
    case 'nurse': return t('پەرستار', 'ممرض', 'Nurse');
    case 'resident': return t('دکتۆری نیشتەجێی خولاوە', 'طبيب مقيم مناوب', 'Rotating resident doctor');
    case 'specialist': return t('دکتۆری پسپۆڕ / بۆرد', 'طبيب اختصاصي / بورد', 'Specialist / board doctor');
    case 'lab': return t('تاقیگە', 'المختبر', 'Laboratory');
    case 'admin': return t('ئەدمین', 'الإداري', 'Admin');
    case 'manager': return t('بەڕێوبەر', 'المدير', 'Manager');
    default: return role;
  }
}

const defaultChronicDiseases = <String>[
  'زەختی خوێن','شەکرە','نەخۆشی دڵ','جەڵدەی مێشک','نەخۆشی گورچیلە','نەخۆشی جەگر','نەخۆشی سییەکان',
  'نەخۆشی تیروئید و غودەکان','شێرپەنجە','نەخۆشییەکانی خوێن','نەخۆشییەکانی مێشک و دەمار','نەخۆشییەکانی مەفاصل و ئێسک',
  'نەخۆشییەکانی گەدە و ڕوودە','نەخۆشییەکانی پانکریاس','نەخۆشییەکانی پەستان','نەخۆشییەکانی بەرگری جەستە','نەخۆشییە درێژخایەنەکانی دەروون',
  'هەستیارییە درێژخایەنەکان','نەخۆشییە درێژخایەنەکانی منداڵی','نەخۆشییەکانی پوست','نەخۆشییەکانی چاو','نەخۆشییەکانی گوێ و لووت و قوڕگ',
  'هیچکام لەمە نییە'
];

class ChronicHealthInfo {
  final bool hasChronic;
  final List<String> conditions;
  final String note;
  const ChronicHealthInfo({required this.hasChronic, this.conditions=const [], this.note='' });
}

class ServiceRequestRecord {
  final String id;
  final String patientName;
  final ServiceType serviceType;
  final String serviceTitle;
  final DateTime dateTime;
  final String location;
  final String locationNote;
  final String notes;
  final bool doctorNeeded;
  final List<String> requestedServices;
  final String? assignedStaff;
  DateTime? staffResponseDeadline;
  DateTime? staffAcceptedAt;
  String staffResponse = '';
  RequestStatus status;
  double cashAmount;
  String cashNote;
  ServiceRequestRecord({
    required this.id,
    required this.patientName,
    required this.serviceType,
    required this.serviceTitle,
    required this.dateTime,
    required this.location,
    required this.locationNote,
    required this.notes,
    required this.doctorNeeded,
    this.requestedServices = const [],
    this.assignedStaff,
    this.staffResponseDeadline,
    this.staffAcceptedAt,
    this.status = RequestStatus.submitted,
    this.cashAmount = 0,
    this.cashNote = '',
  });
}

class CareCase {
  final String id;
  final String patientName;
  final String specialistName;
  final String careType;
  final DateTime startDate;
  bool closed;
  CareCase({required this.id, required this.patientName, required this.specialistName, required this.careType, required this.startDate, this.closed=false});
}

class RegistrationRequest {
  final String id;
  final String? uid;
  final bool isStaff;
  final String role;
  final String fullName;
  final String phone;
  final String age;
  final String location;
  final String email;
  final String? photoPath;
  final String? credentialPath;
  final bool hasChronicDisease;
  final List<String> chronicDiseases;
  final String chronicNote;
  RegistrationStatus status;
  RegistrationRequest({required this.id, this.uid, required this.isStaff, required this.role, required this.fullName, required this.phone, required this.age, required this.location, required this.email, this.photoPath, this.credentialPath, this.hasChronicDisease=false, this.chronicDiseases=const [], this.chronicNote='', this.status=RegistrationStatus.pending});
}

class ServiceConfig {
  final ServiceType type;
  IconData icon;
  String titleKu;
  String subtitleKu;
  double price;
  bool enabled;
  ServiceConfig({required this.type, required this.icon, required this.titleKu, required this.subtitleKu, this.price=0, this.enabled=true});
}


class StaffResponseRecord {
  final String requestId;
  final String staffName;
  final DateTime sentAt;
  DateTime? acceptedAt;
  String response;
  StaffResponseRecord({required this.requestId, required this.staffName, required this.sentAt, this.acceptedAt, this.response='چاوەڕوانی وەڵام'});
}

class VisitRecord {
  final String id, patientName, staffName, role;
  final DateTime startedAt;
  DateTime? endedAt;
  bool autoClosed;
  VisitRecord({required this.id, required this.patientName, required this.staffName, required this.role, required this.startedAt, this.endedAt, this.autoClosed=false});
}

class PatientWorkRecord {
  final String patientName;
  final String staffName;
  final String category;
  final String note;
  final DateTime createdAt;
  PatientWorkRecord({required this.patientName, required this.staffName, required this.category, required this.note, DateTime? createdAt}) : createdAt=createdAt??DateTime.now();
}

class NotificationRecord {
  final String title, body, target;
  final DateTime createdAt;
  bool read;
  NotificationRecord({required this.title, required this.body, required this.target, DateTime? createdAt, this.read=false}) : createdAt=createdAt??DateTime.now();
}


String _dt(DateTime? v)=>v?.toIso8601String() ?? '';
DateTime? _parseDt(dynamic v)=>v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
String _enumName(Object v)=>v.toString().split('.').last;
ServiceType _serviceType(String v)=>ServiceType.values.firstWhere((e)=>e.name==v,orElse:()=>ServiceType.treatment);
RequestStatus _requestStatus(String v)=>RequestStatus.values.firstWhere((e)=>e.name==v,orElse:()=>RequestStatus.submitted);
RegistrationStatus _registrationStatus(String v)=>RegistrationStatus.values.firstWhere((e)=>e.name==v,orElse:()=>RegistrationStatus.pending);

Map<String,dynamic> _requestToJson(ServiceRequestRecord r)=>{
  'id':r.id,'patientName':r.patientName,'serviceType':r.serviceType.name,'serviceTitle':r.serviceTitle,
  'dateTime':r.dateTime.toIso8601String(),'location':r.location,'locationNote':r.locationNote,'notes':r.notes,
  'doctorNeeded':r.doctorNeeded,'requestedServices':r.requestedServices,'assignedStaff':r.assignedStaff,
  'staffResponseDeadline':_dt(r.staffResponseDeadline),'staffAcceptedAt':_dt(r.staffAcceptedAt),
  'staffResponse':r.staffResponse,'status':r.status.name,'cashAmount':r.cashAmount,'cashNote':r.cashNote,
};
ServiceRequestRecord _requestFromJson(Map<String,dynamic> m)=>ServiceRequestRecord(
  id:'${m['id']??''}',patientName:'${m['patientName']??''}',serviceType:_serviceType('${m['serviceType']??''}'),
  serviceTitle:'${m['serviceTitle']??''}',dateTime:DateTime.tryParse('${m['dateTime']??''}')??DateTime.now(),
  location:'${m['location']??''}',locationNote:'${m['locationNote']??''}',notes:'${m['notes']??''}',
  doctorNeeded:m['doctorNeeded']==true,requestedServices:List<String>.from(m['requestedServices']??const []),
  assignedStaff:m['assignedStaff']?.toString(),staffResponseDeadline:_parseDt(m['staffResponseDeadline']),
  staffAcceptedAt:_parseDt(m['staffAcceptedAt']),status:_requestStatus('${m['status']??''}'),
  cashAmount:(m['cashAmount'] is num)?(m['cashAmount'] as num).toDouble():0,cashNote:'${m['cashNote']??''}',
)..staffResponse='${m['staffResponse']??''}';
Map<String,dynamic> _registrationToJson(RegistrationRequest r)=>{
  'id':r.id,'uid':r.uid,'isStaff':r.isStaff,'role':r.role,'fullName':r.fullName,'phone':r.phone,'age':r.age,'location':r.location,
  'email':r.email,'photoPath':r.photoPath,'credentialPath':r.credentialPath,'hasChronicDisease':r.hasChronicDisease,
  'chronicDiseases':r.chronicDiseases,'chronicNote':r.chronicNote,'status':r.status.name,
};
RegistrationRequest _registrationFromJson(Map<String,dynamic> m)=>RegistrationRequest(
  id:'${m['id']??''}',uid:m['uid']?.toString(),isStaff:m['isStaff']==true,role:'${m['role']??''}',fullName:'${m['fullName']??''}',
  phone:'${m['phone']??''}',age:'${m['age']??''}',location:'${m['location']??''}',email:'${m['email']??''}',
  photoPath:m['photoPath']?.toString(),credentialPath:m['credentialPath']?.toString(),hasChronicDisease:m['hasChronicDisease']==true,
  chronicDiseases:List<String>.from(m['chronicDiseases']??const []),chronicNote:'${m['chronicNote']??''}',status:_registrationStatus('${m['status']??''}'),
);
Map<String,dynamic> _caseToJson(CareCase r)=>{'id':r.id,'patientName':r.patientName,'specialistName':r.specialistName,'careType':r.careType,'startDate':r.startDate.toIso8601String(),'closed':r.closed};
CareCase _caseFromJson(Map<String,dynamic> m)=>CareCase(id:'${m['id']??''}',patientName:'${m['patientName']??''}',specialistName:'${m['specialistName']??''}',careType:'${m['careType']??''}',startDate:DateTime.tryParse('${m['startDate']??''}')??DateTime.now(),closed:m['closed']==true);
Map<String,dynamic> _staffResponseToJson(StaffResponseRecord r)=>{'requestId':r.requestId,'staffName':r.staffName,'sentAt':r.sentAt.toIso8601String(),'acceptedAt':_dt(r.acceptedAt),'response':r.response};
StaffResponseRecord _staffResponseFromJson(Map<String,dynamic> m)=>StaffResponseRecord(requestId:'${m['requestId']??''}',staffName:'${m['staffName']??''}',sentAt:DateTime.tryParse('${m['sentAt']??''}')??DateTime.now(),acceptedAt:_parseDt(m['acceptedAt']),response:'${m['response']??'چاوەڕوانی وەڵام'}');
Map<String,dynamic> _visitToJson(VisitRecord r)=>{'id':r.id,'patientName':r.patientName,'staffName':r.staffName,'role':r.role,'startedAt':r.startedAt.toIso8601String(),'endedAt':_dt(r.endedAt),'autoClosed':r.autoClosed};
VisitRecord _visitFromJson(Map<String,dynamic> m)=>VisitRecord(id:'${m['id']??''}',patientName:'${m['patientName']??''}',staffName:'${m['staffName']??''}',role:'${m['role']??''}',startedAt:DateTime.tryParse('${m['startedAt']??''}')??DateTime.now(),endedAt:_parseDt(m['endedAt']),autoClosed:m['autoClosed']==true);
Map<String,dynamic> _workToJson(PatientWorkRecord r)=>{'patientName':r.patientName,'staffName':r.staffName,'category':r.category,'note':r.note,'createdAt':r.createdAt.toIso8601String()};
PatientWorkRecord _workFromJson(Map<String,dynamic> m)=>PatientWorkRecord(patientName:'${m['patientName']??''}',staffName:'${m['staffName']??''}',category:'${m['category']??''}',note:'${m['note']??''}',createdAt:DateTime.tryParse('${m['createdAt']??''}')??DateTime.now());
Map<String,dynamic> _notificationToJson(NotificationRecord r)=>{'title':r.title,'body':r.body,'target':r.target,'createdAt':r.createdAt.toIso8601String(),'read':r.read};
NotificationRecord _notificationFromJson(Map<String,dynamic> m)=>NotificationRecord(title:'${m['title']??''}',body:'${m['body']??''}',target:'${m['target']??''}',createdAt:DateTime.tryParse('${m['createdAt']??''}')??DateTime.now(),read:m['read']==true);

class VitarinConfig extends ChangeNotifier {
  bool patientEnabled = true;
  bool staffEnabled = true;
  bool registrationApproval = true;
  bool emergencyEnabled = true;
  bool notificationsEnabled = true;
  bool labResultsEnabled = true;
  bool caseFilesEnabled = true;
  bool cashPaymentEnabled = true;
  bool autoStaffAssignment = true;
  bool managerEmergencyApproval = true;
  int minimumPatientAge = 14;
  int minimumBookingHours = 2;
  final List<String> chronicDiseaseOptions = List<String>.from(defaultChronicDiseases);
  final List<String> modules = ['نەخۆش','ستاف','خزمەتگوزارییەکان','داواکارییەکان','فریاکەوتن','تاقیگە','فایلەکانی کەیس','پارەدان','نوتیفیکەیشن'];
  final Map<String, bool> moduleEnabled = {
    'نەخۆش':true,'ستاف':true,'خزمەتگوزارییەکان':true,'داواکارییەکان':true,'فریاکەوتن':true,'تاقیگە':true,'فایلەکانی کەیس':true,'پارەدان':true,'نوتیفیکەیشن':true,
  };
  final Map<String, bool> fields = {
    'وێنەی پڕۆفایل': true,'لۆکەیشن': true,'تەمەن': true,'ژمارەی مۆبایل': true,'ئەنجامی تاقیگە': true,'فایلەکانی کەیس': true,'تێبینییە پزیشکییەکان': true,'نوتیفیکەیشن': true,
  };
  final Map<String, bool> adminVisibleFields = {
    'ناوی سیانی': true,'لۆکەیشن': true,'تەمەن': true,'ژمارەی مۆبایل': true,
  };
  final Map<String, bool> permissions = {
    'نەخۆش': true,'پەرستار': true,'دکتۆری نیشتەجێی خولاوە': true,'دکتۆری پسپۆڕ': true,'تاقیگە': true,'ئەدمین': true,'بەڕێوبەر': true,
  };
  final List<RegistrationRequest> registrationRequests = [];
  final List<ServiceConfig> services = [
    ServiceConfig(type: ServiceType.treatment, icon: Icons.medical_services_rounded, titleKu: 'چارەسەرکردن', subtitleKu: 'سەردانی پەرستار یان دکتۆر بەپێی پێویستی حاڵەت.'),
    ServiceConfig(type: ServiceType.care, icon: Icons.healing_rounded, titleKu: 'تەداوی', subtitleKu: 'چاودێری و کارەکانی تەداوی لە ماڵەوە.'),
    ServiceConfig(type: ServiceType.injection, icon: Icons.vaccines_rounded, titleKu: 'دەرزی لێدان', subtitleKu: 'داواکاری دەرزی بە پێی ڕێنمایی پزیشکی.'),
    ServiceConfig(type: ServiceType.cannula, icon: Icons.cable_rounded, titleKu: 'کانیولا دانان', subtitleKu: 'دانانی کانیولا لەلایەن ستافی شارەزا.'),
    ServiceConfig(type: ServiceType.vitals, icon: Icons.monitor_heart_rounded, titleKu: 'پشکنینی نیشانەکانی ژیان', subtitleKu: 'پەستانی خوێن، شەکری خوێن، لێدانی دڵ، ئۆکسجین، هەناسەدان و پلەی گەرمی.'),
    ServiceConfig(type: ServiceType.urinary, icon: Icons.water_drop_outlined, titleKu: 'دانانی سۆندەی میز', subtitleKu: 'لەلایەن ستافی پێوەندیدار.'),
    ServiceConfig(type: ServiceType.ng, icon: Icons.air_rounded, titleKu: 'سۆندەی گەدە لە ڕێگەی لووتەوە', subtitleKu: 'بە پێی داواکاری و ڕێنمایی پزیشک.'),
    ServiceConfig(type: ServiceType.blood, icon: Icons.bloodtype_rounded, titleKu: 'وەرگرتنی خوێن بۆ پشکنین', subtitleKu: 'هەڵبژاردنی چەند پشکنین و ناردنی نموونە بۆ تاقیگە.'),
    ServiceConfig(type: ServiceType.vip, icon: Icons.person_search_rounded, titleKu: 'چاودێری VIP', subtitleKu: 'چاودێری ١٢ یان ٢٤ کاتژمێر بۆ چەند ڕۆژ.'),
    ServiceConfig(type: ServiceType.results, icon: Icons.science_rounded, titleKu: 'ئەنجامی پشکنینەکان', subtitleKu: 'بینینی ئەنجامەکانی تاقیگە و مێژوویان.'),
    ServiceConfig(type: ServiceType.emergency, icon: Icons.emergency_rounded, titleKu: 'فریاکەوتنی خێرا', subtitleKu: 'داواکاریی فریاکەوتن و ئاگادارکردنەوەی بەڕێوبەر و ئەدمین.'),
    ServiceConfig(type: ServiceType.postOp, icon: Icons.local_hospital_rounded, titleKu: 'دوای نەشتەرگەری', subtitleKu: 'چاودێری دوای نەشتەرگەری بە پێی ڕێنمایی پزیشک.'),
  ];

  final List<ServiceRequestRecord> serviceRequests = [];
  final List<CareCase> careCases = [];
  final List<Map<String,String>> labResults = [];
  final List<String> staffWorkNotes = [];
  final List<StaffResponseRecord> staffResponses = [];
  final List<VisitRecord> visits = [];
  final List<PatientWorkRecord> workRecords = [];
  final List<NotificationRecord> notifications = [];
  final List<String> managerAuditLog = [];
  SharedPreferences? _prefs;

  static const int maxStoredRecords = 2000;

  List<T> _cap<T>(List<T> list){
    if(list.length>maxStoredRecords) list.removeRange(0,list.length-maxStoredRecords);
    return list;
  }

  Future<void> _saveOperationalData() async {
    if (_prefs == null) await loadLocalSettings();
    await _prefs!.setString('registrationRequestsData', jsonEncode(_cap(registrationRequests).map(_registrationToJson).toList()));
    await _prefs!.setString('serviceRequestsData', jsonEncode(_cap(serviceRequests).map(_requestToJson).toList()));
    await _prefs!.setString('careCasesData', jsonEncode(_cap(careCases).map(_caseToJson).toList()));
    await _prefs!.setString('labResultsData', jsonEncode(_cap(labResults).toList()));
    await _prefs!.setString('staffWorkNotesData', jsonEncode(_cap(staffWorkNotes).toList()));
    await _prefs!.setString('staffResponsesData', jsonEncode(_cap(staffResponses).map(_staffResponseToJson).toList()));
    await _prefs!.setString('visitsData', jsonEncode(_cap(visits).map(_visitToJson).toList()));
    await _prefs!.setString('workRecordsData', jsonEncode(_cap(workRecords).map(_workToJson).toList()));
    await _prefs!.setString('notificationsData', jsonEncode(_cap(notifications).map(_notificationToJson).toList()));
  }

  Future<void> saveManagerCollections() async {
    if (_prefs == null) await loadLocalSettings();
    await _prefs!.setString('managerCollections', jsonEncode({
      'modules': modules,
      'moduleEnabled': moduleEnabled,
      'chronicDiseaseOptions': chronicDiseaseOptions,
      'fields': fields,
      'adminVisibleFields': adminVisibleFields,
      'permissions': permissions,
      'services': services.map((s)=>{
        'type':s.type.name,'titleKu':s.titleKu,'subtitleKu':s.subtitleKu,'price':s.price,'enabled':s.enabled,
      }).toList(),
    }));
  }

  Future<void> _loadOperationalData() async {
    if (_prefs == null) return;
    List<dynamic> decode(String key){
      final raw=_prefs!.getString(key); if(raw==null||raw.isEmpty) return const [];
      try { final v=jsonDecode(raw); return v is List ? v : const []; } catch(_){ return const []; }
    }
    registrationRequests.addAll(decode('registrationRequestsData').whereType<Map>().map((m)=>_registrationFromJson(Map<String,dynamic>.from(m))));
    serviceRequests.addAll(decode('serviceRequestsData').whereType<Map>().map((m)=>_requestFromJson(Map<String,dynamic>.from(m))));
    careCases.addAll(decode('careCasesData').whereType<Map>().map((m)=>_caseFromJson(Map<String,dynamic>.from(m))));
    labResults.addAll(decode('labResultsData').whereType<Map>().map((m)=>Map<String,String>.from(m.map((k,v)=>MapEntry(k.toString(),v.toString())))));
    staffWorkNotes.addAll(decode('staffWorkNotesData').map((e)=>e.toString()));
    staffResponses.addAll(decode('staffResponsesData').whereType<Map>().map((m)=>_staffResponseFromJson(Map<String,dynamic>.from(m))));
    visits.addAll(decode('visitsData').whereType<Map>().map((m)=>_visitFromJson(Map<String,dynamic>.from(m))));
    workRecords.addAll(decode('workRecordsData').whereType<Map>().map((m)=>_workFromJson(Map<String,dynamic>.from(m))));
    notifications.addAll(decode('notificationsData').whereType<Map>().map((m)=>_notificationFromJson(Map<String,dynamic>.from(m))));
    _cap(registrationRequests); _cap(serviceRequests); _cap(careCases); _cap(labResults); _cap(staffWorkNotes); _cap(staffResponses); _cap(visits); _cap(workRecords); _cap(notifications);
  }


  Future<void> loadLocalSettings() async {
    _prefs = await SharedPreferences.getInstance();
    patientEnabled = _prefs!.getBool('patientEnabled') ?? patientEnabled;
    staffEnabled = _prefs!.getBool('staffEnabled') ?? staffEnabled;
    emergencyEnabled = _prefs!.getBool('emergencyEnabled') ?? emergencyEnabled;
    labResultsEnabled = _prefs!.getBool('labResultsEnabled') ?? labResultsEnabled;
    caseFilesEnabled = _prefs!.getBool('caseFilesEnabled') ?? caseFilesEnabled;
    notificationsEnabled = _prefs!.getBool('notificationsEnabled') ?? notificationsEnabled;
    cashPaymentEnabled = _prefs!.getBool('cashPaymentEnabled') ?? cashPaymentEnabled;
    autoStaffAssignment = _prefs!.getBool('autoStaffAssignment') ?? autoStaffAssignment;
    managerEmergencyApproval = _prefs!.getBool('managerEmergencyApproval') ?? managerEmergencyApproval;
    minimumPatientAge = _prefs!.getInt('minimumPatientAge') ?? minimumPatientAge;
    minimumBookingHours = _prefs!.getInt('minimumBookingHours') ?? minimumBookingHours;

    final savedModules = _prefs!.getStringList('moduleEnabledKeys');
    if (savedModules != null) {
      for (final item in savedModules) {
        final parts = item.split('::');
        if (parts.length == 2) moduleEnabled[parts[0]] = parts[1] == 'true';
      }
    }
    final savedServices = _prefs!.getString('serviceEnabled');
    if (savedServices != null) {
      final data = jsonDecode(savedServices);
      if (data is Map) {
        for (final service in services) {
          final value = data[service.type.name];
          if (value is bool) service.enabled = value;
        }
      }
    }
    final savedAdminFields = _prefs!.getString('adminVisibleFields');
    if (savedAdminFields != null) {
      final data = jsonDecode(savedAdminFields);
      if (data is Map) {
        for (final entry in data.entries) {
          if (entry.value is bool) adminVisibleFields[entry.key.toString()] = entry.value as bool;
        }
      }
    }
    final savedCollections = _prefs!.getString('managerCollections');
    if (savedCollections != null) {
      try {
        final data = jsonDecode(savedCollections);
        if (data is Map) {
          if (data['modules'] is List) { modules..clear()..addAll(List<String>.from(data['modules'])); }
          if (data['moduleEnabled'] is Map) { moduleEnabled..clear()..addAll(Map<String,bool>.from((data['moduleEnabled'] as Map).map((k,v)=>MapEntry(k.toString(),v==true)))); }
          if (data['chronicDiseaseOptions'] is List) { chronicDiseaseOptions..clear()..addAll(List<String>.from(data['chronicDiseaseOptions'])); }
          if (data['fields'] is Map) { fields..clear()..addAll(Map<String,bool>.from((data['fields'] as Map).map((k,v)=>MapEntry(k.toString(),v==true)))); }
          if (data['adminVisibleFields'] is Map) { adminVisibleFields..clear()..addAll(Map<String,bool>.from((data['adminVisibleFields'] as Map).map((k,v)=>MapEntry(k.toString(),v==true)))); }
          if (data['permissions'] is Map) { permissions..clear()..addAll(Map<String,bool>.from((data['permissions'] as Map).map((k,v)=>MapEntry(k.toString(),v==true)))); }
          if (data['services'] is List) {
            for (final raw in data['services']) {
              if (raw is! Map) continue;
              final type=_serviceType('${raw['type']??''}');
              final title='${raw['titleKu']??''}';
              ServiceConfig? target;
              for (final existing in services) {
                if (type==ServiceType.custom ? (existing.type==ServiceType.custom && existing.titleKu==title) : existing.type==type) { target=existing; break; }
              }
              target ??= ServiceConfig(type:type,icon:Icons.medical_services_outlined,titleKu:title,subtitleKu:'${raw['subtitleKu']??''}');
              if (!services.contains(target)) services.add(target);
              target.titleKu=title; target.subtitleKu='${raw['subtitleKu']??''}'; target.price=(raw['price'] is num)?(raw['price'] as num).toDouble():0; target.enabled=raw['enabled']!=false;
            }
          }
        }
      } catch (_) {}
    }
    final savedAudit = _prefs!.getStringList('managerAuditLog');
    if (savedAudit != null) managerAuditLog.addAll(savedAudit.take(maxStoredRecords));
    await _loadOperationalData();
  }

  Future<void> _saveBool(String key, bool value) async {
    await _prefs?.setBool(key, value);
  }

  Future<void> saveManagerSetting(String key, Object value, {String? audit}) async {
    if (_prefs == null) await loadLocalSettings();
    if (value is bool) await _prefs!.setBool(key, value);
    if (value is int) await _prefs!.setInt(key, value);
    if (audit != null) {
      managerAuditLog.add('${DateTime.now().toIso8601String()} — $audit');
      if (managerAuditLog.length > maxStoredRecords) managerAuditLog.removeAt(0);
      await _prefs!.setStringList('managerAuditLog', managerAuditLog);
    }
    notify();
  }

  Future<void> saveModuleState(String key, bool value) async {
    if (_prefs == null) await loadLocalSettings();
    moduleEnabled[key] = value;
    await _prefs!.setStringList(
      'moduleEnabledKeys',
      moduleEnabled.entries.map((e) => '${e.key}::${e.value}').toList(),
    );
    notify();
  }

  Future<void> saveServiceState(ServiceConfig service, bool value) async {
    if (_prefs == null) await loadLocalSettings();
    service.enabled = value;
    await _prefs!.setString(
      'serviceEnabled',
      jsonEncode({for (final s in services) s.type.name: s.enabled}),
    );
    notify();
  }

  Future<void> saveAdminFieldState(String key, bool value) async {
    if (_prefs == null) await loadLocalSettings();
    adminVisibleFields[key] = value;
    await _prefs!.setString('adminVisibleFields', jsonEncode(adminVisibleFields));
    notify();
  }

  void addServiceRequest(ServiceRequestRecord r){_cap(serviceRequests..add(r));_saveOperationalData(); if (BackendConfig.enabled) { VitarinBackend.saveServiceRequest(id:r.id, data:_requestToJson(r)); } notify();}
  void updateServiceRequest(ServiceRequestRecord r, RequestStatus status){r.status=status;_saveOperationalData(); if (BackendConfig.enabled) { VitarinBackend.saveDocument(collection:'serviceRequests', id:r.id, data:{'status':status.name}); } notify();}
  void assignServiceRequest(ServiceRequestRecord r, String staff){
    final index=serviceRequests.indexOf(r); if(index<0 || staff.trim().isEmpty)return;
    if (r.status == RequestStatus.completed || r.status == RequestStatus.cancelled) return;
    final minutes = r.doctorNeeded ? 15 : 20;
    final deadline=DateTime.now().add(Duration(minutes:minutes));
    serviceRequests[index] = ServiceRequestRecord(
      id:r.id, patientName:r.patientName, serviceType:r.serviceType, serviceTitle:r.serviceTitle,
      dateTime:r.dateTime, location:r.location, locationNote:r.locationNote, notes:r.notes,
      doctorNeeded:r.doctorNeeded, requestedServices:r.requestedServices, assignedStaff:staff, status:RequestStatus.assigned,
      staffResponseDeadline:deadline, cashAmount:r.cashAmount, cashNote:r.cashNote);
    final record = serviceRequests[index];
    record.staffResponseDeadline=deadline;
    _cap(staffResponses..add(StaffResponseRecord(requestId:r.id, staffName:staff, sentAt:DateTime.now())));
    _cap(notifications..add(NotificationRecord(title:'داواکارییەکی نوێ',body:'داواکارییەک بۆ $staff نێردراوە.',target:staff)));
    _saveOperationalData(); notify();
  }
  void recordCash(ServiceRequestRecord r,double amount,String note){r.cashAmount=amount;r.cashNote=note;_saveOperationalData();notify();}

  void processWorkflowDeadlines() {
    final now = DateTime.now();
    bool changed = false;
    for (final r in serviceRequests) {
      if (r.status == RequestStatus.assigned && r.staffResponseDeadline != null && r.staffResponseDeadline!.isBefore(now)) {
        final isDoctor = r.doctorNeeded;
        r.status = RequestStatus.cancelled;
        r.staffResponse = isDoctor ? 'دکتۆر لە ١٥ خولەکدا وەڵامی نەدا' : 'پەرستار لە ٢٠ خولەکدا وەڵامی نەدا';
        addNotification(NotificationRecord(
          title: 'داواکاری بەخۆکار ڕەتکرایەوە',
          body: r.staffResponse,
          target: 'بەڕێوبەر و ئەدمین',
        ));
        changed = true;
      }
    }
    for (final v in visits) {
      if (v.endedAt == null && v.startedAt.add(const Duration(minutes: 15)).isBefore(now)) {
        v.endedAt = v.startedAt.add(const Duration(minutes: 15));
        v.autoClosed = true;
        changed = true;
      }
    }
    if (changed) {
      _saveOperationalData();
      notify();
    }
  }

  bool isBookingTimeValid(DateTime requested) =>
      requested.isAfter(DateTime.now().add(Duration(hours: minimumBookingHours)).subtract(const Duration(seconds: 30)));

  void notify(){notifyListeners();}
  void toggleService(ServiceConfig s, bool value){saveServiceState(s, value);}
  void addRequest(RegistrationRequest r){_cap(registrationRequests..add(r));_saveOperationalData(); notify();}
  Future<void> setRequestStatus(RegistrationRequest r, RegistrationStatus status) async {
    if (BackendConfig.enabled && VitarinAuthService.auth.currentUser != null && (status == RegistrationStatus.approved || status == RegistrationStatus.rejected)) {
      await VitarinBackend.reviewRegistration(registrationId: r.id, approve: status == RegistrationStatus.approved);
    }
    r.status = status;
    _saveOperationalData();
    notify();
  }
  void addNotification(NotificationRecord n){if(!notificationsEnabled)return;_cap(notifications..add(n));_saveOperationalData();notify();}
  void markNotificationRead(NotificationRecord n){n.read=true;_saveOperationalData();notify();}
  void addWorkRecord(PatientWorkRecord r){_cap(workRecords..add(r));_saveOperationalData();notify();}
  void addStaffResponse(StaffResponseRecord r){_cap(staffResponses..add(r));_saveOperationalData();notify();}
  void updateStaffResponse(String requestId, String staffName, String response, {DateTime? acceptedAt}) {
    StaffResponseRecord? found;
    for (final item in staffResponses.reversed) {
      if (item.requestId == requestId && item.staffName == staffName) { found = item; break; }
    }
    if (found != null) {
      found.response = response;
      if (acceptedAt != null) found.acceptedAt = acceptedAt;
    } else {
      staffResponses.add(StaffResponseRecord(requestId: requestId, staffName: staffName, sentAt: DateTime.now(), acceptedAt: acceptedAt, response: response));
      _cap(staffResponses);
    }
    _saveOperationalData();
    notify();
  }
  void addVisit(VisitRecord r){_cap(visits..add(r));_saveOperationalData();notify();}
  void addCareCase(CareCase r){_cap(careCases..add(r));_saveOperationalData();notify();}
  void addLabResult(Map<String,String> r){_cap(labResults..add(Map<String,String>.from(r)));_saveOperationalData();notify();}
  void addStaffWorkNote(String note){_cap(staffWorkNotes..add(note));_saveOperationalData();notify();}
}
final vitarinConfig = VitarinConfig();

class VitarinApp extends StatefulWidget {
  const VitarinApp({super.key});

  static const teal = Color(0xFF087A7D);
  static const green = Color(0xFF49A83A);

  @override
  State<VitarinApp> createState() => _VitarinAppState();
}

class _VitarinAppState extends State<VitarinApp> {
  AppLanguage language = AppLanguage.kurdish;
  FontChoice font = FontChoice.kufi;
  Timer? _workflowTimer;

  @override
  void initState() {
    super.initState();
    _workflowTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      vitarinConfig.processWorkflowDeadlines();
    });
  }

  @override
  void dispose() {
    _workflowTimer?.cancel();
    super.dispose();
  }

  void setLanguage(AppLanguage value) => setState(() => language = value);
  void setFont(FontChoice value) => setState(() => font = value);

  String get fontFamily {
    switch (font) {
      case FontChoice.amiri
        return 'Amiri';
      case FontChoice.sans
        return 'DejaVuSans';
      case FontChoice.kufi
        return 'NotoKufiArabic';
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = language != AppLanguage.english;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ڤیتارین',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: fontFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: VitarinApp.teal,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7FBFA),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF7FBFA),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: Color(0xFF123E4A),
          ),
          iconTheme: IconThemeData(color: Color(0xFF123E4A)),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
            side: BorderSide(color: Color(0xFFE1ECE9)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(17)),
            borderSide: BorderSide(color: Color(0xFFDCE9E6)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(17)),
            borderSide: BorderSide(color: Color(0xFFDCE9E6)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(17)),
            borderSide: BorderSide(color: VitarinApp.teal, width: 1.5),
          ),
          labelStyle: TextStyle(color: Color(0xFF557177)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
            side: const BorderSide(color: Color(0xFFCFE1DD)),
            textStyle: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
      home: SplashPage(
        language: language,
        onLanguageChanged: setLanguage,
        onFontChanged: setFont,
        font: font,
        rtl: rtl,
      ),
    );
  }
}

class SplashPage extends StatefulWidget {
  final AppLanguage language;
  final FontChoice font;
  final bool rtl;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<FontChoice> onFontChanged;

  const SplashPage({
    super.key,
    required this.language,
    required this.font,
    required this.rtl,
    required this.onLanguageChanged,
    required this.onFontChanged,
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => RegistrationPage(
            language: widget.language,
            onLanguageChanged: widget.onLanguageChanged,
            onFontChanged: widget.onFontChanged,
            font: widget.font,
          ),
          transitionDuration: const Duration(milliseconds: 500),
          transitionsBuilder: (_, animation, __, child) => FadeTransition(
            opacity: animation,
            child: child,
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF7FCFB), Color(0xFFEAF7F4)],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(top: -90, left: -70, child: _SplashOrb(size: 230, opacity: .09)),
              Positioned(bottom: -100, right: -70, child: _SplashOrb(size: 260, opacity: .08)),
              Center(
                child: FadeTransition(
                  opacity: _fade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 190,
                        height: 190,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(.92),
                          borderRadius: BorderRadius.circular(54),
                          boxShadow: const [
                            BoxShadow(color: Color(0x19087A7D), blurRadius: 34, offset: Offset(0, 18)),
                          ],
                        ),
                        child: Image.asset('assets/images/vitarin_logo.png', fit: BoxFit.contain),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'ڤیتارین',
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: Color(0xFF123E4A)),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'کۆمەڵگەی چاودێری و تەندروستی',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF5A777B)),;
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplashOrb extends StatelessWidget {
  final double size;
  final double opacity;
  const _SplashOrb({required this.size, required this.opacity});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: VitarinApp.teal.withOpacity(opacity),
    ),
  );
}

class RegistrationPage extends StatefulWidget {
  final AppLanguage language;
  final FontChoice font;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<FontChoice> onFontChanged;
  final bool rtl;

  const RegistrationPage({
    super.key,
    required this.language,
    required this.onLanguageChanged,
    required this.onFontChanged,
    required this.rtl,
    required this. font,
});


  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  String t(String ku, String ar, String en) {
    switch (widget.language) {
      case AppLanguage.kurdish
        return ku;
      case AppLanguage.arabic
        return ar;
      case AppLanguage.english
        return en;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = widget.language != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5FAF9),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: -100,
                left: rtl ? null : -90,
                right: rtl ? -90 : null,
                child: Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: VitarinApp.teal.withOpacity(.10),
                  ),
                ),
              ),
              Positioned(
                bottom: -120,
                right: rtl ? null : -80,
                left: rtl ? -80 : null,
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF4BAF9E).withOpacity(.09),
                  ),
                ),
              ),
              ListView(
                padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PopupMenuButton<FontChoice>(
                        tooltip: t('فۆنت', 'الخط', 'Font'),
                        icon: const Icon(Icons.text_fields_rounded),
                        onSelected: widget.onFontChanged,
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: FontChoice.kufi, child: Text('Noto Kufi')),
                          PopupMenuItem(value: FontChoice.amiri, child: Text('Amiri')),
                          PopupMenuItem(value: FontChoice.sans, child: Text('Sans')),
                        ],
                      ),
                      PopupMenuButton<AppLanguage>(
                        tooltip: t('زمان', 'اللغة', 'Language'),
                        icon: const Icon(Icons.language_rounded),
                        onSelected: widget.onLanguageChanged,
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')),
                          PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')),
                          PopupMenuItem(value: AppLanguage.english, child: Text('English')),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      width: 142,
                      height: 142,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(42),
                        boxShadow: [
                          BoxShadow(
                            color: VitarinApp.teal.withOpacity(.12),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Image.asset('assets/images/vitarin_logo.png', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    t('بەخێربێیت بۆ ڤیتارین', 'مرحباً بك في ڤیتارین', 'Welcome to Vitarin'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF123E4A),
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    t('کۆمەڵگەی چاودێری و تەندروستی', 'مجتمع الرعاية والصحة', 'Healthcare and care community'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 34),
                  _GatewayCard(
                    icon: Icons.person_add_alt_1_rounded,
                    title: t('هەژمارێکی نوێ دروست بکە', 'إنشاء حساب جديد', 'Create a new account'),
                    subtitle: t(
                      'ئەگەر یەکەم جارە ڤیتارین بەکاردەهێنیت، لێرەوە دەست پێ بکە.',
                      'إذا كنت تستخدم ڤیتارین للمرة الأولى، ابدأ من هنا.',
                      'If you are new to Vitarin, start here.',
                    ),
                    filled: false,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AccountCreationPage(
                          language: widget.language,
                          onLanguageChanged: widget.onLanguageChanged,
                          onFontChanged: widget.onFontChanged,
                          font: widget.font,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  _GatewayCard(
                    icon: Icons.login_rounded,
                    title: t('هەژمارم هەیە', 'لدي حساب بالفعل', 'I already have an account'),
                    subtitle: t(
                      'ئەگەر هەژمارت هەیە و پەسەندکراوە، لێرەوە بچۆ ژوورەوە.',
                      'إذا كان لديك حساب تمت الموافقة عليه، ادخل من هنا.',
                      'If your account is already approved, sign in here.',
                    ),
                    filled: true,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ExistingAccountPage(
                          language: widget.language,
                          onLanguageChanged: widget.onLanguageChanged,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.82),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFD8EAE6)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.verified_user_outlined, color: VitarinApp.teal),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            t(
                              'هەموو هەژمارێک پێش چوونەژوورەوە پێویستی بە پشکنین و پەسەندکردن هەیە.',
                              'يجب التحقق من كل حساب والموافقة عليه قبل الدخول.',
                              'Every account must be reviewed and approved before access.',
                            ),
                            style: const TextStyle(fontSize: 12.5, height: 1.55, color: Color(0xFF35545A)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('پاراستنی زانیارییەکانمان یەکێکە لە بنەما سەرەکییەکانی ڤیتارین.', 'حماية معلوماتك من مبادئ ڤیتارین الأساسية.', 'Protecting your information is one of Vitarin’s core principles.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, color: Colors.black45, height: 1.5),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GatewayCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool filled;
  final VoidCallback onTap;

  const _GatewayCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = filled ? const Color(0xFF0A7E80) : Colors.white;
    final titleColor = filled ? Colors.white : const Color(0xFF123E4A);
    final subColor = filled ? Colors.white.withOpacity(.82) : const Color(0xFF61767A);
    final iconBg = filled ? Colors.white.withOpacity(.14) : const Color(0xFFE9F6F4);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(25),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: filled ? Colors.transparent : const Color(0xFFD8EAE6)),
            boxShadow: [
              BoxShadow(
                color: filled ? const Color(0xFF0A7E80).withOpacity(.22) : Colors.black.withOpacity(.05),
                blurRadius: filled ? 22 : 14,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(18)),
                child: Icon(icon, color: filled ? Colors.white : VitarinApp.teal, size: 29),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: titleColor, height: 1.3)),
                    const SizedBox(height: 5),
                    Text(subtitle, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: subColor, height: 1.55)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: filled ? Colors.white.withOpacity(.14) : const Color(0xFFE9F6F4),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.arrow_forward_rounded, color: filled ? Colors.white : VitarinApp.teal),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ExistingAccountPage extends StatelessWidget {
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;

  const ExistingAccountPage({super.key, required this.language, required this.onLanguageChanged});

  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final rtl = language != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('هەژمارم هەیە', 'لدي حساب بالفعل', 'I already have an account')),
          centerTitle: true,
          actions: [
            PopupMenuButton<AppLanguage>(
              tooltip: t('زمان', 'اللغة', 'Language'),
              icon: const Icon(Icons.language_rounded),
              onSelected: onLanguageChanged,
              itemBuilder: (_) => const [
                PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')),
                PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')),
                PopupMenuItem(value: AppLanguage.english, child: Text('English')),
              ],
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 10),
            Text(t('جۆری هەژمارەکەت هەڵبژێرە', 'اختر نوع حسابك', 'Choose your account type'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Color(0xFF123E4A))),
            const SizedBox(height: 8),
            Text(t('بۆ چوونەژوورەوە، جۆری هەژمارەکەت دیاری بکە.', 'حدد نوع حسابك للمتابعة.', 'Select your account type to continue.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, height: 1.5)),
            const SizedBox(height: 28),
            _GatewayCard(
              icon: Icons.person_rounded,
              title: t('هەژماری نەخۆش', 'حساب المريض', 'Patient account'),
              subtitle: t('چوونەژوورەوە بۆ بەکارهێنانی خزمەتگوزارییەکانی ڤیتارین.', 'الدخول لاستخدام خدمات ڤیتارین.', 'Sign in to use Vitarin services.'),
              filled: false,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PatientLoginPage(language: language))),
            ),
            const SizedBox(height: 15),
            _GatewayCard(
              icon: Icons.medical_services_rounded,
              title: t('هەژماری ستاف', 'حساب الموظف', 'Staff account'),
              subtitle: t('پەرستار، پزیشک، تاقیگە و بەڕێوەبردن.', 'للممرض والطبيب والمختبر والإدارة.', 'Nurses, doctors, laboratory and management.'),
              filled: true,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StaffRolePage(language: language, onLanguageChanged: onLanguageChanged))),
            ),
          ],
        ),
      ),
    );
  }
}

class PatientLoginPage extends StatefulWidget {
  final AppLanguage language;
  const PatientLoginPage({super.key, required this.language});
  @override
  State<PatientLoginPage> createState() => _PatientLoginPageState();
}

class _PatientLoginPageState extends State<PatientLoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool loading = false;
  String t(String ku, String ar, String en) => widget.language == AppLanguage.kurdish ? ku : widget.language == AppLanguage.arabic ? ar : en;

  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }

  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('تکایە ئیمەیڵ و وشەی نهێنی بنووسە.', 'يرجى إدخال البريد وكلمة المرور.', 'Enter your email and password.'))));
      return;
    }
    setState(() => loading = true);
    try {
      await VitarinAuthService.signInWithEmailPassword(email.text.trim(), password.text);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('بە سەرکەوتوویی چوویتە ژوورەوە.', 'تم تسجيل الدخول بنجاح.', 'Signed in successfully.'))));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('نەتوانرا بچیتە ژوورەوە. دڵنیابە لە زانیارییەکانت و پەسەندکرانی هەژمارەکەت.', 'تعذر تسجيل الدخول. تحقق من البيانات ومن الموافقة على الحساب.', 'Sign-in failed. Check your details and account approval.'))));
    } finally { if (mounted) setState(() => loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = widget.language != AppLanguage.english;
    InputDecoration dec(String label, IconData icon) => InputDecoration(labelText: label, prefixIcon: Icon(icon, color: VitarinApp.teal), filled: true, fillColor: const Color(0xFFF8FBFA), border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: BorderSide.none));
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(t('چوونەژوورەوەی نەخۆش', 'دخول المريض', 'Patient sign in')), centerTitle: true),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const SizedBox(height: 15),
          Center(child: Container(width: 104, height: 104, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30), boxShadow: [BoxShadow(color: VitarinApp.teal.withOpacity(.12), blurRadius: 22, offset: const Offset(0, 8))]), child: Image.asset('assets/images/vitarin_logo.png'))),
          const SizedBox(height: 25),
          Text(t('بەخێربێیتەوە', 'مرحباً بعودتك', 'Welcome back'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, color: Color(0xFF123E4A))),
          const SizedBox(height: 7),
          Text(t('بۆ چوونەژوورەوە زانیارییەکانی هەژمارەکەت بنووسە.', 'أدخل بيانات حسابك لتسجيل الدخول.', 'Enter your account details to sign in.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
          const SizedBox(height: 28),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: dec(t('ئیمەیڵ', 'البريد الإلكتروني', 'Email'), Icons.alternate_email)),
          const SizedBox(height: 13),
          TextField(controller: password, obscureText: true, decoration: dec(t('وشەی نهێنی', 'كلمة المرور', 'Password'), Icons.lock_outline_rounded)),
          const SizedBox(height: 22),
          SizedBox(height: 54, child: FilledButton.icon(onPressed: loading ? null : login, icon: const Icon(Icons.login_rounded), label: Text(loading ? t('چاوەڕوان بە...', 'جارٍ المعالجة...', 'Please wait...') : t('چوونەژوورەوە', 'تسجيل الدخول', 'Sign in')))),
        ]),
      ),
    );
  }
}

class AccountCreationPage extends StatefulWidget {
  final AppLanguage language;
  final FontChoice font;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<FontChoice> onFontChanged;

  const AccountCreationPage({
    super.key,
    required this.language,
    required this.onLanguageChanged,
    required this.onFontChanged,
    required this.font,
  });

  @override
  State<AccountCreationPage> createState() => _AccountCreationPageState();
}

class _AccountCreationPageState extends State<AccountCreationPage> {
  AppLanguage get lang => widget.language;

  String t(String ku, String ar, String en) {
    switch (lang) {
      case AppLanguage.kurdish
        return ku;
      case AppLanguage.arabic
        return ar;
      case AppLanguage.english
        return en;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = lang != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: Text(t('دروستکردنی هەژماری نوێ', 'إنشاء حساب جديد', 'Create a new account')),
          centerTitle: true,
          actions: [
            PopupMenuButton<FontChoice>(
              tooltip: t('فۆنت', 'الخط', 'Font'),
              icon: const Icon(Icons.text_fields_rounded),
              onSelected: widget.onFontChanged,
              itemBuilder: (_) => const [
                PopupMenuItem(value: FontChoice.kufi, child: Text('Noto Kufi')),
                PopupMenuItem(value: FontChoice.amiri, child: Text('Amiri')),
                PopupMenuItem(value: FontChoice.sans, child: Text('Sans')),
              ],
            ),
            PopupMenuButton<AppLanguage>(
              tooltip: t('زمان', 'اللغة', 'Language'),
              icon: const Icon(Icons.language_rounded),
              onSelected: widget.onLanguageChanged,
              itemBuilder: (_) => const [
                PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')),
                PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')),
                PopupMenuItem(value: AppLanguage.english, child: Text('English')),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 30),
            children: [
              Image.asset('assets/images/vitarin_logo.png', height: 145),
              const SizedBox(height: 8),
              Text(
                t('دروستکردنی هەژماری نوێ', 'إنشاء حساب جديد', 'Create a new account'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: VitarinApp.teal),
              ),
              const SizedBox(height: 8),
              Text(
                t('بۆ دەستپێکردن، جۆری هەژمارت هەڵبژێرە.', 'للبدء، اختر نوع الحساب.', 'Choose your account type to get started.'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Colors.black54),
              ),
              const SizedBox(height: 26),
              _AccountTypeCard(
                icon: Icons.person_rounded,
                title: t('نەخۆش', 'مريض', 'Patient'),
                subtitle: t('بۆ داواکاری خزمەتگوزارییە تەندروستییەکان لە ماڵەوە.', 'لطلب خدمات الرعاية الصحية المنزلية.', 'For home healthcare service requests.'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PatientRegistrationPage(
                  language: lang,
                  onLanguageChanged: widget.onLanguageChanged,
                  onFontChanged: widget.onFontChanged,
                  font: widget.font,
                ))),
              ),
              const SizedBox(height: 16),
              _AccountTypeCard(
                icon: Icons.medical_services_rounded,
                title: t('ستاف', 'الطاقم', 'Staff'),
                subtitle: t('بۆ پەرستار، پزیشک، تاقیگە و بەڕێوەبردن.', 'للممرض والطبيب والمختبر والإدارة.', 'For nurses, doctors, laboratory and management.'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffRolePage(language: lang, onLanguageChanged: widget.onLanguageChanged))),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3FAF8),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD8EEEA)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_user_outlined, color: VitarinApp.teal),
                    const SizedBox(width: 10),
                    Expanded(child: Text(t(
                      'هەموو هەژمارێک پێش چوونەژوورەوە پێویستی بە پشکنین و پەسەندکردن هەیە.',
                      'يجب التحقق من كل حساب والموافقة عليه قبل الدخول.',
                      'Every account must be reviewed and approved before access.',
                    ), style: const TextStyle(fontSize: 12.5))),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class PatientRegistrationPage extends StatefulWidget {
  final AppLanguage language;
  final FontChoice font;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final ValueChanged<FontChoice> onFontChanged;

  const PatientRegistrationPage({
    super.key,
    required this.language,
    required this.onLanguageChanged,
    required this.onFontChanged,
    required this.font,
  });

  @override
  State<PatientRegistrationPage> createState() => _PatientRegistrationPageState();
}

class _PatientRegistrationPageState extends State<PatientRegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _age = TextEditingController();
  final _location = TextEditingController();
  String? gender;
  bool useGoogle = false;
  bool agreed = false;
  XFile? profilePhoto;
  bool? hasChronicDisease;
  final List<String> selectedChronicDiseases = [];
  final chronicNote = TextEditingController();

  String t(String ku, String ar, String en) {
    switch (widget.language) {
      case AppLanguage.kurdish: return ku;
      case AppLanguage.arabic: return ar;
      case AppLanguage.english: return en;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _age.dispose();
    _location.dispose();
    chronicNote.dispose();
    super.dispose();
  }

  InputDecoration decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: VitarinApp.teal),
      filled: true,
      fillColor: const Color(0xFFF8FBFA),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFE0EBE8))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: VitarinApp.teal, width: 1.5)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.redAccent)),
      focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Colors.redAccent, width: 1.5)),
    );
  }

  void submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!agreed) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t(
        'پشتڕاست بکە کە ڕازیت بە مەرجەکان.',
        'يرجى تأكيد الموافقة على الشروط.',
        'Please confirm that you agree to the terms.',
      ))));
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PatientRegistrationReviewPage(
      language: widget.language,
      profilePhotoPath: profilePhoto?.path,
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      email: useGoogle ? t('هەژماری گووگڵ', 'حساب Google', 'Google account') : _email.text.trim(),
      password: useGoogle ? null : _password.text,
      useGoogle: useGoogle,
      age: _age.text.trim(),
      gender: gender!,
      location: _location.text.trim(),
      hasChronicDisease: hasChronicDisease ?? false,
      chronicDiseases: List.of(selectedChronicDiseases),
      chronicNote: chronicNote.text.trim(),
      onLanguageChanged: widget.onLanguageChanged,
    )));
  }

  @override
  Widget build(BuildContext context) {
    final rtl = widget.language != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('خۆتۆمارکردنی نەخۆش', 'تسجيل المريض', 'Patient registration')),
          centerTitle: true,
          actions: [
            PopupMenuButton<AppLanguage>(
              icon: const Icon(Icons.language_rounded),
              onSelected: widget.onLanguageChanged,
              itemBuilder: (_) => const [
                PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')),
                PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')),
                PopupMenuItem(value: AppLanguage.english, child: Text('English')),
              ],
            ),
            PopupMenuButton<FontChoice>(
              icon: const Icon(Icons.text_fields_rounded),
              onSelected: widget.onFontChanged,
              itemBuilder: (_) => const [
                PopupMenuItem(value: FontChoice.kufi, child: Text('Noto Kufi')),
                PopupMenuItem(value: FontChoice.amiri, child: Text('Amiri')),
                PopupMenuItem(value: FontChoice.sans, child: Text('Sans')),
              ],
            ),
          ],
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 36),
            children: [
              Center(
                child: GestureDetector(
                  onTap: () async {
                    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82, maxWidth: 900);
                    if (picked != null && mounted) setState(() => profilePhoto = picked);
                  },
                  child: Column(children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: const Color(0xFFEAF7F4),
                      backgroundImage: profilePhoto == null ? null : FileImage(File(profilePhoto!.path)),
                      child: profilePhoto == null ? const Icon(Icons.add_a_photo_rounded, size: 34, color: VitarinApp.teal) : null,
                    ),
                    const SizedBox(height: 8),
                    Text(t('وێنەی پڕۆفایلی خۆت زیاد بکە', 'أضف صورة ملفك الشخصي', 'Add your profile photo'), style: const TextStyle(fontWeight: FontWeight.w700, color: VitarinApp.teal)),;
                  ]),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFF0FAF7), Color(0xFFF8FCFB)]),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFD8EEEA)),
                ),
                child: Row(children: [
                  Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.person_add_alt_1_rounded, color: VitarinApp.teal)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t('پڕکردنەوەی زانیاری نەخۆش', 'إدخال بيانات المريض', 'Patient information'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: VitarinApp.teal))),
                ]),
              ),
              const SizedBox(height: 22),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: decoration(t('ناوی سیانی نەخۆش', 'الاسم الثلاثي للمريض', 'Patient full name'), Icons.person_outline),
                validator: (v) => (v == null || v.trim().length < 3) ? t('ناوی سیانی بە دروستی بنووسە.', 'أدخل الاسم الثلاثي بشكل صحيح.', 'Enter the full name correctly.') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: decoration(t('ژمارەی مۆبایل', 'رقم الهاتف', 'Mobile number'), Icons.phone_outlined, hint: t('ژمارەی مۆبایل', 'رقم الهاتف', 'Mobile number')),
                validator: (v) => (v == null || v.trim().length < 7) ? t('ژمارەی مۆبایل پێویستە.', 'رقم الهاتف مطلوب.', 'A valid mobile number is required.') : null,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFF3FAF8), borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFD8EEEA))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(t('هەژماری چوونەژوورەوە', 'حساب تسجيل الدخول', 'Sign-in account'), style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  SegmentedButton<bool>(
                    segments: [
                      ButtonSegment(value: false, label: Text(t('ئیمەیڵ', 'البريد الإلكتروني', 'Email')), icon: const Icon(Icons.email_outlined)),
                      ButtonSegment(value: true, label: Text(t('گووگڵ', 'Google', 'Google')), icon: const Icon(Icons.account_circle_outlined)),
                    ],
                    selected: {useGoogle},
                    onSelectionChanged: (s) => setState(() => useGoogle = s.first),
                  ),
                  if (!useGoogle) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: decoration(t('ئیمەیڵ', 'البريد الإلكتروني', 'Email'), Icons.alternate_email),
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value) ? null : t('ئیمەیڵێکی دروست بنووسە.', 'أدخل بريداً إلكترونياً صحيحاً.', 'Enter a valid email.');
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _password,
                      obscureText: true,
                      decoration: decoration(t('وشەی نهێنی', 'كلمة المرور', 'Password'), Icons.lock_outline),
                      validator: (v) => (v == null || v.length < 8) ? t('وشەی نهێنی دەبێت لانیکەم ٨ پیت بێت.', 'يجب أن تتكون كلمة المرور من 8 أحرف على الأقل.', 'Password must be at least 8 characters.') : null,
                    ),
                  ] else
                    Padding(padding: const EdgeInsets.only(top: 12), child: Text(t('بە هەژماری گووگڵ دروست دەکرێت؛ وشەی نهێنی پێویست نییە.', 'سيتم إنشاء الحساب باستخدام Google ولا تحتاج إلى كلمة مرور.', 'The account will be created with Google; no password is required.'), style: const TextStyle(color: Colors.black54))),
                ]),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: TextFormField(controller: _age, keyboardType: TextInputType.number, decoration: decoration(t('تەمەن', 'العمر', 'Age'), Icons.cake_outlined), validator: (v) { final n = int.tryParse(v?.trim() ?? ''); return n == null || n < vitarinConfig.minimumPatientAge || n > 120 ? t('تەمەن دەبێت لە ${vitarinConfig.minimumPatientAge} ساڵ کەمتر نەبێت.', 'يجب ألا يقل العمر عن ${vitarinConfig.minimumPatientAge} سنة.', 'Age must be at least ${vitarinConfig.minimumPatientAge} years.') : null; })),
                const SizedBox(width: 12),
                Expanded(child: DropdownButtonFormField<String>(value: gender, decoration: decoration(t('ڕەگەز', 'الجنس', 'Gender'), Icons.wc_outlined), items: [DropdownMenuItem(value: 'male', child: Text(t('نێر', 'ذكر', 'Male'))), DropdownMenuItem(value: 'female', child: Text(t('مێ', 'أنثى', 'Female')))], onChanged: (v) => setState(() => gender = v), validator: (v) => v == null ? t('ڕەگەز هەڵبژێرە.', 'اختر الجنس.', 'Select gender.') : null)),
              ]),
              const SizedBox(height: 14),
              TextFormField(
                controller: _location,
                maxLines: 2,
                decoration: decoration(t('لۆکەیشن / شوێنی نیشتەجێبوون', 'الموقع / مكان السكن', 'Location / residence'), Icons.location_on_outlined, hint: t('شوێنەکەت بنووسە', 'أدخل موقعك', 'Enter your location')),
                validator: (v) => (v == null || v.trim().length < 3) ? t('لۆکەیشن پێویستە.', 'الموقع مطلوب.', 'Location is required.') : null,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('لە قۆناغی داهاتوودا دیاریکردنی لۆکەیشن بە نەخشە زیاد دەکرێت.', 'سيتم إضافة تحديد الموقع على الخريطة في الخطوة التالية.', 'Map-based location selection will be added in the next step.'))));
                },
                icon: const Icon(Icons.map_outlined),
                label: Text(t('دیاریکردنی شوێن لەسەر نەخشە', 'تحديد الموقع على الخريطة', 'Choose location on map')),
              ),
              const SizedBox(height: 12),

              const SizedBox(height: 14),
              Text(t('نەخۆشییەکی درێژخایەنت هەیە؟', 'هل لديك مرض مزمن؟', 'Do you have a chronic disease?'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              const SizedBox(height: 8),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, label: Text(t('بەڵێ', 'نعم', 'Yes')), icon: const Icon(Icons.check_circle_outline)),
                  ButtonSegment(value: false, label: Text(t('نەخێر', 'لا', 'No')), icon: const Icon(Icons.cancel_outlined)),
                ],
                selected: hasChronicDisease == null ? <bool>{} : {hasChronicDisease!},
                onSelectionChanged: (v) => setState(() { hasChronicDisease = v.first; if (!v.first) { selectedChronicDiseases.clear(); chronicNote.clear(); } }),
              ),
              if (hasChronicDisease == true) ...[
                const SizedBox(height: 12),
                Text(t('نەخۆشییەکانت هەڵبژێرە (دەتوانیت چەند دانە هەڵبژێریت)', 'اختر الأمراض (يمكن اختيار أكثر من واحد)', 'Select conditions (you can choose multiple)'), style: const TextStyle(fontWeight: FontWeight.w700)),;
                const SizedBox(height: 6),
                ...vitarinConfig.chronicDiseaseOptions.map((d) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: selectedChronicDiseases.contains(d),
                  onChanged: (v) => setState(() { if (v == true) { if (d == 'هیچکام لەمە نییە') selectedChronicDiseases.clear(); else selectedChronicDiseases.remove('هیچکام لەمە نییە'); if (!selectedChronicDiseases.contains(d)) selectedChronicDiseases.add(d); } else { selectedChronicDiseases.remove(d); } }),
                  title: Text(d),
                )),
                const SizedBox(height: 4),
                TextField(controller: chronicNote, maxLines: 3, decoration: decoration(t('ئەگەر نەخۆشییەکەت لەم لیستەدا نییە، لێرە بنووسە', 'إذا لم يكن المرض موجوداً في القائمة فاكتبه هنا', 'If your condition is not listed, write it here'), Icons.edit_note_rounded)),
              ],
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: agreed,
                onChanged: (v) => setState(() => agreed = v ?? false),
                title: Text(t('ڕازیم بە مەرج و ڕێساکانی بەکارهێنانی ڤیتارین.', 'أوافق على الشروط والأحكام.', 'I agree to Vitarin terms and conditions.'), style: const TextStyle(fontSize: 12.5)),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 54,
                child: FilledButton.icon(
                  onPressed: submit,
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: Text(t('پێداچوونەوە و بەردەوامبوون', 'مراجعة ومتابعة', 'Review and continue')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PatientRegistrationReviewPage extends StatelessWidget {
  final AppLanguage language;
  final String name, phone, email, age, gender, location;
  final String? password;
  final bool useGoogle;
  final bool hasChronicDisease;
  final List<String> chronicDiseases;
  final String chronicNote;
  final String? profilePhotoPath;
  final ValueChanged<AppLanguage> onLanguageChanged;

  const PatientRegistrationReviewPage({
    super.key,
    required this.language,
    required this.name,
    required this.phone,
    required this.email,
    this.password,
    this.useGoogle = false,
    required this.age,
    required this.gender,
    required this.location,
    this.hasChronicDisease = false,
    this.chronicDiseases = const [],
    this.chronicNote = '',
    this.profilePhotoPath,
    required this.onLanguageChanged,
  });

  String t(String ku, String ar, String en) {
    switch (language) {
      case AppLanguage.kurdish: return ku;
      case AppLanguage.arabic: return ar;
      case AppLanguage.english: return en;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = language != AppLanguage.english;
    final genderText = gender == 'male' ? t('نێر', 'ذكر', 'Male') : t('مێ', 'أنثى', 'Female');
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(t('پێداچوونەوە', 'مراجعة البيانات', 'Review')), centerTitle: true),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            CircleAvatar(radius: 42, backgroundColor: const Color(0xFFEAF7F4), backgroundImage: profilePhotoPath == null ? null : FileImage(File(profilePhotoPath!)), child: profilePhotoPath == null ? const Icon(Icons.person, size: 42, color: VitarinApp.teal) : null),
            const SizedBox(height: 10),
            const SizedBox(height: 12),
            Text(t('زانیارییەکانت پێداچوونەوەی بۆ کرا', 'تمت مراجعة بياناتك', 'Your information is ready to review'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: VitarinApp.teal)),
            const SizedBox(height: 8),
            Text(t('پێش ناردنی داواکاری، دڵنیابە لە دروستی زانیارییەکان.', 'تأكد من صحة المعلومات قبل إرسال الطلب.', 'Check your information before submitting.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 24),
            _ReviewTile(label: t('ناوی سیانی', 'الاسم الثلاثي', 'Full name'), value: name, icon: Icons.person_outline),
            _ReviewTile(label: t('ژمارەی مۆبایل', 'رقم الهاتف', 'Mobile number'), value: phone, icon: Icons.phone_outlined),
            _ReviewTile(label: t('ئیمەیڵ / هەژماری گووگڵ', 'البريد / حساب Google', 'Email / Google account'), value: email, icon: Icons.alternate_email),
            _ReviewTile(label: t('تەمەن', 'العمر', 'Age'), value: age, icon: Icons.cake_outlined),
            _ReviewTile(label: t('ڕەگەز', 'الجنس', 'Gender'), value: genderText, icon: Icons.wc_outlined),
            _ReviewTile(label: t('لۆکەیشن', 'الموقع', 'Location'), value: location, icon: Icons.location_on_outlined),
            _ReviewTile(label: t('نەخۆشییە درێژخایەنەکان', 'الأمراض المزمنة', 'Chronic diseases'), value: hasChronicDisease ? (chronicDiseases.isEmpty ? t('بەڵێ — تێبینی هەیە','نعم — توجد ملاحظة','Yes — see note') : chronicDiseases.join('، ')) : t('نەخێر','لا','No'), icon: Icons.health_and_safety_outlined),
            if (chronicNote.trim().isNotEmpty) _ReviewTile(label: t('تێبینی نەخۆشییە درێژخایەنەکان','ملاحظة الأمراض المزمنة','Chronic disease note'), value: chronicNote, icon: Icons.notes_outlined),
            const SizedBox(height: 18),
            SizedBox(height: 54, child: FilledButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final userCredential = useGoogle
                      ? await VitarinAuthService.signInGoogleForRegistration()
                      : await VitarinAuthService.createPendingEmailAccount(email: email, password: password!);
                  if (!context.mounted) return;
                  Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => RegistrationPhoneVerificationPage(
                    language: language,
                    onLanguageChanged: onLanguageChanged,
                    user: userCredential.user!,
                    phone: phone,
                    isStaff: false,
                    role: 'patient',
                    fullName: name,
                    age: age,
                    location: location,
                    email: useGoogle ? (userCredential.user!.email ?? email) : email,
                    profilePhotoPath: profilePhotoPath,
                    hasChronicDisease: hasChronicDisease,
                    chronicDiseases: chronicDiseases,
                    chronicNote: chronicNote,
                  )));
                } on FirebaseAuthException catch (e) {
                  messenger.showSnackBar(SnackBar(content: Text(e.message ?? e.code)));
                } catch (_) {
                  messenger.showSnackBar(SnackBar(content: Text(t('نەتوانرا هەژمارەکە دروست بکرێت.', 'تعذر إنشاء الحساب.', 'Could not create the account.'))));
                }
              },
              icon: const Icon(Icons.check_circle_outline),
              label: Text(t('ناردنی داواکاری', 'إرسال الطلب', 'Submit registration')),
            )),
          ],
        ),
      ),
    );
  }
}


class RegistrationPhoneVerificationPage extends StatefulWidget {
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final User user;
  final String phone, role, fullName, age, location, email;
  final bool isStaff, hasChronicDisease;
  final List<String> chronicDiseases;
  final String chronicNote;
  final String? profilePhotoPath, credentialPath;
  const RegistrationPhoneVerificationPage({super.key,required this.language,required this.onLanguageChanged,required this.user,required this.phone,required this.role,required this.fullName,required this.age,required this.location,required this.email,required this.isStaff,this.hasChronicDisease=false,this.chronicDiseases=const [],this.chronicNote='',this.profilePhotoPath,this.credentialPath});
  @override State<RegistrationPhoneVerificationPage> createState()=>_RegistrationPhoneVerificationPageState();
}
class _RegistrationPhoneVerificationPageState extends State<RegistrationPhoneVerificationPage>{
  final code=TextEditingController();
  String verificationId=''; bool sending=true,busy=false,done=false;
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  @override void initState(){super.initState();_send();}
  @override void dispose(){code.dispose();super.dispose();}
  Future<void> _send()async{
    setState(()=>sending=true);
    try{
      await VitarinAuthService.sendPhoneOtpForLink(phone:widget.phone,codeSent:(id,_){if(mounted)setState(()=>verificationId=id);},verificationFailed:(e){if(mounted){setState(()=>sending=false);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message??e.code)));}},verificationCompleted:(_)async{if(mounted){setState(()=>sending=false);await _finish();}});
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('$e')));}
    if(mounted)setState(()=>sending=false);
  }
  Future<void> _finish()async{
    if(done)return;
    setState(()=>busy=true);
    try{
      if(verificationId.isNotEmpty) await VitarinAuthService.linkPhoneOtp(verificationId,code.text.trim());
      await VitarinAuthService.createPendingUserProfile(user:widget.user,role:widget.role,isStaff:widget.isStaff,fullName:widget.fullName,phone:widget.phone,age:widget.age,location:widget.location,email:widget.email);
      final id=DateTime.now().millisecondsSinceEpoch.toString();
      final request=RegistrationRequest(id:id,uid:widget.user.uid,isStaff:widget.isStaff,role:widget.role,fullName:widget.fullName,phone:widget.phone,age:widget.age,location:widget.location,email:widget.email,photoPath:widget.profilePhotoPath,credentialPath:widget.credentialPath,hasChronicDisease:widget.hasChronicDisease,chronicDiseases:List.of(widget.chronicDiseases),chronicNote:widget.chronicNote);
      vitarinConfig.addRequest(request);
      await VitarinBackend.saveRegistrationRequest(id:id,data:_registrationToJson(request));
      done=true;
      if(mounted)Navigator.of(context).pushReplacement(MaterialPageRoute(builder:(_)=>PatientPendingPage(language:widget.language,onLanguageChanged:widget.onLanguageChanged)));
    }on FirebaseAuthException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message??e.code)));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('نەتوانرا داواکارییەکە بنێردرێت.','تعذر إرسال الطلب.','Could not submit the request.'))));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(t('پشتڕاستکردنەوەی ژمارە','تأكيد رقم الهاتف','Verify phone number')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(20),children:[
    const SizedBox(height:18),Icon(Icons.verified_user_outlined,size:70,color:VitarinApp.teal),const SizedBox(height:16),
    Text(t('کۆدی پشتڕاستکردنەوە بۆ ژمارەی مۆبایلەکەت نێردراوە.','تم إرسال رمز التحقق إلى رقم هاتفك.','A verification code was sent to your phone.'),textAlign:TextAlign.center,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
    const SizedBox(height:8),Text(widget.phone,textAlign:TextAlign.center,style:const TextStyle(color:Colors.black54)),const SizedBox(height:24),
    TextField(controller:code,keyboardType:TextInputType.number,maxLength:6,textAlign:TextAlign.center,decoration:InputDecoration(labelText:t('کۆدی پشتڕاستکردنەوە','رمز التحقق','Verification code'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(16)))),
    const SizedBox(height:12),SizedBox(height:54,child:FilledButton.icon(onPressed:(sending||busy||verificationId.isEmpty)?null:_finish,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.check_circle_outline),label:Text(t('پشتڕاستکردنەوە و ناردن','تحقق وإرسال','Verify and submit')))),
    const SizedBox(height:10),TextButton(onPressed:sending?null:_send,child:Text(t('دووبارە ناردنی کۆد','إعادة إرسال الرمز','Resend code'))),
  ])));
}

class _ReviewTile extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _ReviewTile({required this.label, required this.value, required this.icon});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: const Color(0xFFF8FBFA), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE0EBE8))),
      child: Row(children: [
        Icon(icon, color: VitarinApp.teal),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontSize: 11.5, color: Colors.black54)), const SizedBox(height: 3), Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))])),;
      ]),
    );
  }
}

class PatientPendingPage extends StatelessWidget {
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;
  const PatientPendingPage({super.key, required this.language, required this.onLanguageChanged});

  String t(String ku, String ar, String en) {
    switch (language) {
      case AppLanguage.kurdish: return ku;
      case AppLanguage.arabic: return ar;
      case AppLanguage.english: return en;
    }
  }

  @override
  Widget build(BuildContext context) {
    final rtl = language != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('داواکاری نێردرا', 'تم إرسال الطلب', 'Registration submitted')),
          centerTitle: true,
          actions: [PopupMenuButton<AppLanguage>(icon: const Icon(Icons.language_rounded), onSelected: onLanguageChanged, itemBuilder: (_) => const [
            PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')),
            PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')),
            PopupMenuItem(value: AppLanguage.english, child: Text('English')),
          ])],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(width: 96, height: 96, decoration: BoxDecoration(color: const Color(0xFFEAF7F4), shape: BoxShape.circle), child: const Icon(Icons.hourglass_top_rounded, size: 48, color: VitarinApp.teal)),
              const SizedBox(height: 24),
              Text(t('داواکاریی تۆمارکردنت نێردراوە', 'تم إرسال طلب التسجيل', 'Your registration request was submitted'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: VitarinApp.teal)),
              const SizedBox(height: 12),
              Text(t('لە سیستەمی ڤیتارین هەژمارەکەت پشکنین دەکرێت. دوای پشتڕاستکردنەوە دەتوانیت بچیتە ناو هەژمارەکەت.', 'سيتم مراجعة حسابك من فريق ڤیتارین. بعد الموافقة يمكنك الدخول إلى حسابك.', 'Your account will be reviewed by Vitarin. After approval, you can access your account.'), textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54, height: 1.6)),
              const SizedBox(height: 26),
              OutlinedButton.icon(onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst), icon: const Icon(Icons.home_outlined), label: Text(t('گەڕانەوە', 'العودة', 'Back'))),
            ]),
          ),
        ),
      ),
    );
  }
}

class _AccountTypeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _AccountTypeCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: const Color(0xFFE1E9E7)), boxShadow: const [BoxShadow(blurRadius: 18, offset: Offset(0, 7), color: Color(0x10000000))]),
          child: Row(children: [
            Container(width: 56, height: 56, decoration: BoxDecoration(color: const Color(0xFFEAF7F4), borderRadius: BorderRadius.circular(17)), child: Icon(icon, size: 30, color: VitarinApp.teal)),
            const SizedBox(width: 15),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(fontSize: 12.5, color: Colors.black54))])),;
            const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: Colors.black38),
          ]),
        ),
      ),
    );
  }
}

class PatientHomePage extends StatelessWidget {
  final AppLanguage language;
  final ValueChanged<AppLanguage> onLanguageChanged;
  final String patientName;
  const PatientHomePage({super.key, required this.language, required this.onLanguageChanged, required this.patientName});
  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    final rtl = language != AppLanguage.english;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: AnimatedBuilder(
        animation: vitarinConfig,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: Text(t('پەڕەی نەخۆش', 'صفحة المريض', 'Patient home')), centerTitle: true,
            actions: [
              IconButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PatientProfilePage(language: language, onLanguageChanged: onLanguageChanged, patientName: patientName))), icon: const Icon(Icons.account_circle_outlined)),
              PopupMenuButton<AppLanguage>(icon: const Icon(Icons.language_rounded), onSelected: onLanguageChanged, itemBuilder: (_) => const [PopupMenuItem(value: AppLanguage.kurdish, child: Text('کوردی')), PopupMenuItem(value: AppLanguage.arabic, child: Text('العربية')), PopupMenuItem(value: AppLanguage.english, child: Text('English'))]),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 30),
            children: [
              Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFEAF7F4), Color(0xFFF8FCFB)]), borderRadius: BorderRadius.circular(22)), child: Row(children: [const CircleAvatar(radius: 28, backgroundColor: Colors.white, child: Icon(Icons.person_rounded, color: VitarinApp.teal, size: 30)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t('بەخێربێیت', 'مرحباً', 'Welcome'), style: const TextStyle(color: Colors.black54)), Text(patientName, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: VitarinApp.teal))]))])),
              const SizedBox(height: 22),
              Text(t('خزمەتگوزارییەکانی ماڵەوە', 'خدمات الرعاية المنزلية', 'Home services'), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              SizedBox(height:52,child:FilledButton.icon(onPressed:()=>Navigator.of(context).push(MaterialPageRoute(builder:(_)=>MultiServiceRequestPage(language:language))),icon:const Icon(Icons.playlist_add_check_rounded),label:Text(t('چەند خزمەتگوزاری لە یەک داواکاری','عدة خدمات في طلب واحد','Multiple services in one request')))),
              const SizedBox(height:14),
              ...vitarinConfig.services.where((s)=>s.enabled).map((s) {
                final hs = _HomeService(s.icon, language==AppLanguage.kurdish?s.titleKu: s.titleKu, language==AppLanguage.kurdish?s.subtitleKu:s.subtitleKu, s.type);
                return Padding(padding: const EdgeInsets.only(bottom: 12), child: _ServiceCard(service: hs, language: language, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ServiceRequestPage(service: hs, language: language)))));
              }),
            ],
          ),
        ),
      ),
    );
  }
}



class MultiServiceRequestPage extends StatefulWidget {
  final AppLanguage language;
  const MultiServiceRequestPage({super.key, required this.language});
  @override State<MultiServiceRequestPage> createState()=>_MultiServiceRequestPageState();
}
class _MultiServiceRequestPageState extends State<MultiServiceRequestPage>{
  final selected=<ServiceType>{};
  final location=TextEditingController(),locationNote=TextEditingController(),notes=TextEditingController();
  DateTime? date; TimeOfDay? time;
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  DateTime get minTime=>DateTime.now().add(Duration(hours:vitarinConfig.minimumBookingHours));
  @override void dispose(){location.dispose();locationNote.dispose();notes.dispose();super.dispose();}
  Future<void> pickDate()async{final b=minTime;final d=await showDatePicker(context:context,initialDate:date??b,firstDate:DateTime(b.year,b.month,b.day),lastDate:DateTime.now().add(const Duration(days:365)));if(d!=null)setState(()=>date=d);}
  Future<void> pickTime()async{if(date==null){await pickDate();if(date==null)return;}final tm=await showTimePicker(context:context,initialTime:TimeOfDay.fromDateTime(minTime));if(tm!=null){final c=DateTime(date!.year,date!.month,date!.day,tm.hour,tm.minute);if(c.isBefore(minTime)){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('کەمتر لە کەمترین کاتە.','أقل من الحد الأدنى للوقت.','Earlier than the minimum lead time.'))));return;}setState(()=>time=tm);}}
  void send(){if(selected.isEmpty||date==null||time==null||location.text.trim().isEmpty){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('لانیکەم یەک خزمەتگوزاری، بەروار، کات و شوێن دیاری بکە.','اختر خدمة واحدة على الأقل والتاريخ والوقت والموقع.','Select at least one service, date, time and location.'))));return;}final names=vitarinConfig.services.where((s)=>selected.contains(s.type)).map((s)=>s.titleKu).toList();final r=ServiceRequestRecord(id:DateTime.now().millisecondsSinceEpoch.toString(),patientName:'نەخۆش',serviceType:selected.first,serviceTitle:names.join(' + '),requestedServices:names,dateTime:DateTime(date!.year,date!.month,date!.day,time!.hour,time!.minute),location:location.text.trim(),locationNote:locationNote.text.trim(),notes:notes.text.trim(),doctorNeeded:false);vitarinConfig.addServiceRequest(r);vitarinConfig.addNotification(NotificationRecord(title:'داواکاری نوێ',body:'داواکاریی چەند خزمەتگوزاری نێردراوە.',target:'بەڕێوبەر و ئەدمین'));vitarinConfig.notify();Navigator.pop(context);ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('داواکارییەکەت نێردرا.','تم إرسال طلبك.','Your request was sent.'))));}
  @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(t('چەند خزمەتگوزاری لە یەک داواکاری','عدة خدمات في طلب واحد','Multiple services in one request')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(18),children:[Text(t('دەتوانیت چەند خزمەتگوزاری هەڵبژێریت و هەموویان لە یەک داواکاری بنێریت.','يمكنك اختيار عدة خدمات وإرسالها في طلب واحد.','Select multiple services and send them in one request.'),style:const TextStyle(color:Colors.black54,height:1.5)),const SizedBox(height:10),...vitarinConfig.services.where((s)=>s.enabled).map((s)=>CheckboxListTile(contentPadding:EdgeInsets.zero,value:selected.contains(s.type),onChanged:(v)=>setState(()=>v==true?selected.add(s.type):selected.remove(s.type)),title:Text(s.titleKu),subtitle:Text(s.subtitleKu))),const Divider(height:28),Row(children:[Expanded(child:OutlinedButton.icon(onPressed:pickDate,icon:const Icon(Icons.calendar_month),label:Text(date==null?t('بەروار','التاريخ','Date'):'${date!.year}-${date!.month}-${date!.day}'))),const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:pickTime,icon:const Icon(Icons.schedule),label:Text(time==null?t('کات','الوقت','Time'):time!.format(context))))]),const SizedBox(height:12),TextField(controller:location,decoration:InputDecoration(labelText:t('شوێنی ورد','الموقع الدقيق','Precise location'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),TextField(controller:locationNote,decoration:InputDecoration(labelText:t('تێبینی شوێن','ملاحظة الموقع','Location note'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),TextField(controller:notes,maxLines:3,decoration:InputDecoration(labelText:t('تێبینی داواکاری','ملاحظة الطلب','Request note'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:18),SizedBox(height:54,child:FilledButton.icon(onPressed:send,icon:const Icon(Icons.send_rounded),label:Text(t('ناردنی داواکاری','إرسال الطلب','Send request'))))])))
}

class StaffRolePage extends StatelessWidget {
  final AppLanguage language; final ValueChanged<AppLanguage> onLanguageChanged;
  const StaffRolePage({super.key, required this.language, required this.onLanguageChanged});
  String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en;
  @override Widget build(BuildContext context)=>Directionality(textDirection:language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(
    appBar:AppBar(title:Text(t('بەشی ستاف','قسم الطاقم','Staff')),centerTitle:true,actions:[PopupMenuButton<AppLanguage>(onSelected:onLanguageChanged,itemBuilder:(_)=>const[PopupMenuItem(value:AppLanguage.kurdish,child:Text('کوردی')),PopupMenuItem(value:AppLanguage.arabic,child:Text('العربية')),PopupMenuItem(value:AppLanguage.english,child:Text('English'))])]),
    body:ListView(padding:const EdgeInsets.all(18),children:[
      Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:const Color(0xFFEAF7F4),borderRadius:BorderRadius.circular(18)),child:Text(t('هەر ستافێک پێش چوونەژوورەوە دەبێت تۆمار بکرێت و بەڕێوبەر هەژمارەکەی پەسەند بکات.','يجب تسجيل كل موظف والحصول على موافقة المدير قبل الدخول.','Every staff member must register and be approved by the manager before access.'),style:const TextStyle(fontWeight:FontWeight.w700,height:1.5))),;
      const SizedBox(height:18),
      Text(t('جۆری ستاف هەڵبژێرە','اختر نوع الطاقم','Choose staff role'),style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:14),
      _role(context,Icons.person_rounded,'پەرستار','Nurse',StaffWorkRole.nurse),
      _role(context,Icons.medical_services,'دکتۆری نیشتەجێی خولاوە','Rotating resident doctor',StaffWorkRole.residentDoctor),
      _role(context,Icons.local_hospital,'دکتۆری پسپۆڕ / بۆرد','Specialist / board doctor',StaffWorkRole.specialist),
      _role(context,Icons.science,'تاقیگە','Laboratory',StaffWorkRole.lab),
      _role(context,Icons.admin_panel_settings,'ئەدمین','Admin',StaffWorkRole.admin),
      _role(context,Icons.manage_accounts,'بەڕێوبەر','Manager',StaffWorkRole.manager),
    ])))
  Widget _role(BuildContext c,IconData icon,String ku,String en,StaffWorkRole role){
    final isManager = role == StaffWorkRole.manager;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:Card(child:ListTile(
      leading:CircleAvatar(backgroundColor:const Color(0xFFEAF7F4),child:Icon(icon,color:VitarinApp.teal)),
      title:Text(t(ku,ku,en),style:const TextStyle(fontWeight:FontWeight.w800)),
      subtitle:Text(isManager ? t('چوونەژوورەوە تەنها بۆ بەڕێوبەرە.','الدخول للمدير فقط.','Sign in for the manager only.') : t('تۆمارکردن یان چوونەژوورەوە دوای پەسەندکردن','التسجيل أو الدخول بعد الموافقة','Register or sign in after approval')),
      trailing:Wrap(spacing:4,children:[
        if(!isManager) IconButton(tooltip:t('تۆمارکردن','تسجيل','Register'),onPressed:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>StaffRegistrationPage(language:language,onLanguageChanged:onLanguageChanged,role:ku))),icon:const Icon(Icons.person_add_alt_1)),
        IconButton(tooltip:t('چوونەژوورەوە','دخول','Sign in'),onPressed:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>StaffLoginPage(language:language,onLanguageChanged:onLanguageChanged,role:canonicalStaffRole(ku),workRole:role))),icon:const Icon(Icons.login_rounded))
      ]))))
  }
}

class StaffLoginPage extends StatefulWidget {
  final AppLanguage language; final ValueChanged<AppLanguage> onLanguageChanged; final String role; final StaffWorkRole workRole;
  const StaffLoginPage({super.key,required this.language,required this.onLanguageChanged,required this.role,required this.workRole});
  @override State<StaffLoginPage> createState()=>_StaffLoginPageState();
}
class _StaffLoginPageState extends State<StaffLoginPage>{
  final email=TextEditingController(),password=TextEditingController();
  bool busy=false;
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  Future<void> enter()async{
    if(email.text.trim().isEmpty||password.text.isEmpty)return;
    setState(()=>busy=true);
    try{
      final cred=await VitarinAuthService.signInWithEmailPassword(email.text.trim(),password.text);
      final snap=await VitarinBackend.db.collection('users').doc(cred.user!.uid).get();
      final data=snap.data()??{};
      if(data['role']!=widget.role){await VitarinAuthService.signOut();throw FirebaseAuthException(code:'role-mismatch',message:t('ئەم هەژمارە بۆ ئەم پۆلە نییە.','هذا الحساب لا ينتمي إلى هذا الدور.','This account does not belong to this role.'));}
      if(!mounted)return;
      Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>StaffDashboardPage(language:widget.language,onLanguageChanged:widget.onLanguageChanged,role:widget.workRole,staffName:'${data['fullName']??cred.user!.displayName??''}')));
    }on FirebaseAuthException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message??e.code)));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('نەتوانرا بچیتە ژوورەوە.','تعذر تسجيل الدخول.','Sign-in failed.'))));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(t('چوونەژوورەوەی ستاف','دخول الموظف','Staff sign in')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(18),children:[
    Text(t('پۆلی ستاف: ${widget.role}','الدور: ${widget.role}','Role: ${widget.role}'),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800)),const SizedBox(height:18),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:t('ئیمەیڵ','البريد الإلكتروني','Email'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:12),
    TextField(controller:password,obscureText:true,decoration:InputDecoration(labelText:t('وشەی نهێنی','كلمة المرور','Password'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:18),
    SizedBox(height:52,child:FilledButton.icon(onPressed:busy?null:enter,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.login_rounded),label:Text(t('چوونەژوورەوە','دخول','Sign in')))),
  ])))
}

class StaffDashboardPage extends StatelessWidget {
  final AppLanguage language; final ValueChanged<AppLanguage> onLanguageChanged; final StaffWorkRole role; final String staffName;
  const StaffDashboardPage({super.key,required this.language,required this.onLanguageChanged,required this.role,required this.staffName});
  String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en;
  String get roleTitle{switch(role){case StaffWorkRole.nurse:return 'پەرستار';case StaffWorkRole.residentDoctor:return 'دکتۆری نیشتەجێی خولاوە';case StaffWorkRole.specialist:return 'دکتۆری پسپۆڕ / بۆرد';case StaffWorkRole.lab:return 'تاقیگە';case StaffWorkRole.admin:return 'ئەدمین';case StaffWorkRole.manager:return 'بەڕێوبەر';}}
  List<_StaffAction> actions(BuildContext context){
    switch(role){
      case StaffWorkRole.nurse:return [
        _StaffAction(Icons.assignment,'داواکارییە نوێکان','New requests',()=>NurseRequestPage(language:language,staffName:staffName)),
        _StaffAction(Icons.home_work,'سەردانە دابەشکراوەکان','Assigned visits',()=>StaffRequestsPage(language:language,role:role,assignedOnly:true)),
        _StaffAction(Icons.notifications_active,'ئاگادارییەکان','Notifications',()=>NotificationsPage(language:language,target:staffName)),
        _StaffAction(Icons.history,'مێژووی سەردانەکان','Visit history',()=>VisitHistoryPage(language:language,staffName:staffName)),
        _StaffAction(Icons.payments,'پارەی وەرگیراو','Collected cash',()=>StaffCashPage(language:language,staffName:staffName)),
        _StaffAction(Icons.monitor_heart,'نیشانە زیندووەکان','Vital signs',()=>StaffWorkFormPage(language:language,title:'تۆمارکردنی نیشانە زیندووەکان',fields:['پەستانی خوێن','شەکر','لێدانی دڵ','ئۆکسجین','هەناسەدان','پلەی گەرمی'])),
        _StaffAction(Icons.bloodtype,'وەرگرتنی خوێن','Blood collection',()=>StaffWorkFormPage(language:language,title:'تۆمارکردنی وەرگرتنی خوێن',fields:['ناوی پشکنینەکان','کاتی وەرگرتن','کۆدی نموونە','تێبینی'])),
        _StaffAction(Icons.medical_services,'کانیولا و کارەکانی پەرستاری','Cannula & wound care',()=>StaffWorkFormPage(language:language,title:'ڕاپۆرتی کار',fields:['جۆری کار','شوێنی کانیولا','دۆخی نەخۆش','تێبینی'])),
        _StaffAction(Icons.medication,'دەرمان بە پێی ڕێنمایی پزیشک','Medication per order',()=>StaffWorkFormPage(language:language,title:'تۆمارکردنی دەرمان',fields:['ناوی دەرمان','دۆز/ڕێژە','کاتی دانان','ڕێنمایی/فەرمانی پزیشک'])),
        _StaffAction(Icons.warning_amber_rounded,'ئاگادارکردنەوەی فریاکەوتن','Escalate emergency',()=>StaffWorkFormPage(language:language,title:'ئاگادارکردنەوەی دۆخی فریاکەوتن',fields:['چی ڕوویدا؟','دۆخی ئێستای نەخۆش','کارەکانی کراوە','ئایا دکتۆر پێویستە؟'])),
        _StaffAction(Icons.description,'ڕاپۆرتی ڕۆژانە','Daily report',()=>StaffWorkFormPage(language:language,title:'ڕاپۆرتی ڕۆژانە',fields:['دۆخی نەخۆش','کارەکانی ئەمڕۆ','نیشانەکان','پێشنیار/تێبینی'])),
      ];
      case StaffWorkRole.residentDoctor:return [
        _StaffAction(Icons.assignment,'داواکاریی سەردانی دکتۆر','Doctor visit requests',()=>DoctorRequestPage(language:language,staffName:staffName)),
        _StaffAction(Icons.person_search,'هەڵسەنگاندنی نەخۆش','Patient assessment',()=>StaffWorkFormPage(language:language,title:'هەڵسەنگاندنی پزیشکی',fields:['شکایت/هۆکاری سەردان','هەڵسەنگاندن','نەخۆشییە گومانکراوەکان','پلان و ڕێنمایی'])),
        _StaffAction(Icons.edit_note,'تۆمارکردنی نوتی پزیشکی','Medical note',()=>StaffWorkFormPage(language:language,title:'نوتی پزیشکی',fields:['دۆخ','پشکنین','هەڵسەنگاندن','پلان'])),
        _StaffAction(Icons.notifications_active,'ئاگادارکردنەوەی پسپۆڕ','Alert specialist',()=>StaffWorkFormPage(language:language,title:'ئاگادارکردنەوەی پسپۆڕ',fields:['هۆکاری ئاگادارکردنەوە','دۆخی نەخۆش','ئەنجامی پشکنین','پێشنیار'])),
      ];
      case StaffWorkRole.specialist:return [
        _StaffAction(Icons.folder_copy,'کەیسە چالاکەکان','Active cases',()=>CaseListPage(language:language,closed:false)),
        _StaffAction(Icons.monitor_heart,'ڕاپۆرتی پەرستار و نیشانەکان','Nursing reports & vitals',()=>StaffRequestsPage(language:language,role:role,assignedOnly:true)),
        _StaffAction(Icons.science,'ئەنجامی تاقیگە','Lab results',()=>LabResultsPage(language:language)),
        _StaffAction(Icons.medication,'دەرمان و فەرمانەکان','Medications & orders',()=>StaffWorkFormPage(language:language,title:'فەرمانی پزیشکی',fields:['ناوی دەرمان/کار','دۆز','ماوە','ڕێنمایی بۆ پەرستار'])),
        _StaffAction(Icons.warning_amber_rounded,'ئاگادارییەکان','Alerts',()=>StaffWorkFormPage(language:language,title:'ئاگادارییەکان',fields:['هۆکاری ئاگاداری','پەیام بۆ تیم','پێویستی بە سەردانی خێرا'])),
        _StaffAction(Icons.archive,'کەیسە داخراوەکان','Closed cases',()=>CaseListPage(language:language,closed:true)),
      ];
      case StaffWorkRole.lab:return [
        _StaffAction(Icons.inventory_2,'نموونەکانی چاوەڕوان','Pending samples',()=>StaffRequestsPage(language:language,role:role)),
        _StaffAction(Icons.biotech,'تۆمارکردنی ئەنجام','Enter results',()=>LabEntryPage(language:language)),
        _StaffAction(Icons.verified,'پشتڕاستکردنەوەی ئەنجام','Validate results',()=>LabResultsPage(language:language,validation:true)),
        _StaffAction(Icons.history,'مێژووی ئەنجامەکان','Result history',()=>LabResultsPage(language:language)),
      ];
      case StaffWorkRole.admin:return [
        _StaffAction(Icons.assignment,'داواکارییەکان','Requests',()=>StaffRequestsPage(language:language,role:role)),
        _StaffAction(Icons.people,'نەخۆشەکان','Patients',()=>AdminPatientsPage(language:language)),
        _StaffAction(Icons.local_shipping,'دابەشکردنی ستاف','Staff assignment',()=>StaffRequestsPage(language:language,role:role,assignmentMode:true)),
        _StaffAction(Icons.warning_amber_rounded,'فریاکەوتن','Emergency',()=>EmergencyAdminPage(language:language)),
        _StaffAction(Icons.payments,'پارەی کاش','Cash payments',()=>CashPaymentPage(language:language)),
      ];
      case StaffWorkRole.manager:return [_StaffAction(Icons.dashboard_customize,'کۆنترۆڵی تەواو','Full control',()=>ManagerControlPage(language:language)),_StaffAction(Icons.assignment,'داواکارییەکان','All requests',()=>StaffRequestsPage(language:language,role:role)),_StaffAction(Icons.warning_amber_rounded,'فریاکەوتن','Emergency control',()=>EmergencyAdminPage(language:language)),_StaffAction(Icons.payments,'پارەدان','Payments',()=>CashPaymentPage(language:language))];
    }
  }
  @override Widget build(BuildContext context)=>Directionality(textDirection:language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(roleTitle),centerTitle:true,actions:[PopupMenuButton<AppLanguage>(onSelected:onLanguageChanged,itemBuilder:(_)=>const[PopupMenuItem(value:AppLanguage.kurdish,child:Text('کوردی')),PopupMenuItem(value:AppLanguage.arabic,child:Text('العربية')),PopupMenuItem(value:AppLanguage.english,child:Text('English'))])]),body:ListView(padding:const EdgeInsets.all(18),children:[Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(color:const Color(0xFFEAF7F4),borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(t('بەخێربێیت','مرحباً','Welcome'),style:const TextStyle(color:Colors.black54)),Text(staffName,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:VitarinApp.teal)),Text(roleTitle,style:const TextStyle(fontWeight:FontWeight.w600))])),const SizedBox(height:20),...actions(context).map((a)=>Card(margin:const EdgeInsets.only(bottom:12),child:ListTile(leading:CircleAvatar(backgroundColor:const Color(0xFFEAF7F4),child:Icon(a.icon,color:VitarinApp.teal)),title:Text(a.ku,style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(a.en),trailing:const Icon(Icons.chevron_left_rounded),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>a.page(context))))))])))
}

class _StaffAction { final IconData icon; final String ku,en; final Widget Function(BuildContext) page; _StaffAction(this.icon,this.ku,this.en,this.page); }


class NurseRequestPage extends StatelessWidget {
  final AppLanguage language;
  final String staffName;
  const NurseRequestPage({super.key, required this.language, required this.staffName});
  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
      child: AnimatedBuilder(
        animation: vitarinConfig,
        builder: (context, _) {
          final list = vitarinConfig.serviceRequests.where((r) => r.assignedStaff == staffName && r.status == RequestStatus.assigned).toList();
          return Scaffold(
            appBar: AppBar(title: Text(t('داواکارییەکانی من', 'طلباتي', 'My requests')), centerTitle: true),
            body: list.isEmpty
                ? Center(child: Text(t('هیچ داواکارییەکی چاوەڕوان نییە.', 'لا توجد طلبات معلقة.', 'No pending requests.')))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    itemBuilder: (context, index) {
                      final r = list[index];
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(r.serviceTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text('${r.patientName}\n${r.location}\n${r.locationNote}'),
                            if (r.requestedServices.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text('${t('خزمەتگوزارییەکان', 'الخدمات', 'Services')}: ${r.requestedServices.join('، ')}'),
                            ],
                            const SizedBox(height: 12),
                            Row(children: [
                              Expanded(child: FilledButton.icon(
                                onPressed: () {
                                  r.staffResponse = 'قبوڵکرا — ئامادەم';
                                  r.staffAcceptedAt = DateTime.now();
                                  vitarinConfig.updateStaffResponse(r.id, staffName, r.staffResponse, acceptedAt: r.staffAcceptedAt);
                                  vitarinConfig.updateServiceRequest(r, RequestStatus.inProgress);
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => NursePatientFilePage(language: language, request: r, staffName: staffName)));
                                },
                                icon: const Icon(Icons.check),
                                label: Text(t('قبوڵکردن', 'قبول', 'Accept')),
                              )),
                              const SizedBox(width: 8),
                              Expanded(child: OutlinedButton.icon(onPressed: () => _reject(context, r), icon: const Icon(Icons.close), label: Text(t('ڕەتکردنەوە', 'رفض', 'Reject')))),
                            ]),
                            if (r.staffResponseDeadline != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text('${t('دەبێت پێش', 'يجب الرد قبل', 'Respond by')} ${r.staffResponseDeadline!.hour.toString().padLeft(2, '0')}:${r.staffResponseDeadline!.minute.toString().padLeft(2, '0')}', style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                              ),
                          ]),
                        ),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }

  void _reject(BuildContext context, ServiceRequestRecord r) {
    final controller = TextEditingController();
    showDialog(context: context, builder: (dialogContext) => AlertDialog(
      title: Text(t('هۆکاری ڕەتکردنەوە', 'سبب الرفض', 'Reason for rejection')),
      content: TextField(controller: controller, maxLines: 3, decoration: InputDecoration(labelText: t('هۆکار', 'السبب', 'Reason'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(t('پاشگەزبوونەوە', 'إلغاء', 'Cancel'))),
        FilledButton(onPressed: () {
          r.status = RequestStatus.cancelled;
          r.staffResponse = controller.text.trim().isEmpty ? 'ڕەتکردنەوە' : 'ڕەتکراوە: ${controller.text.trim()}';
          vitarinConfig.updateStaffResponse(r.id, staffName, r.staffResponse);
          vitarinConfig.updateServiceRequest(r, RequestStatus.cancelled);
          vitarinConfig.addNotification(NotificationRecord(title: 'ڕەتکردنەوەی داواکاری', body: '$staffName داواکارییەکەی ڕەتکردەوە.', target: 'بەڕێوبەر و ئەدمین'));
          vitarinConfig.notify();
          Navigator.pop(dialogContext);
        }, child: Text(t('ڕەتکردنەوە', 'رفض', 'Reject'))),
      ],
    ));
  }
}


class DoctorRequestPage extends StatelessWidget {
  final AppLanguage language;
  final String staffName;
  const DoctorRequestPage({super.key, required this.language, required this.staffName});
  String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
      child: AnimatedBuilder(
        animation: vitarinConfig,
        builder: (context, _) {
          final list=vitarinConfig.serviceRequests.where((r)=>r.assignedStaff==staffName && r.status==RequestStatus.assigned).toList();
          return Scaffold(
            appBar: AppBar(title:Text(t('داواکارییەکانی دکتۆر','طلبات الطبيب','Doctor requests')),centerTitle:true),
            body:list.isEmpty?Center(child:Text(t('هیچ داواکارییەکی چاوەڕوان نییە.','لا توجد طلبات معلقة.','No pending requests.'))):ListView.builder(
              padding:const EdgeInsets.all(16),itemCount:list.length,itemBuilder:(context,index){final r=list[index];
                return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                  Text(r.serviceTitle,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
                  const SizedBox(height:6),Text('${r.patientName}
${r.location}
${r.notes}'),
                  if(r.staffResponseDeadline!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text('${t('دەبێت پێش','يجب الرد قبل','Respond by')} ${r.staffResponseDeadline!.hour.toString().padLeft(2,'0')}:${r.staffResponseDeadline!.minute.toString().padLeft(2,'0')}',style:const TextStyle(color:Colors.redAccent))),
                  const SizedBox(height:12),Row(children:[
                    Expanded(child:FilledButton.icon(onPressed:()=>_accept(context,r),icon:const Icon(Icons.check),label:Text(t('قبوڵکردن','قبول','Accept')))),
                    const SizedBox(width:8),Expanded(child:OutlinedButton.icon(onPressed:()=>_reject(context,r),icon:const Icon(Icons.close),label:Text(t('ڕەتکردنەوە','رفض','Reject')))),
                  ])
                ])));
              })
          );
        }
      )
    );
  }
  void _accept(BuildContext context, ServiceRequestRecord r){
    final now=DateTime.now(); r.staffResponse='قبوڵکرا — ئامادەم'; r.staffAcceptedAt=now;
    vitarinConfig.updateStaffResponse(r.id,staffName,r.staffResponse,acceptedAt:now);
    vitarinConfig.updateServiceRequest(r,RequestStatus.inProgress);
    Navigator.push(context,MaterialPageRoute(builder:(_)=>StaffWorkFormPage(language:language,title:'تۆمارکردنی کاری پزیشکی',fields:['هۆکاری سەردان','هەڵسەنگاندنی پزیشکی','پلان و ڕێنمایی','فەرمانی پزیشک','تێبینی'])));
  }
  void _reject(BuildContext context, ServiceRequestRecord r){
    final c=TextEditingController();
    showDialog(context:context,builder:(d)=>AlertDialog(title:Text(t('هۆکاری ڕەتکردنەوە','سبب الرفض','Reason for rejection')),content:TextField(controller:c,maxLines:3,decoration:InputDecoration(labelText:t('هۆکار','السبب','Reason'))),actions:[
      TextButton(onPressed:()=>Navigator.pop(d),child:Text(t('پاشگەزبوونەوە','إلغاء','Cancel'))),
      FilledButton(onPressed:(){r.staffResponse=c.text.trim().isEmpty?'ڕەتکراوە': 'ڕەتکراوە: ${c.text.trim()}';vitarinConfig.updateStaffResponse(r.id,staffName,r.staffResponse);vitarinConfig.updateServiceRequest(r,RequestStatus.cancelled);vitarinConfig.addNotification(NotificationRecord(title:'ڕەتکردنەوەی داواکاری',body:'$staffName داواکارییەکەی ڕەتکردەوە.',target:'بەڕێوبەر و ئەدمین'));Navigator.pop(d);},child:Text(t('ڕەتکردنەوە','رفض','Reject')))
    ]));
  }
}

class NursePatientFilePage extends StatefulWidget {
  final AppLanguage language;
  final ServiceRequestRecord request;
  final String staffName;
  const NursePatientFilePage({super.key, required this.language, required this.request, required this.staffName});
  @override State<NursePatientFilePage> createState() => _NursePatientFilePageState();
}

class _NursePatientFilePageState extends State<NursePatientFilePage> {
  bool active = false;
  bool finished = false;
  DateTime? started;
  final note = TextEditingController();
  final vitals = TextEditingController();
  final procedure = TextEditingController();
  final medication = TextEditingController();
  final photoNote = TextEditingController();
  String t(String ku, String ar, String en) => widget.language == AppLanguage.kurdish ? ku : widget.language == AppLanguage.arabic ? ar : en;

  @override
  void dispose() {
    for (final c in [note, vitals, procedure, medication, photoNote]) { c.dispose(); }
    super.dispose();
  }

  void start() {
    started = DateTime.now();
    setState(() => active = true);
    widget.request.status = RequestStatus.inProgress;
    vitarinConfig.addVisit(VisitRecord(id: DateTime.now().millisecondsSinceEpoch.toString(), patientName: widget.request.patientName, staffName: widget.staffName, role: 'پەرستار', startedAt: started!));
    vitarinConfig.notify();
  }

  void finish() {
    if (!active) return;
    final matches = vitarinConfig.visits.where((v) => v.patientName == widget.request.patientName && v.staffName == widget.staffName && v.endedAt == null).toList();
    if (matches.isNotEmpty) matches.last.endedAt = DateTime.now();
    widget.request.status = RequestStatus.completed;
    vitarinConfig.addWorkRecord(PatientWorkRecord(patientName: widget.request.patientName, staffName: widget.staffName, category: 'ڕاپۆرتی پەرستار', note: '${note.text}\n${vitals.text}\n${procedure.text}\n${medication.text}\n${photoNote.text}'));
    vitarinConfig.notify();
    setState(() { active = false; finished = true; });
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: widget.language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: Text(t('فایلی نەخۆش', 'ملف المريض', 'Patient file')), centerTitle: true),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.request.patientName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(t('تەمەن و ڕەگەز لە فایلی نەخۆشەکەدا دەردەکەوێت.', 'العمر والجنس يظهران من ملف المريض.', 'Age and gender appear in the patient file.')),
            const SizedBox(height: 8),
            Text('${t('نەخۆشییە درێژخایەنەکان', 'الأمراض المزمنة', 'Chronic diseases')}: ${t('ئەگەر هەبێت', 'إن وجدت', 'If any')}'),
          ]))),
          const SizedBox(height: 10),
          if (widget.request.requestedServices.isNotEmpty) Text('${t('خزمەتگوزارییە داواکراوەکان', 'الخدمات المطلوبة', 'Requested services')}: ${widget.request.requestedServices.join('، ')}', style: const TextStyle(fontWeight: FontWeight.w700)),;
          const SizedBox(height: 10),
          if (!active && !finished) FilledButton.icon(onPressed: start, icon: const Icon(Icons.play_arrow), label: Text(t('دەستپێکردنی کار', 'بدء العمل', 'Start work'))),
          if (active || finished) ...[
            TextField(controller: vitals, maxLines: 3, decoration: InputDecoration(labelText: t('نیشانە زیندووەکان', 'العلامات الحيوية', 'Vital signs'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
            const SizedBox(height: 10),
            TextField(controller: procedure, maxLines: 3, decoration: InputDecoration(labelText: t('پڕۆسیجەرەکان', 'الإجراءات', 'Procedures'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
            const SizedBox(height: 10),
            TextField(controller: medication, maxLines: 3, decoration: InputDecoration(labelText: t('دەرمان بە پێی فەرمان', 'الأدوية حسب الوصفة', 'Medication per order'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
            const SizedBox(height: 10),
            TextField(controller: photoNote, maxLines: 2, decoration: InputDecoration(labelText: t('تۆماری وێنەی کارەکان', 'سجل صور الإجراءات', 'Procedure photo note'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
            const SizedBox(height: 10),
            TextField(controller: note, maxLines: 4, decoration: InputDecoration(labelText: t('تێبینی و ڕاپۆرت', 'ملاحظات وتقرير', 'Notes and report'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
            const SizedBox(height: 14),
            if (active) FilledButton.icon(onPressed: finish, icon: const Icon(Icons.stop_circle_outlined), label: Text(t('تەواوکردن و چوون بۆ پارە', 'إنهاء والانتقال للدفع', 'Finish and go to payment'))),
          ],
          if (finished) ...[
            Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFEAF7F4), borderRadius: BorderRadius.circular(15)), child: Text(t('کارەکە تەواو بوو. شوێنی نەخۆش تەنها لە داواکاریی نوێدا دەردەکەوێت.', 'اكتملت الزيارة. لا يظهر موقع المريض إلا عند وجود طلب جديد.', 'Visit completed. The patient location appears only for a new request.'))),
            const SizedBox(height: 12),
            OutlinedButton.icon(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => StaffCashPage(language: widget.language, staffName: widget.staffName, request: widget.request))), icon: const Icon(Icons.payments), label: Text(t('تۆمارکردنی پارە', 'تسجيل الدفع', 'Record payment'))),
          ],
        ]),
      ),
    );
  }
}

class NotificationsPage extends StatelessWidget {
  final AppLanguage language;
  final String target;
  const NotificationsPage({super.key, required this.language, required this.target});
  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;
  @override Widget build(BuildContext context) => Directionality(textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl, child: AnimatedBuilder(animation: vitarinConfig, builder: (context, _) {
    final list = vitarinConfig.notifications.where((n) => n.target == target || n.target.contains(target) || n.target.contains('هەموو')).toList();
    return Scaffold(appBar: AppBar(title: Text(t('ئاگادارییەکان', 'الإشعارات', 'Notifications'))), body: list.isEmpty ? Center(child: Text(t('هیچ ئاگادارییەک نییە.', 'لا توجد إشعارات.', 'No notifications.'))) : ListView(padding: const EdgeInsets.all(16), children: list.reversed.map((n) => Card(child: ListTile(leading: Icon(n.read ? Icons.notifications_none : Icons.notifications_active, color: VitarinApp.teal), title: Text(n.title), subtitle: Text('${n.body}\n${n.createdAt.hour.toString().padLeft(2, '0')}:${n.createdAt.minute.toString().padLeft(2, '0')}'), isThreeLine: true, onTap: () { n.read = true; vitarinConfig.notify(); }))).toList()));
  }));
}

class VisitHistoryPage extends StatelessWidget {
  final AppLanguage language;
  final String staffName;
  const VisitHistoryPage({super.key, required this.language, required this.staffName});
  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;
  @override Widget build(BuildContext context) {
    final cutoff = DateTime.now().subtract(const Duration(days: 2));
    return Directionality(textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl, child: AnimatedBuilder(animation: vitarinConfig, builder: (context, _) {
      final list = vitarinConfig.visits.where((v) => v.staffName == staffName && v.startedAt.isAfter(cutoff)).toList();
      return Scaffold(appBar: AppBar(title: Text(t('مێژووی سەردانەکان', 'سجل الزيارات', 'Visit history'))), body: list.isEmpty ? Center(child: Text(t('هیچ سەردانێک لە دوو ڕۆژی ڕابردوو نییە.', 'لا توجد زيارات خلال آخر يومين.', 'No visits in the last 2 days.'))) : ListView(padding: const EdgeInsets.all(16), children: list.map((v) => Card(child: ListTile(title: Text(v.patientName), subtitle: Text('${v.startedAt} — ${v.endedAt ?? 'چالاک'}'))).toList())))
    }));
  }
}

class StaffCashPage extends StatefulWidget {
  final AppLanguage language;
  final String staffName;
  final ServiceRequestRecord? request;
  const StaffCashPage({super.key, required this.language, required this.staffName, this.request});
  @override State<StaffCashPage> createState() => _StaffCashPageState();
}
class _StaffCashPageState extends State<StaffCashPage> {
  final amount = TextEditingController();
  final note = TextEditingController();
  String t(String ku, String ar, String en) => widget.language == AppLanguage.kurdish ? ku : widget.language == AppLanguage.arabic ? ar : en;
  @override void dispose() { amount.dispose(); note.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Directionality(textDirection: widget.language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl, child: Scaffold(appBar: AppBar(title: Text(t('پارەی وەرگیراو', 'المبلغ المستلم', 'Collected cash'))), body: ListView(padding: const EdgeInsets.all(18), children: [
    TextField(controller: amount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('بڕی پارە', 'المبلغ', 'Amount'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
    const SizedBox(height: 10),
    TextField(controller: note, maxLines: 4, decoration: InputDecoration(labelText: t('پارەی چی وەرگیراوە؟', 'ما الذي تم دفعه؟', 'What was paid for?'), border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
    const SizedBox(height: 16),
    FilledButton.icon(onPressed: () { if (widget.request != null) { vitarinConfig.recordCash(widget.request!, double.tryParse(amount.text) ?? 0, note.text); } else { vitarinConfig.addStaffWorkNote('پارەی وەرگیراو: ${amount.text} — ${note.text}'); } ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('پارە تۆمار کرا.', 'تم تسجيل المبلغ.', 'Payment recorded.')))); }, icon: const Icon(Icons.save), label: Text(t('پاشەکەوتکردن', 'حفظ', 'Save'))),
  ])))
}

class StaffRequestsPage extends StatelessWidget {
  final AppLanguage language; final StaffWorkRole role; final bool assignedOnly,assignmentMode;
  const StaffRequestsPage({super.key,required this.language,required this.role,this.assignedOnly=false,this.assignmentMode=false});
  String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en;
  @override Widget build(BuildContext context) => Directionality(
    textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
    child: AnimatedBuilder(
      animation: vitarinConfig,
      builder: (context, _) {
        final list = vitarinConfig.serviceRequests.where((r) => !assignedOnly || r.assignedStaff != null).toList();
        return Scaffold(
          appBar: AppBar(title: Text(t('داواکارییەکان', 'الطلبات', 'Requests')), centerTitle: true),
          body: list.isEmpty
              ? Center(child: Text(t('هێشتا داواکارییەک نییە.', 'لا توجد طلبات حالياً.', 'No requests yet.')))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (c, i) {
                    final r = list[i];
                    return Card(
                      child: ListTile(
                        title: Text(r.serviceTitle),
                        subtitle: Text('${r.patientName}\n${r.location}\n${r.status.name}'),
                        isThreeLine: true,
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            if (assignmentMode)
                              IconButton(onPressed: () => _assign(context, r), icon: const Icon(Icons.person_add_alt_1)),
                            PopupMenuButton<RequestStatus>(
                              onSelected: (s) => vitarinConfig.updateServiceRequest(r, s),
                              itemBuilder: (_) => RequestStatus.values
                                  .map((s) => PopupMenuItem(value: s, child: Text(s.name)))
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        );
      },
    ),
  );
  void _assign(BuildContext context,ServiceRequestRecord r){showDialog(context:context,builder:(c){final ctrl=TextEditingController();return AlertDialog(title:Text(t('دابەشکردنی ستاف','تعيين الموظف','Assign staff')),content:TextField(controller:ctrl,decoration:InputDecoration(labelText:t('ناوی ستاف','اسم الموظف','Staff name'))),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:Text(t('پاشگەزبوونەوە','إلغاء','Cancel'))),FilledButton(onPressed:(){if(ctrl.text.trim().isNotEmpty)vitarinConfig.assignServiceRequest(r,ctrl.text.trim());Navigator.pop(c);},child:Text(t('پاشەکەوت','حفظ','Save')))]);});}
}

class StaffWorkFormPage extends StatefulWidget {
  final AppLanguage language; final String title; final List<String> fields;
  const StaffWorkFormPage({super.key, required this.language, required this.title, required this.fields});
  @override State<StaffWorkFormPage> createState()=>_StaffWorkFormPageState();
}
class _StaffWorkFormPageState extends State<StaffWorkFormPage> {
  late final List<TextEditingController> ctrls;
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  @override void initState(){super.initState();ctrls=widget.fields.map((_)=>TextEditingController()).toList();}
  @override void dispose(){for(final c in ctrls){c.dispose();}super.dispose();}
  @override Widget build(BuildContext context){
    return Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(widget.title),centerTitle:true),body:ListView(padding:const EdgeInsets.all(18),children:[
      ...List.generate(widget.fields.length,(i)=>Padding(padding:const EdgeInsets.only(bottom:12),child:TextField(controller:ctrls[i],maxLines:widget.fields[i].contains('تێبینی')||widget.fields[i].contains('پلان')||widget.fields[i].contains('دۆخی')?3:1,decoration:InputDecoration(labelText:widget.fields[i],border:OutlineInputBorder(borderRadius:BorderRadius.circular(15))))),),
      SizedBox(height:52,child:FilledButton.icon(onPressed:(){vitarinConfig.addStaffWorkNote('${widget.title}: ${ctrls.map((c)=>c.text).where((x)=>x.isNotEmpty).join(' | ')}');ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تۆمار کرا.','تم الحفظ.','Saved.'))));},icon:const Icon(Icons.save),label:Text(t('پاشەکەوتکردن','حفظ','Save'))))
    ])));
  }
}

class AdminPatientsPage extends StatelessWidget {
  final AppLanguage language; const AdminPatientsPage({super.key,required this.language});
  String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en;
  @override Widget build(BuildContext context)=>Directionality(textDirection:language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:AnimatedBuilder(animation:vitarinConfig,builder:(context,_) {
    final patients=vitarinConfig.registrationRequests.where((r)=>!r.isStaff&&r.status==RegistrationStatus.approved).toList();
    return Scaffold(appBar:AppBar(title:Text(t('نەخۆشەکان','المرضى','Patients')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(16),children:patients.isEmpty?[Center(child:Padding(padding:const EdgeInsets.all(30),child:Text(t('هیچ نەخۆشێکی قبوڵکراو نییە.','لا يوجد مرضى معتمدون.','No approved patients.'))))]:patients.map((r)=>Card(child:ListTile(title:Text(r.fullName),subtitle:Text('${r.location}\n${r.age} ساڵ • ${r.phone}\n${r.hasChronicDisease ? r.chronicDiseases.join('، ') : 'نەخۆشی درێژخایەن نییە'}'),isThreeLine:true))).toList()));
  }));
}


class CashPaymentPage extends StatefulWidget { final AppLanguage language; const CashPaymentPage({super.key,required this.language}); @override State<CashPaymentPage> createState()=>_CashPaymentPageState(); }
class _CashPaymentPageState extends State<CashPaymentPage> {
  String t(String ku, String ar, String en) => widget.language == AppLanguage.kurdish ? ku : widget.language == AppLanguage.arabic ? ar : en;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: widget.language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
    child: AnimatedBuilder(
      animation: vitarinConfig,
      builder: (context, _) {
        final list = vitarinConfig.serviceRequests.where((r) => r.status == RequestStatus.completed).toList();
        return Scaffold(
          appBar: AppBar(title: Text(t('پارەی کاش', 'الدفع النقدي', 'Cash payment')), centerTitle: true),
          body: list.isEmpty
              ? Center(child: Text(t('هیچ کارێکی تەواوبوو نییە بۆ پارەدان.', 'لا توجد أعمال مكتملة للدفع.', 'No completed work to collect payment for.')))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: list.map((r) => Card(
                    child: ListTile(
                      title: Text(r.serviceTitle),
                      subtitle: Text('${r.patientName}\n${r.cashAmount.toStringAsFixed(0)}'),
                      trailing: IconButton(onPressed: () => _pay(context, r), icon: const Icon(Icons.payments)),
                    ),
                  )).toList(),
                ),
        );
      },
    ),
  );

  void _pay(BuildContext context, ServiceRequestRecord r) {
    final amount = TextEditingController();
    final note = TextEditingController();
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('وەرگرتنی کاش', 'استلام النقد', 'Collect cash')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: amount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t('بڕی پارە', 'المبلغ', 'Amount'))),
            TextField(controller: note, decoration: InputDecoration(labelText: t('تێبینی چی کرا', 'ملاحظة ما تم عمله', 'Work note'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t('پاشگەزبوونەوە', 'إلغاء', 'Cancel'))),
          FilledButton(
            onPressed: () {
              vitarinConfig.recordCash(r, double.tryParse(amount.text) ?? 0, note.text);
              Navigator.pop(c);
            },
            child: Text(t('تۆمارکردن', 'حفظ', 'Save')),
          ),
        ],
      ),
    );
  }
}

class LabEntryPage extends StatefulWidget { final AppLanguage language; const LabEntryPage({super.key,required this.language}); @override State<LabEntryPage> createState()=>_LabEntryPageState(); }
class _LabEntryPageState extends State<LabEntryPage>{final test=TextEditingController(),result=TextEditingController(),patient=TextEditingController(); String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en; @override void dispose(){test.dispose();result.dispose();patient.dispose();super.dispose();} @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(t('تۆمارکردنی ئەنجامی تاقیگە','إدخال نتيجة المختبر','Enter lab result')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(18),children:[TextField(controller:patient,decoration:InputDecoration(labelText:t('ناوی نەخۆش','اسم المريض','Patient name'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),TextField(controller:test,decoration:InputDecoration(labelText:t('ناوی پشکنین','اسم الفحص','Test name'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),TextField(controller:result,maxLines:3,decoration:InputDecoration(labelText:t('ئەنجام','النتيجة','Result'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:18),SizedBox(height:52,child:FilledButton(onPressed:(){vitarinConfig.addLabResult({'patient':patient.text,'test':test.text,'result':result.text,'status':'چاوەڕوانی پشتڕاستکردنەوە'});Navigator.pop(context);},child:Text(t('پاشەکەوتکردن','حفظ','Save'))))])));}
class LabResultsPage extends StatelessWidget { final AppLanguage language; final bool validation; const LabResultsPage({super.key,required this.language,this.validation=false}); String t(String ku,String ar,String en)=>language==AppLanguage.kurdish?ku:language==AppLanguage.arabic?ar:en; @override Widget build(BuildContext context)=>Directionality(textDirection:language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:AnimatedBuilder(animation:vitarinConfig,builder:(context,_)=>Scaffold(appBar:AppBar(title:Text(t('ئەنجامەکانی تاقیگە','نتائج المختبر','Lab results')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(16),children:vitarinConfig.labResults.isEmpty?[Center(child:Padding(padding:const EdgeInsets.all(30),child:Text(t('هیچ ئەنجامێک نییە.','لا توجد نتائج.','No results.'))))]:vitarinConfig.labResults.map((r)=>Card(child:ListTile(title:Text('${r['patient']} — ${r['test']}'),subtitle:Text('${r['result']}\n${r['status']}'),isThreeLine:true,trailing:validation?IconButton(onPressed:(){r['status']='پشتڕاستکراوە';vitarinConfig.notify();},icon:const Icon(Icons.verified)):null))).toList()))));}

class CaseListPage extends StatelessWidget {
  final AppLanguage language;
  final bool closed;
  const CaseListPage({super.key, required this.language, required this.closed});
  String t(String ku, String ar, String en) => language == AppLanguage.kurdish ? ku : language == AppLanguage.arabic ? ar : en;
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: language == AppLanguage.english ? TextDirection.ltr : TextDirection.rtl,
    child: AnimatedBuilder(
      animation: vitarinConfig,
      builder: (context, _) {
        final list = vitarinConfig.careCases.where((c) => c.closed == closed).toList();
        return Scaffold(
          appBar: AppBar(title: Text(t(closed ? 'کەیسە داخراوەکان' : 'کەیسە چالاکەکان', closed ? 'الحالات المغلقة' : 'الحالات النشطة', closed ? 'Closed cases' : 'Active cases')), centerTitle: true),
          body: list.isEmpty
              ? Center(child: Text(t('هێشتا کەیسێک نییە.', 'لا توجد حالات بعد.', 'No cases yet.')))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: list.map((c) => Card(
                    child: ListTile(
                      title: Text(c.patientName),
                      subtitle: Text('${c.careType}\n${c.specialistName}'),
                      isThreeLine: true,
                      trailing: closed
                          ? const Icon(Icons.lock)
                          : IconButton(
                              onPressed: () {
                                c.closed = true;
                                vitarinConfig.notify();
                              },
                              icon: const Icon(Icons.archive),
                            ),
                    ),
                  )).toList(),
                ),
        );
      },
    ),
  );
}

class StaffRegistrationPage extends StatefulWidget {
  final AppLanguage language; final ValueChanged<AppLanguage> onLanguageChanged; final String role;
  const StaffRegistrationPage({super.key,required this.language,required this.onLanguageChanged,required this.role});
  @override State<StaffRegistrationPage> createState()=>_StaffRegistrationPageState();
}
class _StaffRegistrationPageState extends State<StaffRegistrationPage>{
  final name=TextEditingController(),phone=TextEditingController(),age=TextEditingController(),location=TextEditingController(),email=TextEditingController(),password=TextEditingController();
  XFile? credential; XFile? photo;
  bool? hasChronicDisease;
  final List<String> selectedChronicDiseases = [];
  final chronicNote = TextEditingController();
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  @override void dispose(){for(final c in [name,phone,age,location,email,password,chronicNote]){c.dispose();}super.dispose();}
  Future<void> pick(bool isCredential)async{final x=await ImagePicker().pickImage(source:ImageSource.gallery,imageQuality:85);if(x!=null)setState(()=>isCredential?credential=x:photo=x);}
  @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:Text(t('تۆمارکردنی ستاف','تسجيل الطاقم','Staff registration')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(18),children:[
    Text(t('پۆلی ستاف: ${widget.role}','الدور: ${widget.role}','Role: ${widget.role}'),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800)),const SizedBox(height:16),
    TextField(controller:name,decoration:InputDecoration(labelText:t('ناوی سیانی','الاسم الثلاثي','Full name'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),
    TextField(controller:phone,keyboardType:TextInputType.phone,decoration:InputDecoration(labelText:t('ژمارەی مۆبایل','رقم الهاتف','Phone'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),
    TextField(controller:age,keyboardType:TextInputType.number,decoration:InputDecoration(labelText:t('تەمەن','العمر','Age'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),
    TextField(controller:location,decoration:InputDecoration(labelText:t('لۆکەیشن','الموقع','Location'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:InputDecoration(labelText:t('ئیمەیڵ','البريد','Email'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:10),
    TextField(controller:password,obscureText:true,decoration:InputDecoration(labelText:t('وشەی نهێنی','كلمة المرور','Password'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),const SizedBox(height:14),

    const SizedBox(height:14),
    Text(t('نەخۆشییەکی درێژخایەنت هەیە؟','هل لديك مرض مزمن؟','Do you have a chronic disease?'),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16)),
    const SizedBox(height:8),
    SegmentedButton<bool>(segments:[ButtonSegment(value:true,label:Text(t('بەڵێ','نعم','Yes'))),ButtonSegment(value:false,label:Text(t('نەخێر','لا','No')))],selected:hasChronicDisease==null?<bool>{}:{hasChronicDisease!},onSelectionChanged:(v)=>setState((){hasChronicDisease=v.first;if(!v.first){selectedChronicDiseases.clear();chronicNote.clear();}})),
    if(hasChronicDisease==true)...[
      const SizedBox(height:10),
      Text(t('دەتوانیت چەند نەخۆشییەک هەڵبژێریت','يمكن اختيار أكثر من مرض','You can select multiple conditions')),
      ...vitarinConfig.chronicDiseaseOptions.map((d)=>CheckboxListTile(contentPadding:EdgeInsets.zero,value:selectedChronicDiseases.contains(d),onChanged:(v)=>setState((){if(v==true){if(d=='هیچکام لەمە نییە')selectedChronicDiseases.clear();else selectedChronicDiseases.remove('هیچکام لەمە نییە');if(!selectedChronicDiseases.contains(d))selectedChronicDiseases.add(d);}else{selectedChronicDiseases.remove(d);}}),title:Text(d))),
      TextField(controller:chronicNote,maxLines:2,decoration:InputDecoration(labelText:t('تێبینی','ملاحظة','Note'),border:OutlineInputBorder(borderRadius:BorderRadius.circular(15)))),
    ],
    const SizedBox(height:10),
    _uploadTile(t('وێنەی ناسنامە یان کارتی تەندروستی','صورة الهوية أو البطاقة الصحية','ID or health card'),credential,()=>pick(true)),
    const SizedBox(height:10),_uploadTile(t('وێنەی پڕۆفایل','صورة الملف الشخصي','Profile photo'),photo,()=>pick(false)),const SizedBox(height:18),
    SizedBox(height:52,child:FilledButton.icon(onPressed:() async {
      if(name.text.trim().isEmpty||phone.text.trim().isEmpty||age.text.trim().isEmpty||location.text.trim().isEmpty||email.text.trim().isEmpty||password.text.length<8||credential==null){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('تکایە خانە پێویستەکان، وشەی نهێنی و وێنەی بەڵگەنامەکە پڕ بکە.','يرجى إكمال الحقول الأساسية وكلمة المرور وصورة الوثيقة.','Complete the required fields, password and document photo.'))));return;}
      try {
        final userCredential=await VitarinAuthService.createPendingEmailAccount(email:email.text.trim(),password:password.text);
        if(!mounted)return;
        Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>RegistrationPhoneVerificationPage(language:widget.language,onLanguageChanged:widget.onLanguageChanged,user:userCredential.user!,phone:phone.text.trim(),isStaff:true,role:canonicalStaffRole(widget.role),fullName:name.text.trim(),age:age.text.trim(),location:location.text.trim(),email:email.text.trim(),profilePhotoPath:photo?.path,credentialPath:credential?.path,hasChronicDisease:hasChronicDisease??false,chronicDiseases:List.of(selectedChronicDiseases),chronicNote:chronicNote.text.trim())));
      } on FirebaseAuthException catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.message??e.code)));}
      catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(t('نەتوانرا هەژمارەکە دروست بکرێت.','تعذر إنشاء الحساب.','Could not create the account.'))));}
    },icon:const Icon(Icons.send_rounded),label:Text(t('بەردەوامبوون بۆ پشتڕاستکردنەوە','المتابعة للتحقق','Continue to verification'))))
  ])))
  Widget _uploadTile(String title,XFile? file,VoidCallback onTap)=>Card(child:ListTile(leading:CircleAvatar(backgroundColor:const Color(0xFFEAF7F4),backgroundImage:file==null?null:FileImage(File(file.path)),child:file==null?const Icon(Icons.badge_outlined,color:VitarinApp.teal):null),title:Text(title),subtitle:Text(file==null?t('داواکراوە','مطلوب','Required'):t('بارکراوە','تم الرفع','Uploaded')),trailing:const Icon(Icons.upload_file),onTap:onTap));
}

class ManagerControlPage extends StatefulWidget {
  final AppLanguage language; const ManagerControlPage({super.key,required this.language});
  @override State<ManagerControlPage> createState()=>_ManagerControlPageState();
}
class _ManagerControlPageState extends State<ManagerControlPage>{
  @override void initState(){super.initState();_loadCloudRegistrations();}
  Future<void> _loadCloudRegistrations() async {
    if (!BackendConfig.enabled || VitarinAuthService.auth.currentUser == null) return;
    try {
      final rows = await VitarinBackend.pendingRegistrations();
      for (final row in rows) {
        final id = '${row['id'] ?? ''}';
        if (id.isEmpty || vitarinConfig.registrationRequests.any((r)=>r.id==id)) continue;
        vitarinConfig.registrationRequests.add(_registrationFromJson(row));
      }
      vitarinConfig.notify();
    } catch (_) {}
  }
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  Future<void> _editService(ServiceConfig s) async {
    final title = TextEditingController(text: s.titleKu);
    final sub = TextEditingController(text: s.subtitleKu);
    double price = s.price;
    await showDialog(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: Text(t('دەستکاری خزمەتگوزاری', 'تعديل الخدمة', 'Edit service')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: title, decoration: InputDecoration(labelText: t('ناو', 'الاسم', 'Name'))),
                TextField(controller: sub, maxLines: 3, decoration: InputDecoration(labelText: t('وەسف', 'الوصف', 'Description'))),
                const SizedBox(height: 10),
                Text('${t('نرخ', 'السعر', 'Price')}: ${price.toStringAsFixed(0)}'),
                Slider(value: price.clamp(0, 100000), min: 0, max: 100000, divisions: 100, onChanged: (v) => setD(() => price = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('پاشگەزبوونەوە', 'إلغاء', 'Cancel'))),
            FilledButton(
              onPressed: () {
                s.titleKu = title.text.trim().isEmpty ? s.titleKu : title.text.trim();
                s.subtitleKu = sub.text.trim();
                s.price = price;
                vitarinConfig.saveManagerSetting('serviceEdited', true, audit: 'دەستکاری خزمەتگوزاری: ${s.titleKu}');
                vitarinConfig.saveManagerCollections();
                vitarinConfig.notify();
                Navigator.pop(c);
              },
              child: Text(t('پاشەکەوتکردن', 'حفظ', 'Save')),
            ),
          ],
        ),
      ),
    );
  }
  Future<void> _addService()async{final title=TextEditingController();final sub=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(t('زیادکردنی خزمەتگوزاری','إضافة خدمة','Add service')),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:title,decoration:InputDecoration(labelText:t('ناو','الاسم','Name'))),TextField(controller:sub,decoration:InputDecoration(labelText:t('وەسف','الوصف','Description')))]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:Text(t('پاشگەزبوونەوە','إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(c,true),child:Text(t('زیادکردن','إضافة','Add')))]));if(ok==true&&title.text.trim().isNotEmpty){final serviceName=title.text.trim();vitarinConfig.services.add(ServiceConfig(type:ServiceType.custom,icon:Icons.medical_services_outlined,titleKu:serviceName,subtitleKu:sub.text.trim()));vitarinConfig.saveManagerSetting('serviceAdded', true, audit:'خزمەتگوزاری زیادکرا: $serviceName');vitarinConfig.saveManagerCollections();vitarinConfig.notify();}}
  Future<void> _addModule()async{final c=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(x)=>AlertDialog(title:Text(t('زیادکردنی بەش','إضافة قسم','Add module')),content:TextField(controller:c,decoration:InputDecoration(labelText:t('ناوی بەش','اسم القسم','Module name'))),actions:[TextButton(onPressed:()=>Navigator.pop(x,false),child:Text(t('پاشگەزبوونەوە','إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(x,true),child:Text(t('زیادکردن','إضافة','Add')))]));if(ok==true&&c.text.trim().isNotEmpty){final moduleName=c.text.trim();vitarinConfig.modules.add(moduleName);vitarinConfig.moduleEnabled[moduleName]=true;vitarinConfig.saveManagerSetting('moduleAdded', true, audit:'بەشی نوێ زیادکرا: $moduleName');vitarinConfig.saveManagerCollections();vitarinConfig.notify();}}
  void _review(RegistrationRequest r){showDialog(context:context,builder:(c)=>AlertDialog(title:Text(t('داواکاریی تۆمارکردن','طلب التسجيل','Registration request')),content:SingleChildScrollView(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${t('ناوی سیانی','الاسم الثلاثي','Full name')}: ${r.fullName}'),Text('${t('ڕۆڵ','الدور','Role')}: ${staffRoleLabel(r.role,t)}'),Text('${t('ژمارە','الهاتف','Phone')}: ${r.phone}'),Text('${t('تەمەن','العمر','Age')}: ${r.age}'),Text('${t('لۆکەیشن','الموقع','Location')}: ${r.location}'),Text('${t('ئیمەیڵ','البريد','Email')}: ${r.email}'),Text('${t('نەخۆشییە درێژخایەنەکان','الأمراض المزمنة','Chronic diseases')}: ${r.hasChronicDisease ? (r.chronicDiseases.isEmpty ? 'بەڵێ' : r.chronicDiseases.join('، ')) : 'نەخێر'}'),if(r.chronicNote.isNotEmpty)Text('${t('تێبینی','ملاحظة','Note')}: ${r.chronicNote}'),if(r.photoPath!=null)Padding(padding:const EdgeInsets.only(top:10),child:Image.file(File(r.photoPath!),height:120)),if(r.credentialPath!=null)Padding(padding:const EdgeInsets.only(top:10),child:Image.file(File(r.credentialPath!),height:160))])),actions:[TextButton(onPressed:()async{try{await vitarinConfig.setRequestStatus(r,RegistrationStatus.rejected);if(c.mounted)Navigator.pop(c);}catch(e){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text('$e')));}},child:Text(t('ڕەتکردنەوە','رفض','Reject'))),FilledButton(onPressed:()async{try{await vitarinConfig.setRequestStatus(r,RegistrationStatus.approved);if(c.mounted)Navigator.pop(c);}catch(e){if(c.mounted)ScaffoldMessenger.of(c).showSnackBar(SnackBar(content:Text('$e')));}},child:Text(t('قبوڵکردن','موافقة','Approve')))]));}

  @override Widget build(BuildContext context)=>Directionality(textDirection:widget.language==AppLanguage.english?TextDirection.ltr:TextDirection.rtl,child:AnimatedBuilder(animation:vitarinConfig,builder:(context,_)=>Scaffold(appBar:AppBar(title:Text(t('کۆنترۆڵی بەڕێوبەر','لوحة تحكم المدير','Manager control')),centerTitle:true),body:ListView(padding:const EdgeInsets.all(16),children:[
    _sectionTitle(t('داواکارییەکانی تۆمارکردن','طلبات التسجيل','Registration approvals')),
    ...vitarinConfig.registrationRequests.where((r)=>r.status==RegistrationStatus.pending).map((r)=>Card(child:ListTile(leading:Icon(r.isStaff?Icons.badge:Icons.person,color:VitarinApp.teal),title:Text(r.fullName),subtitle:Text('${r.role} • ${r.phone}'),trailing:TextButton(onPressed:()=>_review(r),child:Text(t('پشکنین','مراجعة','Review')))))),
    if(vitarinConfig.registrationRequests.where((r)=>r.status==RegistrationStatus.pending).isEmpty)Padding(padding:const EdgeInsets.all(12),child:Text(t('هیچ داواکارییەکی چاوەڕوان نییە.','لا توجد طلبات معلقة.','No pending requests.'))),
    _sectionTitle(t('کۆنترۆڵی سەرەکی','التحكم الأساسي','Core control')),
    _sw('بەشی نەخۆش',vitarinConfig.patientEnabled,(v){vitarinConfig.patientEnabled=v;vitarinConfig.saveManagerSetting('patientEnabled',v,audit:'بەشی نەخۆش ${v ? 'چالاک' : 'ناچالاک'} کرا');}),_sw('بەشی ستاف',vitarinConfig.staffEnabled,(v){vitarinConfig.staffEnabled=v;vitarinConfig.saveManagerSetting('staffEnabled',v,audit:'بەشی ستاف ${v ? 'چالاک' : 'ناچالاک'} کرا');}),SwitchListTile(value:true,onChanged:null,title:Text(t('پەسەندکردنی تۆمارکردن — هەمیشە چالاک', 'موافقة التسجيل — مفعلة دائماً', 'Registration approval — always required')),subtitle:Text(t('هەر نەخۆش و ستافێک پێش چوونەژوورەوە دەبێت بەڕێوبەر قبوڵی بکات.','يجب أن يوافق المدير على كل مريض وموظف قبل الدخول.','Every patient and staff member must be approved by the manager before access.'))),_sw('فریاکەوتنی خێرا',vitarinConfig.emergencyEnabled,(v){vitarinConfig.emergencyEnabled=v;vitarinConfig.saveManagerSetting('emergencyEnabled',v,audit:'فریاکەوتنی خێرا ${v ? 'چالاک' : 'ناچالاک'} کرا');}),_sw('پارەدان بە نەقد',vitarinConfig.cashPaymentEnabled,(v){vitarinConfig.cashPaymentEnabled=v;vitarinConfig.saveManagerSetting('cashPaymentEnabled',v,audit:'پارەدان بە کاش ${v ? 'چالاک' : 'ناچالاک'} کرا');}),_sw('دابەشکردنی خۆکارانەی ستاف',vitarinConfig.autoStaffAssignment,(v){vitarinConfig.autoStaffAssignment=v;vitarinConfig.saveManagerSetting('autoStaffAssignment',v,audit:'دابەشکردنی خۆکارانەی ستاف ${v ? 'چالاک' : 'ناچالاک'} کرا');}),_sw('پەسەندکردنی ناردنی ستاف بۆ فریاکەوتن لەلایەن بەڕێوبەر/ئەدمین',vitarinConfig.managerEmergencyApproval,(v){vitarinConfig.managerEmergencyApproval=v;vitarinConfig.saveManagerSetting('managerEmergencyApproval',v,audit:'پەسەندکردنی فریاکەوتن ${v ? 'چالاک' : 'ناچالاک'} کرا');}),
    ListTile(title:Text(t('کەمترین تەمەن','الحد الأدنى للعمر','Minimum age')),subtitle:Text('${vitarinConfig.minimumPatientAge}'),trailing:DropdownButton<int>(value:vitarinConfig.minimumPatientAge,items:[14,15,16,18].map((x)=>DropdownMenuItem(value:x,child:Text('$x'))).toList(),onChanged:(v){if(v!=null){vitarinConfig.minimumPatientAge=v;vitarinConfig.saveManagerSetting('minimumPatientAge',v,audit:'کەمترین تەمەن گۆڕدرا بۆ $v');}})) ,
    ListTile(title:Text(t('کەمترین کات بۆ داواکاری','الحد الأدنى للحجز','Minimum booking lead time')),subtitle:Text('${vitarinConfig.minimumBookingHours} ${t('کاتژمێر','ساعات','hours')}'),trailing:DropdownButton<int>(value:vitarinConfig.minimumBookingHours,items:[1,2,3,4,6,12,24].map((x)=>DropdownMenuItem(value:x,child:Text('$x'))).toList(),onChanged:(v){if(v!=null){vitarinConfig.minimumBookingHours=v;vitarinConfig.saveManagerSetting('minimumBookingHours',v,audit:'کەمترین کاتی داواکاری گۆڕدرا بۆ $v کاتژمێر');}})) ,
    _sectionTitle(t('هەموو بەشەکان','جميع الأقسام','All modules')),
    ...vitarinConfig.modules.map((m)=>SwitchListTile(value:vitarinConfig.moduleEnabled[m]??true,onChanged:(v){vitarinConfig.saveModuleState(m,v);},title:Text(m))),
    OutlinedButton.icon(onPressed:_addModule,icon:const Icon(Icons.add),label:Text(t('زیادکردنی بەشێکی نوێ','إضافة قسم جديد','Add new module'))),
    _sectionTitle(t('خزمەتگوزارییەکان','الخدمات','Services')),
    ...vitarinConfig.services.map((s)=>Card(child:ListTile(leading:Icon(s.icon,color:VitarinApp.teal),title:Text(s.titleKu),subtitle:Text('${s.subtitleKu}\n${t('نرخ','السعر','Price')}: ${s.price.toStringAsFixed(0)}'),trailing:Wrap(children:[Switch(value:s.enabled,onChanged:(v)=>vitarinConfig.toggleService(s,v)),IconButton(onPressed:()=>_editService(s),icon:const Icon(Icons.edit)),if(s.type==ServiceType.custom)IconButton(onPressed:(){vitarinConfig.services.remove(s);vitarinConfig.saveManagerCollections();vitarinConfig.notify();},icon:const Icon(Icons.delete_outline))])))),
    OutlinedButton.icon(onPressed:_addService,icon:const Icon(Icons.add),label:Text(t('زیادکردنی خزمەتگوزاری','إضافة خدمة','Add service'))),
    _sectionTitle(t('نەخۆشییە درێژخایەنەکان','الأمراض المزمنة','Chronic diseases')),
    ...vitarinConfig.chronicDiseaseOptions.map((d)=>ListTile(title:Text(d),trailing:d=='هیچکام لەمە نییە'?const SizedBox.shrink():IconButton(onPressed:(){vitarinConfig.chronicDiseaseOptions.remove(d);vitarinConfig.saveManagerCollections();vitarinConfig.notify();},icon:const Icon(Icons.delete_outline)))),
    OutlinedButton.icon(onPressed:()async{final c=TextEditingController();final ok=await showDialog<bool>(context:context,builder:(x)=>AlertDialog(title:Text(t('زیادکردنی نەخۆشییەکی درێژخایەن','إضافة مرض مزمن','Add chronic disease')),content:TextField(controller:c,decoration:InputDecoration(labelText:t('ناوی نەخۆشی','اسم المرض','Disease name'))),actions:[TextButton(onPressed:()=>Navigator.pop(x,false),child:Text(t('پاشگەزبوونەوە','إلغاء','Cancel'))),FilledButton(onPressed:()=>Navigator.pop(x,true),child:Text(t('زیادکردن','إضافة','Add')))]));if(ok==true&&c.text.trim().isNotEmpty){vitarinConfig.chronicDiseaseOptions.add(c.text.trim());vitarinConfig.saveManagerCollections();vitarinConfig.notify();}},icon:const Icon(Icons.add),label:Text(t('زیادکردنی نەخۆشی','إضافة مرض','Add disease'))),
    _sectionTitle(t('زانیارییەکان','البيانات','Data fields')),

    ...vitarinConfig.fields.entries.map((e)=>SwitchListTile(value:e.value,onChanged:(v){vitarinConfig.fields[e.key]=v;vitarinConfig.saveManagerCollections();vitarinConfig.notify();},title:Text(e.key))),
    _sectionTitle(t('ئەدمین چی ببینێت؟','ما الذي يراه المدير الإداري؟','What can an admin see?')),
    ...vitarinConfig.adminVisibleFields.entries.map((e)=>SwitchListTile(value:e.value,onChanged:(v){vitarinConfig.saveAdminFieldState(e.key,v);},title:Text(e.key),subtitle:Text(t('تەنها بۆ ئەدمینەکان؛ بەڕێوبەر دەستگەیشتنی تەواوی هەیە.','للإداريين فقط؛ المدير لديه وصول كامل.','For admins only; manager has full access.')))),
    _sectionTitle(t('ڕۆڵ و دەسەڵات','الأدوار والصلاحيات','Roles & permissions')),
    ...vitarinConfig.permissions.entries.map((e)=>SwitchListTile(value:e.value,onChanged:(v){vitarinConfig.permissions[e.key]=v;vitarinConfig.saveManagerCollections();vitarinConfig.notify();},title:Text(e.key))),
    Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:const Color(0xFFFFF8E8),borderRadius:BorderRadius.circular(15)),child:Text(t('بنەمای سیستەم: بەڕێوبەر دەستگەیشتنی تەواوی هەیە و دەتوانێت بەش، خزمەتگوزاری، ڕێکخستن و دەسەڵات زیاد/کەم/چالاک/ناچالاک بکات. هەر کەسێک پێش چوونەژوورەوە پێویستی بە پەسەندکردنی بەڕێوبەر هەیە.','المدير يملك وصولاً كاملاً ويمكنه تعديل الأقسام والخدمات والصلاحيات. لا يدخل أي مستخدم قبل الموافقة.','The manager has full control. Users cannot enter before approval.'))), 
  ]))));
  Widget _sectionTitle(String s)=>Padding(padding:const EdgeInsets.only(top:22,bottom:8),child:Text(s,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800)));
  Widget _sw(String title,bool value,ValueChanged<bool> onChanged)=>SwitchListTile(value:value,onChanged:onChanged,title:Text(title));
}

enum ServiceType { treatment, care, injection, cannula, vitals, urinary, ng, blood, vip, results, emergency, postOp, custom }

class _HomeService {
  final IconData icon; final String title, subtitle; final ServiceType type;
  _HomeService(this.icon, this.title, this.subtitle, this.type);
}

class _ServiceCard extends StatelessWidget {
  final _HomeService service; final AppLanguage language; final VoidCallback onTap;
  const _ServiceCard({required this.service, required this.language, required this.onTap});
  @override Widget build(BuildContext context) => Card(margin: EdgeInsets.zero, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE0EBE8))), child: InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [Container(width: 52, height: 52, decoration: BoxDecoration(color: const Color(0xFFEAF7F4), borderRadius: BorderRadius.circular(15)), child: Icon(service.icon, color: VitarinApp.teal, size: 27)), const SizedBox(width: 13), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(service.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(service.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.45))])), const Icon(Icons.chevron_left_rounded, color: Colors.black38)]))))
}

class ServiceRequestPage extends StatefulWidget {
  final _HomeService service; final AppLanguage language;
  const ServiceRequestPage({super.key,required this.service,required this.language});
  @override State<ServiceRequestPage> createState()=>_ServiceRequestPageState();
}
class _ServiceRequestPageState extends State<ServiceRequestPage>{
  bool doctorNeeded=false;String duration='12';int vipDays=1;DateTime? selectedDate;TimeOfDay? selectedTime;final notes=TextEditingController();final location=TextEditingController();final locationNote=TextEditingController();final surgeryDate=TextEditingController();final surgeryInfo=TextEditingController();final emergencyInfo=TextEditingController();final List<String> selectedTests=[];
  String t(String ku,String ar,String en)=>widget.language==AppLanguage.kurdish?ku:widget.language==AppLanguage.arabic?ar:en;
  @override void dispose(){for(final c in [notes,location,locationNote,surgeryDate,surgeryInfo,emergencyInfo]){c.dispose();}super.dispose();}
  DateTime get minTime=>DateTime.now().add(Duration(hours:vitarinConfig.minimumBookingHours));

class PatientProfilePage extends StatefulWidget {
  final AppLanguage language;
  const PatientProfilePage({super.key, required this.language});

  @override
  State<PatientProfilePage> createState() => _PatientProfilePageState();
}
class _PatientProfilePageState extends State<PatientProfilePage> {
  XFile? photo;

  String t(String ku, String ar, String en) {
    if (widget.language == AppLanguage.kurdish) return ku;
    if (widget.language == AppLanguage.arabic) return ar;
    return en;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('پڕۆفایلی نەخۆش', 'ملف المريض', 'Patient Profile')),
        backgroundColor: VitarinApp.teal,
      ),
body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ProfileRow(
            Icons.person,
            t('ناوی نەخۆش', 'اسم المريض', 'Patient Name'),
            'یوسف',
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    t('زانیارییەکانی پڕۆفایل دەستکاری دەکرێن', 'يمكن تعديل معلومات الملف', 'Profile can be edited here'),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit_rounded),
            label: Text(t('دەستکاریکردنی پڕۆفایل', 'تعديل الملف', 'Edit profile')),
),
        ],
      ),
    );
  }
}










class _ProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ProfileRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEDF6E8)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF2E7D32)),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: Colors.black54,
            ),
          ),
        ],
      ),
    );
  }
}