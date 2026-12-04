import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/patient.dart';
import '../models/appointment.dart';
import '../models/invoice.dart';
import '../models/inventory_item.dart';

class ApiService {
  static const String githubCloudDataUrl =
      'https://raw.githubusercontent.com/Sanjuantony2255/manjalydentalcare/main/clinic_data.json';
  static const String spreadsheetId = '1MuzymftW2wzDV5C-ljLKXHo_NyqK6Xxp-PlI7pqbhls';
  static const String defaultScriptUrl =
      'https://script.google.com/macros/s/AKfycbyC1zFwfNFa8w-wLJGdEE9ladkNL2rZk-gIfx68CX76upxyQrI1Lar8Tb6BGEvLX4q0/exec';

  static const String patientsSheetCsvUrl =
      'https://docs.google.com/spreadsheets/d/$spreadsheetId/gviz/tq?tqx=out:csv&sheet=Patients';
  static const String appointmentsSheetCsvUrl =
      'https://docs.google.com/spreadsheets/d/$spreadsheetId/gviz/tq?tqx=out:csv&sheet=Appointments';
  static const String invoicesSheetCsvUrl =
      'https://docs.google.com/spreadsheets/d/$spreadsheetId/gviz/tq?tqx=out:csv&sheet=Invoices';

  /// Posts appointment to Google Apps Script / Google Calendar
  static Future<bool> syncAppointmentOnline(Appointment apt) async {
    try {
      final response = await http.post(
        Uri.parse(defaultScriptUrl),
        body: {
          'action': 'addAppointment',
          'patientName': apt.patientName,
          'phone': apt.phone,
          'opNumber': apt.opNumber,
          'doctor': apt.doctor,
          'date': apt.date,
          'time': apt.timeSlot,
          'timeSlot': apt.timeSlot,
          'reason': apt.reason,
          'notes': apt.notes,
        },
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    }
  }

  /// Reschedules an appointment in the Google Cloud database
  static Future<bool> rescheduleAppointmentOnline(
    String appointmentId,
    String phone,
    String newDate,
    String newTime,
    String doctor,
    String notes,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(defaultScriptUrl),
        body: {
          'action': 'rescheduleAppointment',
          'appointmentId': appointmentId,
          'phone': phone,
          'newDate': newDate,
          'newTime': newTime,
          'doctor': doctor,
          'notes': notes,
        },
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    }
  }

  /// Updates status in Google Apps Script (e.g. Completed / Cancelled / Upcoming)
  static Future<bool> updateAppointmentStatusOnline(
    String appointmentId,
    String newStatus,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(defaultScriptUrl),
        body: {
          'action': 'updateAppointmentStatus',
          'appointmentId': appointmentId,
          'status': newStatus,
        },
      ).timeout(const Duration(seconds: 10));

      return response.statusCode == 200 || response.statusCode == 302;
    } catch (_) {
      return false;
    }
  }

  /// Posts patient registration and invoice to Google Apps Script & Google Sheet and returns decoded JSON on success.
  static Future<Map<String, dynamic>?> syncRegistrationOnlineWithResult(Patient patient, Invoice invoice) async {
    try {
      final resolvedAddress = patient.address.isNotEmpty ? patient.address : patient.email;
      final response = await http.post(
        Uri.parse(defaultScriptUrl),
        body: {
          'action': 'patientRegistration',
          'fullName': patient.name,
          'name': patient.name,
          'phone': patient.phone,
          'age': patient.age > 0 ? patient.age.toString() : '',
          'dob': patient.dob.isNotEmpty ? patient.dob : (patient.age > 0 ? '${patient.age} yrs' : ''),
          'gender': patient.gender,
          'address': resolvedAddress,
          'email': resolvedAddress,
          'opNumber': patient.opNumber,
          'op': patient.opNumber,
          'doctor': patient.doctor,
          'doctorConsulted': patient.doctor,
          'medicalHistory': patient.medicalHistory,
          'drugAllergies': patient.drugAllergies,
          'diseaseHistory': patient.diseaseHistory,
          'treatment': invoice.treatment.isNotEmpty ? invoice.treatment : patient.diseaseHistory,
          'treatmentCharge': invoice.treatmentCharge.toString(),
          'treatmentNos': invoice.treatmentNos.toString(),
          'treatmentRate': invoice.treatmentRate.toString(),
          'customCharges': jsonEncode(invoice.customCharges.map((c) => c.toJson()).toList()),
          'consultationCharge': invoice.consultationCharge.toString(),
          'xrayCharge': invoice.xrayCharge.toString(),
          'pharmacyCharge': invoice.pharmacyCharge.toString(),
          'totalAmount': invoice.totalAmount.toString(),
          'advancePayment': invoice.advancePayment.toString(),
          'balanceRemaining': invoice.balanceRemaining.toString(),
          'paymentMode': invoice.paymentMode,
          'notes': invoice.notes,
          'date': invoice.date,
          'timestamp': invoice.date,
          'lastVisitDate': invoice.date,
          'invoiceNumber': invoice.id,
          'invoiceNo': invoice.id,
        },
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            if (decoded['status'] == 'error') return null;
            return decoded;
          }
          if (decoded is Map) {
            final map = Map<String, dynamic>.from(decoded);
            if (map['status'] == 'error') return null;
            return map;
          }
        } catch (_) {}
        return {'status': 'success'};
      }
      if (response.statusCode == 302) {
        final loc = response.headers['location'];
        if (loc != null && loc.isNotEmpty) {
          try {
            final redir = await http.get(Uri.parse(loc)).timeout(const Duration(seconds: 8));
            if (redir.statusCode == 200) {
              try {
                final decoded = jsonDecode(redir.body);
                if (decoded is Map) {
                  final map = Map<String, dynamic>.from(decoded);
                  if (map['status'] == 'error') return null;
                  return map;
                }
              } catch (_) {}
              return {'status': 'success'};
            }
          } catch (_) {}
        }
        return {'status': 'success'};
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Posts patient registration and invoice to Google Apps Script & Google Sheet
  static Future<bool> syncRegistrationOnline(Patient patient, Invoice invoice) async {
    final res = await syncRegistrationOnlineWithResult(patient, invoice);
    return res != null;
  }

  /// Parses CSV table data handling leading empty cells, quoted fields, and embedded commas/newlines.
  static List<List<String>> _parseCsv(String csv) {
    final List<List<String>> rows = [];
    List<String> row = [];
    final cell = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < csv.length; i++) {
      final ch = csv[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < csv.length && csv[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        row.add(cell.toString().trim());
        cell.clear();
      } else if (ch == '\r' || ch == '\n') {
        if (ch == '\r' && i + 1 < csv.length && csv[i + 1] == '\n') i++;
        row.add(cell.toString().trim());
        cell.clear();
        if (row.any((c) => c.isNotEmpty)) {
          rows.add(row);
        }
        row = [];
      } else {
        cell.write(ch);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString().trim());
      if (row.any((c) => c.isNotEmpty)) {
        rows.add(row);
      }
    }
    return rows;
  }

  /// Dynamically locates the column index from header row based on pattern priority
  static int _findCol(List<String> headers, List<String> patterns, int fallback, {List<String> excludes = const []}) {
    for (final p in patterns) {
      final lp = p.toLowerCase();
      for (int i = 0; i < headers.length; i++) {
        final h = headers[i].toLowerCase().trim();
        if (excludes.any((ex) => h.contains(ex.toLowerCase()))) continue;
        if (lp == 'id' || lp == 'op') {
          if (h == lp || h.startsWith('$lp ') || h.endsWith(' $lp') || h.contains(' $lp ')) return i;
        } else if (h.contains(lp)) {
          return i;
        }
      }
    }
    return fallback;
  }

  /// Strips non-alphanumeric characters for dash-insensitive OP comparison.
  static String normalizeOpKey(String op) => op.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Matches an OP number against a user search query (exact, substring, or dash/space-insensitive).
  static bool matchesOpQuery(String op, String rawQuery) {
    final opLower = op.trim().toLowerCase();
    final qLower = rawQuery.trim().toLowerCase();
    if (opLower.isEmpty || qLower.isEmpty) return false;
    if (opLower.contains(qLower)) return true;
    final opClean = normalizeOpKey(op);
    final qClean = normalizeOpKey(rawQuery);
    return qClean.length >= 2 && opClean.contains(qClean);
  }

  /// Strips non-digit characters from a phone or identifier string.
  static String _digitsOnly(String val) => val.replaceAll(RegExp(r'\D'), '');

  /// Returns the trailing 10 digits for normalized phone comparisons, or raw digits if shorter.
  static String _last10Digits(String val) {
    final d = _digitsOnly(val);
    return d.length >= 10 ? d.substring(d.length - 10) : d;
  }

  /// Extracts a numeric age from either an explicit age value or a "25 yrs" DOB field.
  static int _extractAge(String dobVal, dynamic ageVal) {
    if (ageVal != null) {
      final parsed = int.tryParse(ageVal.toString().replaceAll(RegExp(r'\D'), ''));
      if (parsed != null && parsed > 0 && parsed < 150) return parsed;
    }
    final dobMatch = RegExp(r'\b(\d{1,3})\s*(?:yrs?|years?)\b', caseSensitive: false).firstMatch(dobVal);
    if (dobMatch != null) {
      final parsed = int.tryParse(dobMatch.group(1)!);
      if (parsed != null && parsed > 0 && parsed < 150) return parsed;
    }
    return 0;
  }

  /// Checks if a patient record matches a name/phone/OP query without confusing family members sharing a phone.
  static bool samePatientIdentity(Patient a, {String name = '', String phone = '', String opNumber = ''}) {
    final qOp = opNumber.trim().toLowerCase();
    final aOp = a.opNumber.trim().toLowerCase();
    if (qOp.isNotEmpty && aOp.isNotEmpty) {
      if (qOp == aOp) return true;
      final qKey = normalizeOpKey(qOp);
      final aKey = normalizeOpKey(aOp);
      if (qKey.length >= 2 && qKey == aKey) return true;
      return false;
    }

    final qName = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final aName = a.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final qDigits = _digitsOnly(phone);
    final aDigits = _digitsOnly(a.phone);
    final q10 = _last10Digits(phone);
    final a10 = _last10Digits(a.phone);

    final samePhone = (q10.isNotEmpty && a10.isNotEmpty && q10 == a10) ||
        (qDigits.isNotEmpty && aDigits.isNotEmpty && qDigits == aDigits);
    final sameName = qName.isNotEmpty && aName.isNotEmpty &&
        (aName == qName || aName.contains(qName) || qName.contains(aName));

    if (samePhone && sameName) return true;
    if (samePhone && qName.isEmpty) return true;
    if (qDigits.isEmpty && sameName) return true;
    return false;
  }

  /// Queries the Apps Script search endpoint for matching patients in Google Sheets.
  static Future<List<Patient>> searchPatientsInCloud(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];
    try {
      final uri = Uri.parse(defaultScriptUrl).replace(queryParameters: {
        'action': 'search',
        'query': trimmed,
      });
      final response = await http.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final list = decoded is Map
            ? ((decoded['data'] as List?) ?? (decoded['patients'] as List?) ?? [])
            : (decoded is List ? decoded : []);
        final invList = decoded is Map ? (decoded['invoices'] as List? ?? []) : [];

        final List<Patient> results = [];
        for (final item in list) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final name = (map['fullName'] ?? map['patientName'] ?? map['name'] ?? '').toString().trim();
          final phone = (map['phone'] ?? '').toString().trim();
          final op = (map['opNumber'] ?? map['op'] ?? '').toString().trim();
          final dob = (map['dob'] ?? '').toString().trim();
          final addr = (map['address'] ?? map['email'] ?? '').toString().trim();
          if (name.isEmpty && phone.isEmpty && op.isEmpty) continue;

          final age = _extractAge(dob, map['age']);
          final gender = (map['gender'] ?? 'Female').toString().trim();
          final doctor = (map['doctorConsulted'] ?? map['doctor'] ?? '').toString().trim();
          final regDate = (map['registrationDate'] ?? map['timestamp'] ?? map['date'] ?? '').toString().trim();
          final idVal = (map['id'] ?? '').toString().trim();

          final exIdx = results.indexWhere((p) => samePatientIdentity(p, name: name, phone: phone, opNumber: op));
          if (exIdx >= 0) {
            final ex = results[exIdx];
            results[exIdx] = ex.copyWith(
              opNumber: ex.opNumber.isNotEmpty ? ex.opNumber : op,
              age: ex.age > 0 ? ex.age : age,
              dob: ex.dob.isNotEmpty ? ex.dob : dob,
              address: ex.address.isNotEmpty ? ex.address : addr,
              gender: ex.gender.isNotEmpty && ex.gender != 'Not Specified' ? ex.gender : gender,
            );
          } else {
            results.add(Patient(
              id: idVal.isNotEmpty ? idVal : (op.isNotEmpty ? 'PAT-$op' : 'PAT-$phone'),
              opNumber: op,
              name: name,
              phone: phone,
              dob: dob,
              age: age,
              address: addr,
              gender: gender,
              doctor: doctor,
              registrationDate: regDate,
            ));
          }
        }

        // Backfill missing OP or address from returned invoices list
        for (final invItem in invList) {
          if (invItem is! Map) continue;
          final iMap = Map<String, dynamic>.from(invItem);
          final iName = (iMap['fullName'] ?? iMap['patientName'] ?? '').toString().trim();
          final iPhone = (iMap['phone'] ?? '').toString().trim();
          final iOp = (iMap['opNumber'] ?? iMap['op'] ?? '').toString().trim();
          final iAddr = (iMap['address'] ?? iMap['email'] ?? '').toString().trim();
          if (iOp.isEmpty && iAddr.isEmpty) continue;
          for (int i = 0; i < results.length; i++) {
            if (samePatientIdentity(results[i], name: iName, phone: iPhone, opNumber: iOp)) {
              results[i] = results[i].copyWith(
                opNumber: results[i].opNumber.isNotEmpty ? results[i].opNumber : iOp,
                address: results[i].address.isNotEmpty ? results[i].address : iAddr,
              );
            }
          }
        }

        return results;
      }
    } catch (_) {}
    return [];
  }

  /// Safely retrieves a cell value from a row avoiding RangeError exceptions
  static String _safeCell(List<String> row, int index) {
    if (index >= 0 && index < row.length) {
      return row[index].trim();
    }
    return '';
  }

  /// Appends a timestamp query parameter to bypass HTTP caching on sync.
  static String _withCacheBuster(String url) {
    final sep = url.contains('?') ? '&' : '?';
    return '$url${sep}_ts=${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Sends a POST JSON payload to Google Apps Script and follows 302 redirects if needed.
  static Future<Map<String, dynamic>?> _postJsonToScript(
    Map<String, dynamic> payload, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final response = await http
          .post(
            Uri.parse(defaultScriptUrl),
            headers: {'Content-Type': 'text/plain;charset=utf-8'},
            body: jsonEncode(payload),
          )
          .timeout(timeout);

      if (response.statusCode == 200 && response.body.isNotEmpty) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map) return Map<String, dynamic>.from(decoded);
      }
      if (response.statusCode == 302) {
        final loc = response.headers['location'];
        if (loc != null && loc.isNotEmpty) {
          final redir = await http.get(Uri.parse(loc)).timeout(const Duration(seconds: 10));
          if (redir.statusCode == 200 && redir.body.isNotEmpty) {
            final decoded = jsonDecode(redir.body);
            if (decoded is Map) return Map<String, dynamic>.from(decoded);
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Admin Force Delete All sheet data (requires verified admin password).
  static Future<Map<String, dynamic>> forceDeleteAllOnline(String adminPassword) async {
    final res = await _postJsonToScript({
      'action': 'forceDeleteAll',
      'password': adminPassword.trim(),
    });
    if (res == null) {
      return {'status': 'error', 'message': 'Could not reach Google Apps Script. Ensure Code.gs is deployed.'};
    }
    return res;
  }

  /// Imports a list of patient records into Google Sheets via Apps Script.
  static Future<Map<String, dynamic>> importPatientsOnline(List<Map<String, dynamic>> patientsList) async {
    final res = await _postJsonToScript(
      {
        'action': 'importPatients',
        'patients': patientsList,
      },
      timeout: const Duration(seconds: 25),
    );
    if (res == null) {
      return {'status': 'error', 'message': 'Could not reach Google Apps Script. Ensure Code.gs is deployed.'};
    }
    return res;
  }

  /// Parses CSV or JSON text into normalized patient maps for bulk import.
  static List<Map<String, dynamic>> parsePatientsImportText(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) return [];

    if (text.startsWith('[') || text.startsWith('{')) {
      try {
        final decoded = jsonDecode(text);
        final List rawList = decoded is List
            ? decoded
            : (decoded is Map && decoded['patients'] is List ? decoded['patients'] as List : [decoded]);
        final List<Map<String, dynamic>> out = [];
        for (final it in rawList) {
          if (it is! Map) continue;
          final m = Map<String, dynamic>.from(it);
          final name = (m['fullName'] ?? m['name'] ?? m['patientName'] ?? '').toString().trim();
          final phone = (m['phone'] ?? m['mobile'] ?? '').toString().trim();
          if (name.isEmpty && phone.isEmpty) continue;
          final rawDob = (m['dob'] ?? '').toString().trim();
          final ageInt = _extractAge(rawDob, m['age']);
          out.add({
            'opNumber': (m['opNumber'] ?? m['op'] ?? m['opNo'] ?? '').toString().trim(),
            'fullName': name,
            'phone': phone,
            'address': (m['address'] ?? m['email'] ?? '').toString().trim(),
            'age': ageInt > 0 ? ageInt.toString() : '',
            'dob': ageInt > 0 ? '$ageInt yrs' : rawDob,
            'gender': (m['gender'] ?? 'Not Specified').toString().trim(),
            'doctorConsulted': (m['doctorConsulted'] ?? m['doctor'] ?? 'Dr. Jeswin Jose BDS').toString().trim(),
            'medicalHistory': (m['medicalHistory'] ?? '').toString().trim(),
            'diseaseHistory': (m['diseaseHistory'] ?? m['treatment'] ?? '').toString().trim(),
          });
        }
        return out;
      } catch (_) {}
    }

    final rows = _parseCsv(text);
    if (rows.isEmpty) return [];
    final first = rows[0];
    final hasHeader = first.any((h) {
      final l = h.toLowerCase();
      return l.contains('name') || l.contains('phone') || l.contains('mobile') || l.contains('op') || l.contains('address');
    });

    int colOp = -1, colName = 0, colPhone = 1, colAddr = 2, colAge = 3, colGender = 4, colDoc = 5, colMed = 6, colDis = 7;
    if (hasHeader) {
      colOp = _findCol(first, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op', 'id'], -1, excludes: ['option', 'copy', 'hospital', 'operation', 'stop']);
      colName = _findCol(first, ['full name', 'patient name', 'name'], 0, excludes: ['doctor', 'dentist']);
      colPhone = _findCol(first, ['phone', 'mobile', 'contact', 'cell'], 1);
      colAddr = _findCol(first, ['address', 'place', 'location', 'city', 'email'], -1);
      colAge = _findCol(first, ['age', 'dob', 'birth'], -1);
      colGender = _findCol(first, ['gender', 'sex'], -1);
      colDoc = _findCol(first, ['doctor', 'consulted', 'dentist'], -1, excludes: ['charge', 'fee']);
      colMed = _findCol(first, ['medical'], -1);
      colDis = _findCol(first, ['disease', 'complaint', 'treatment'], -1, excludes: ['charge', 'rate', 'nos']);
    } else if (first.length >= 2 && RegExp(r'^(op|[a-z]{1,4}-?\d+)', caseSensitive: false).hasMatch(first[0]) && !RegExp(r'^\d{10}$').hasMatch(first[0])) {
      colOp = 0; colName = 1; colPhone = 2; colAddr = 3; colAge = 4; colGender = 5; colDoc = 6; colMed = 7; colDis = 8;
    }

    final List<Map<String, dynamic>> out = [];
    for (int i = hasHeader ? 1 : 0; i < rows.length; i++) {
      final r = rows[i];
      final name = _safeCell(r, colName);
      final phone = _safeCell(r, colPhone);
      if (name.isEmpty && phone.isEmpty) continue;
      final rawAge = colAge >= 0 ? _safeCell(r, colAge) : '';
      final ageInt = _extractAge(rawAge, rawAge);
      out.add({
        'opNumber': colOp >= 0 ? _safeCell(r, colOp) : '',
        'fullName': name,
        'phone': phone,
        'address': colAddr >= 0 ? _safeCell(r, colAddr) : '',
        'age': ageInt > 0 ? ageInt.toString() : '',
        'dob': ageInt > 0 ? '$ageInt yrs' : rawAge,
        'gender': (colGender >= 0 ? _safeCell(r, colGender) : '').isNotEmpty ? _safeCell(r, colGender) : 'Not Specified',
        'doctorConsulted': (colDoc >= 0 ? _safeCell(r, colDoc) : '').isNotEmpty ? _safeCell(r, colDoc) : 'Dr. Jeswin Jose BDS',
        'medicalHistory': colMed >= 0 ? _safeCell(r, colMed) : '',
        'diseaseHistory': colDis >= 0 ? _safeCell(r, colDis) : '',
      });
    }
    return out;
  }

  /// Fetches live data from GitHub Cloud repository AND Google Sheet cloud
  static Future<Map<String, dynamic>> fetchCloudData() async {
    final List<Patient> patients = [];
    final List<Appointment> appointments = [];
    final List<Invoice> invoices = [];
    final List<InventoryItem> inventory = [];
    bool patientsCloudOk = false;
    bool appointmentsCloudOk = false;
    bool invoicesCloudOk = false;

    // Helper checks to filter out any test dummy data
    bool isDummyPatient(String name, String phone, String id) {
      final n = name.trim().toLowerCase();
      final p = phone.trim();
      return n == 'test patient' || n == 'rajesh kumar' || n == 'ramesh kumar' ||
          p == '9845012345' || p == '9876543210' || p == '9998887776' ||
          p == '133564456156' || id == 'PAT-133564456156' || id == 'PAT-1001' || id == 'PAT-9876543210';
    }

    bool isDummyAppointment(String id, String name, String phone) {
      final n = name.trim().toLowerCase();
      final p = phone.trim();
      return n == 'test patient' || n == 'rajesh kumar' || n == 'ramesh kumar' ||
          p == '9845012345' || p == '9876543210' || p == '9998887776' ||
          id.contains('20261024-00') || id == 'APT-20261014-4821' || id == 'APT-20261013-2755';
    }

    bool isDummyInvoice(String id, String name) {
      final n = name.trim().toLowerCase();
      return n == 'test patient' || n == 'rajesh kumar' || n == 'ramesh kumar' ||
          id == 'INV-2026-001' || id == 'INV-20261013-3604' || id == 'INV-20261013-3503' ||
          id == 'INV-20261013-2386' || id == 'INV-20261014-9713';
    }

    // Direct Google Apps Script and Google Sheet fetching only (no static dummy data)
    // 1. Fetch Google Apps Script live Patients
    final List<Patient> livePatients = [];
    bool livePatientsEmpty = false;
    bool liveInvoicesEmpty = false;
    try {
      final res = await http.get(Uri.parse(_withCacheBuster('$defaultScriptUrl?action=getPatients'))).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        final data = jsonDecode(res.body);
        if (data is Map && data['status'] == 'success' && data['data'] is List) {
          patientsCloudOk = true;
          final listData = data['data'] as List;
          final repTotalInv = data['totalInvoices'];
          if (listData.isEmpty) {
            livePatientsEmpty = true;
            if (repTotalInv is num && repTotalInv == 0) {
              liveInvoicesEmpty = true;
            }
          }
          for (final item in listData) {
            final name = item['fullName']?.toString().trim() ?? '';
            final phone = item['phone']?.toString().trim() ?? '';
            if (name.isEmpty && phone.isEmpty) continue;
            if (isDummyPatient(name, phone, '')) continue;

            final email = item['email']?.toString().trim() ?? '';
            final rawAddr = item['address']?.toString().trim() ?? '';
            final resolvedAddr = rawAddr.isNotEmpty ? rawAddr : email;
            final dob = item['dob']?.toString().trim() ?? '';
            final parsedAge = _extractAge(dob, item['age']);
            final gender = item['gender']?.toString().trim() ?? 'Male';
            final doctor = item['doctorConsulted']?.toString().trim() ?? 'Dr. Jeswin Jose BDS';
            final medHistory = item['medicalHistory']?.toString().trim() ?? 'None';
            final diseaseHistory = item['diseaseHistory']?.toString().trim() ?? '';
            final latestVisit = item['latestVisit']?.toString().trim() ?? '2026-10-14';
            final visitsCount = (item['visitsCount'] as num?)?.toInt() ?? 1;
            final totalBilled = (item['totalBilled'] as num?)?.toDouble() ?? 0.0;

            String effectiveOp = item['opNumber']?.toString().trim() ?? '';
            if (effectiveOp.isEmpty && item['visits'] is List) {
              for (final v in item['visits']) {
                if (v is Map) {
                  final vOp = (v['opNumber'] ?? v['op'] ?? '').toString().trim();
                  if (vOp.isNotEmpty) {
                    effectiveOp = vOp;
                    break;
                  }
                }
              }
            }

            final List<VisitRecord> visits = [];
            if (item['visits'] is List) {
              for (final v in item['visits']) {
                if (v is Map) {
                  final vDate = v['date']?.toString() ?? v['timestamp']?.toString().split(' ').first ?? latestVisit;
                  final vDoc = v['doctor']?.toString() ?? v['doctorConsulted']?.toString() ?? doctor;
                  final vTreatDesc = v['treatment']?.toString() ?? v['notes']?.toString() ?? v['diseaseHistory']?.toString() ?? diseaseHistory;
                  final vNotes = v['notes']?.toString() ?? vTreatDesc;
                  final vInvNo = v['invoiceId']?.toString() ?? v['invoiceNo']?.toString() ?? 'INV-SHEET';
                  final vTot = (v['amount'] as num?)?.toDouble() ?? (v['totalAmount'] as num?)?.toDouble() ?? 0.0;
                  final vConsult = (v['consultationCharge'] as num?)?.toDouble() ?? double.tryParse(v['consultationCharge']?.toString() ?? '') ?? 0.0;
                  final vXray = (v['xrayCharge'] as num?)?.toDouble() ?? double.tryParse(v['xrayCharge']?.toString() ?? '') ?? 0.0;
                  final vPharm = (v['pharmacyCharge'] as num?)?.toDouble() ?? double.tryParse(v['pharmacyCharge']?.toString() ?? '') ?? 0.0;
                  final vAdvance = (v['advancePayment'] as num?)?.toDouble() ?? double.tryParse((v['advancePayment'] ?? v['advancePaid'] ?? v['advance'])?.toString() ?? '') ?? 0.0;
                  final vBalance = (v['balanceRemaining'] as num?)?.toDouble() ?? double.tryParse((v['balanceRemaining'] ?? v['balanceDue'] ?? v['balance'])?.toString() ?? '') ?? 0.0;
                  final vPayMode = v['paymentMode']?.toString() ?? 'Cash';

                  List<CustomChargeItem> vCustoms = [];
                  final rawCustom = v['customCharges'];
                  if (rawCustom is List) {
                    for (final ci in rawCustom) {
                      if (ci is Map) vCustoms.add(CustomChargeItem.fromJson(Map<String, dynamic>.from(ci)));
                    }
                  } else if (rawCustom is String && rawCustom.isNotEmpty) {
                    try {
                      final dec = jsonDecode(rawCustom);
                      if (dec is List) {
                        for (final ci in dec) {
                          if (ci is Map) vCustoms.add(CustomChargeItem.fromJson(Map<String, dynamic>.from(ci)));
                        }
                      }
                    } catch (_) {}
                  }

                  final customSum = vCustoms.fold<double>(0.0, (s, c) => s + c.amount);
                  final otherSum = vConsult + vXray + vPharm + customSum;
                  double vTreatCharge = (v['treatmentCharge'] as num?)?.toDouble() ?? double.tryParse(v['treatmentCharge']?.toString() ?? '') ?? 0.0;
                  if (vTreatCharge <= 0 && vTot > otherSum) {
                    vTreatCharge = vTot - otherSum;
                  }
                  final vTreatNos = (v['treatmentNos'] as num?)?.toInt() ?? int.tryParse(v['treatmentNos']?.toString() ?? '') ?? 1;
                  final vTreatRate = (v['treatmentRate'] as num?)?.toDouble() ?? double.tryParse(v['treatmentRate']?.toString() ?? '') ?? (vTreatNos > 0 ? (vTreatCharge / vTreatNos) : vTreatCharge);

                  visits.add(VisitRecord(
                    date: vDate,
                    doctor: vDoc,
                    notes: vTreatDesc.isNotEmpty ? vTreatDesc : vNotes,
                    invoiceId: vInvNo,
                    amount: vTot,
                    consultationCharge: vConsult,
                    xrayCharge: vXray,
                    pharmacyCharge: vPharm,
                    treatmentCharge: vTreatCharge,
                    advancePayment: vAdvance,
                    balanceRemaining: vBalance,
                    customCharges: vCustoms,
                  ));

                  if (vInvNo.isNotEmpty && !vInvNo.toLowerCase().contains('sheet') && !isDummyInvoice(vInvNo, name)) {
                    final visitInv = Invoice(
                      id: vInvNo,
                      patientName: name,
                      phone: phone,
                      doctor: vDoc,
                      date: vDate,
                      address: resolvedAddr,
                      opNumber: effectiveOp,
                      consultationCharge: vConsult,
                      xrayCharge: vXray,
                      pharmacyCharge: vPharm,
                      treatmentCharge: vTreatCharge,
                      treatment: vTreatDesc,
                      treatmentNos: vTreatNos > 0 ? vTreatNos : 1,
                      treatmentRate: vTreatRate,
                      customCharges: vCustoms,
                      totalAmount: vTot,
                      advancePayment: vAdvance,
                      balanceRemaining: vBalance,
                      paymentMode: vPayMode,
                      notes: vNotes,
                    );
                    final exIdx = invoices.indexWhere((it) => it.id.toLowerCase() == visitInv.id.toLowerCase());
                    if (exIdx >= 0) {
                      invoices[exIdx] = invoices[exIdx].copyWith(
                        treatment: invoices[exIdx].treatment.isNotEmpty ? invoices[exIdx].treatment : visitInv.treatment,
                        treatmentCharge: invoices[exIdx].treatmentCharge > 0 ? invoices[exIdx].treatmentCharge : visitInv.treatmentCharge,
                        treatmentNos: invoices[exIdx].treatmentNos > 0 ? invoices[exIdx].treatmentNos : visitInv.treatmentNos,
                        treatmentRate: invoices[exIdx].treatmentRate > 0 ? invoices[exIdx].treatmentRate : visitInv.treatmentRate,
                        consultationCharge: invoices[exIdx].consultationCharge > 0 ? invoices[exIdx].consultationCharge : visitInv.consultationCharge,
                        xrayCharge: invoices[exIdx].xrayCharge > 0 ? invoices[exIdx].xrayCharge : visitInv.xrayCharge,
                        pharmacyCharge: invoices[exIdx].pharmacyCharge > 0 ? invoices[exIdx].pharmacyCharge : visitInv.pharmacyCharge,
                        customCharges: invoices[exIdx].customCharges.isNotEmpty ? invoices[exIdx].customCharges : visitInv.customCharges,
                        advancePayment: invoices[exIdx].advancePayment > 0 ? invoices[exIdx].advancePayment : visitInv.advancePayment,
                        balanceRemaining: invoices[exIdx].balanceRemaining > 0 ? invoices[exIdx].balanceRemaining : visitInv.balanceRemaining,
                        opNumber: invoices[exIdx].opNumber.isNotEmpty ? invoices[exIdx].opNumber : visitInv.opNumber,
                        address: invoices[exIdx].address.isNotEmpty ? invoices[exIdx].address : visitInv.address,
                      );
                    } else {
                      invoices.add(visitInv);
                    }
                  }
                }
              }
            }

            final existingLiveIdx = livePatients.indexWhere(
              (p) => samePatientIdentity(p, name: name, phone: phone, opNumber: effectiveOp),
            );
            if (existingLiveIdx >= 0) {
              final ex = livePatients[existingLiveIdx];
              final isNewer = latestVisit.isNotEmpty && (ex.registrationDate.isEmpty || latestVisit.compareTo(ex.registrationDate) >= 0);
              final mergedVisits = [...ex.visits];
              for (final nv in visits) {
                final dup = mergedVisits.any((ev) =>
                    ev.invoiceId.isNotEmpty &&
                    nv.invoiceId.isNotEmpty &&
                    ev.invoiceId.toLowerCase() == nv.invoiceId.toLowerCase());
                if (!dup) mergedVisits.add(nv);
              }
              livePatients[existingLiveIdx] = Patient(
                id: ex.id,
                opNumber: ex.opNumber.isNotEmpty ? ex.opNumber : effectiveOp,
                name: ex.name,
                phone: ex.phone.isNotEmpty ? ex.phone : phone,
                email: email.isNotEmpty && (ex.email.isEmpty || isNewer) ? email : ex.email,
                dob: dob.isNotEmpty && (ex.dob.isEmpty || isNewer) ? dob : ex.dob,
                age: parsedAge > 0 && (ex.age == 0 || isNewer) ? parsedAge : ex.age,
                gender: gender.isNotEmpty && (ex.gender.isEmpty || isNewer) ? gender : ex.gender,
                address: resolvedAddr.isNotEmpty && (ex.address.isEmpty || isNewer) ? resolvedAddr : ex.address,
                doctor: doctor.isNotEmpty && (ex.doctor.isEmpty || isNewer) ? doctor : ex.doctor,
                medicalHistory: medHistory.isNotEmpty && medHistory != 'None' ? medHistory : ex.medicalHistory,
                diseaseHistory: diseaseHistory.isNotEmpty && isNewer ? diseaseHistory : ex.diseaseHistory,
                registrationDate: isNewer ? latestVisit : ex.registrationDate,
                totalVisits: mergedVisits.length,
                totalBilled: ex.totalBilled + totalBilled,
                visits: mergedVisits,
              );
            } else {
              livePatients.add(Patient(
                id: phone.isNotEmpty ? 'PAT-$phone' : 'PAT-${name.toLowerCase().replaceAll(' ', '_')}',
                opNumber: effectiveOp,
                name: name,
                phone: phone,
                email: email,
                dob: dob,
                age: parsedAge,
                gender: gender,
                address: resolvedAddr,
                doctor: doctor,
                medicalHistory: medHistory,
                diseaseHistory: diseaseHistory,
                registrationDate: latestVisit,
                totalVisits: visitsCount,
                totalBilled: totalBilled,
                visits: visits,
              ));
            }
          }
        }
      }
    } catch (_) {}

    patients.addAll(livePatients);

    // 2. Always fetch Google Sheet Patients CSV and merge so OP Number / ID / Address / Age from the sheet are never skipped
    if (!livePatientsEmpty) {
      try {
      final res = await http.get(Uri.parse(_withCacheBuster(patientsSheetCsvUrl))).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        patientsCloudOk = true;
        final rows = _parseCsv(res.body);
        if (rows.isNotEmpty) {
          final headers = rows[0];
          final hasHeader = headers.any((h) =>
              h.toLowerCase().contains('time') ||
              h.toLowerCase().contains('name') ||
              h.toLowerCase().contains('phone') ||
              h.toLowerCase().contains('op'));

          final colTime = _findCol(headers, ['timestamp', 'time', 'date'], 0, excludes: ['last visit', 'lastvisit']);
          int colOp = _findCol(headers, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op'], -1, excludes: ['option', 'copy', 'hospital', 'operation', 'stop']);
          final int colIdFallback = headers.indexWhere((h) => h.toLowerCase().trim() == 'id');
          if (colOp == -1) colOp = colIdFallback;
            final colName = _findCol(headers, ['full name', 'patient name', 'name'], 1, excludes: ['doctor', 'dentist']);
            final colPhone = _findCol(headers, ['phone', 'mobile', 'contact'], 2);
            final colAddress = _findCol(headers, ['address', 'place', 'location', 'city'], -1);
            final colEmail = _findCol(headers, ['email', 'mail'], 3);
            final colDob = _findCol(headers, ['dob', 'birth', 'age'], 4);
            final colGender = _findCol(headers, ['gender', 'sex'], 5);
            final colDoctor = _findCol(headers, ['doctor', 'attending', 'consulted'], 6, excludes: ['charge', 'fee', 'amount']);
            final colMedHist = _findCol(headers, ['medical'], 7);
            final colAllergies = _findCol(headers, ['allerg', 'drug'], 8);
            final colDisease = _findCol(headers, ['disease', 'complaint'], 9);
            final colTreatment = _findCol(headers, ['treatment name', 'treatment procedure', 'treatment'], -1, excludes: ['charge', 'rate', 'nos', 'cost', 'fee', 'amount']);
            final colTreatmentCharge = _findCol(headers, ['treatment charge', 'procedure charge', 'treatment fee'], -1);
            final colConsult = _findCol(headers, ['consultation charge', 'consult charge', 'consultation fee', 'consult fee', 'consultation', 'consult'], 10, excludes: ['doctor', 'dentist']);
            final colXray = _findCol(headers, ['xray', 'x-ray'], 11);
            final colPharm = _findCol(headers, ['pharm', 'medicin'], 12);
            final colCustom = _findCol(headers, ['custom charges', 'custom', 'extra'], -1);
            final colTotal = _findCol(headers, ['total', 'amount'], 13);
            final colAdvance = _findCol(headers, ['advance payment', 'advance paid', 'advance'], -1);
            final colBalance = _findCol(headers, ['balance remaining', 'balance due', 'balance'], -1);
            final colInv = _findCol(headers, ['invoice'], 16, excludes: ['drive', 'url']);

            final List<Patient> csvPatients = [];
            final startIdx = hasHeader ? 1 : 0;
            for (int i = startIdx; i < rows.length; i++) {
              final r = rows[i];
              if (r.isEmpty) continue;
              final timestamp = _safeCell(r, colTime);
              if (timestamp.toLowerCase().contains('timestamp')) continue;
              final name = _safeCell(r, colName);
              final phone = _safeCell(r, colPhone);
              final rawOpPrimary = colOp >= 0 ? _safeCell(r, colOp) : '';
              final rawOp = rawOpPrimary.isNotEmpty
                  ? rawOpPrimary
                  : (colIdFallback >= 0 && colIdFallback != colOp ? _safeCell(r, colIdFallback) : '');
              if (name.isEmpty && phone.isEmpty && rawOp.isEmpty) continue;
              if (isDummyPatient(name, phone, '')) continue;

              final email = _safeCell(r, colEmail);
              final addrRaw = colAddress >= 0 ? _safeCell(r, colAddress) : '';
              final resolvedAddr = addrRaw.isNotEmpty ? addrRaw : email;
              final dob = _safeCell(r, colDob);
              final parsedAge = _extractAge(dob, null);
              final gender = _safeCell(r, colGender).isNotEmpty ? _safeCell(r, colGender) : 'Male';
              final rawDoc = _safeCell(r, colDoctor);
              final doctor = rawDoc.isNotEmpty ? rawDoc : 'Dr. Jeswin Jose BDS';
              final medHistory = _safeCell(r, colMedHist).isNotEmpty ? _safeCell(r, colMedHist) : 'None';
              final drugAllergies = _safeCell(r, colAllergies).isNotEmpty ? _safeCell(r, colAllergies) : 'None';
              final disease = _safeCell(r, colDisease);
              final treatVal = colTreatment >= 0 ? _safeCell(r, colTreatment) : disease;
              final treatNotes = treatVal.isNotEmpty ? treatVal : (disease.isNotEmpty ? disease : 'Clinical Dental Checkup');

              final cCharge = colConsult >= 0 ? (double.tryParse(_safeCell(r, colConsult).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;
              final xCharge = colXray >= 0 ? (double.tryParse(_safeCell(r, colXray).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;
              final pCharge = colPharm >= 0 ? (double.tryParse(_safeCell(r, colPharm).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;
              double tCharge = colTreatmentCharge >= 0 ? (double.tryParse(_safeCell(r, colTreatmentCharge).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;

              List<CustomChargeItem> customs = [];
              if (colCustom >= 0) {
                final rawCust = _safeCell(r, colCustom);
                if (rawCust.isNotEmpty) {
                  try {
                    final dec = jsonDecode(rawCust);
                    if (dec is List) {
                      for (final it in dec) {
                        if (it is Map) customs.add(CustomChargeItem.fromJson(Map<String, dynamic>.from(it)));
                      }
                    }
                  } catch (_) {}
                }
              }

              final custSum = customs.fold<double>(0.0, (s, c) => s + c.amount);
              final rawTotal = _safeCell(r, colTotal).replaceAll(RegExp(r'[^0-9.]'), '');
              final known = cCharge + xCharge + pCharge + custSum;
              double totalAmt = double.tryParse(rawTotal) ?? (known + tCharge);

              if (tCharge <= 0 && totalAmt > known) {
                tCharge = totalAmt - known;
              }

              final rawInv = _safeCell(r, colInv);
              final invNo = rawInv.isNotEmpty ? rawInv : 'INV-SHEET';
              final advAmt = colAdvance >= 0 ? (double.tryParse(_safeCell(r, colAdvance).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;
              final balAmt = colBalance >= 0 ? (double.tryParse(_safeCell(r, colBalance).replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0) : 0.0;

              final visitDate = timestamp.split(' ').first;
              final visit = VisitRecord(
                date: visitDate.isNotEmpty ? visitDate : '2026-10-14',
                doctor: doctor,
                notes: treatNotes,
                invoiceId: invNo,
                amount: totalAmt,
                consultationCharge: cCharge,
                xrayCharge: xCharge,
                pharmacyCharge: pCharge,
                treatmentCharge: tCharge,
                advancePayment: advAmt,
                balanceRemaining: balAmt,
                customCharges: customs,
              );

              final effectiveOp = rawOp;

              final existingIdx = csvPatients.indexWhere(
                (p) => samePatientIdentity(p, name: name, phone: phone, opNumber: rawOp),
              );

              if (existingIdx >= 0) {
                final ex = csvPatients[existingIdx];
                final isNewer = visitDate.isNotEmpty && (ex.registrationDate.isEmpty || visitDate.compareTo(ex.registrationDate) >= 0);
                final preservedOp = ex.opNumber.isNotEmpty ? ex.opNumber : effectiveOp;
                ex.visits.add(visit);
                csvPatients[existingIdx] = Patient(
                  id: ex.id,
                  opNumber: preservedOp,
                  name: ex.name,
                  phone: ex.phone,
                  email: email.isNotEmpty && (ex.email.isEmpty || isNewer) ? email : ex.email,
                  dob: dob.isNotEmpty && (ex.dob.isEmpty || isNewer) ? dob : ex.dob,
                  age: parsedAge > 0 && (ex.age == 0 || isNewer) ? parsedAge : ex.age,
                  gender: gender.isNotEmpty && (ex.gender.isEmpty || isNewer) ? gender : ex.gender,
                  address: resolvedAddr.isNotEmpty && (ex.address.isEmpty || isNewer) ? resolvedAddr : ex.address,
                  doctor: doctor.isNotEmpty && (ex.doctor.isEmpty || isNewer) ? doctor : ex.doctor,
                  medicalHistory: medHistory != 'None' && medHistory.isNotEmpty ? medHistory : ex.medicalHistory,
                  drugAllergies: drugAllergies != 'None' && drugAllergies.isNotEmpty ? drugAllergies : ex.drugAllergies,
                  diseaseHistory: disease.isNotEmpty && isNewer ? disease : ex.diseaseHistory,
                  registrationDate: isNewer ? visitDate : ex.registrationDate,
                  totalVisits: ex.visits.length,
                  totalBilled: ex.totalBilled + totalAmt,
                  visits: ex.visits,
                );
              } else {
                csvPatients.add(Patient(
                  id: phone.isNotEmpty ? 'PAT-$phone' : 'PAT-${name.toLowerCase().replaceAll(' ', '_')}',
                  opNumber: effectiveOp,
                  name: name,
                  phone: phone,
                  email: email,
                  dob: dob,
                  age: parsedAge,
                  gender: gender,
                  address: resolvedAddr,
                  doctor: doctor,
                  medicalHistory: medHistory,
                  drugAllergies: drugAllergies,
                  diseaseHistory: disease,
                  registrationDate: visitDate,
                  totalVisits: 1,
                  totalBilled: totalAmt,
                  visits: [visit],
                ));
              }
            }
            if (csvPatients.isNotEmpty) {
              if (patients.isEmpty) {
                patients.addAll(csvPatients);
              } else {
                for (final cp in csvPatients) {
                  final idx = patients.indexWhere(
                    (p) => samePatientIdentity(p, name: cp.name, phone: cp.phone, opNumber: cp.opNumber),
                  );
                  if (idx >= 0) {
                    final ex = patients[idx];
                    final mergedVisits = [...ex.visits];
                    for (final cv in cp.visits) {
                      final dup = mergedVisits.any((ev) =>
                          (ev.invoiceId.isNotEmpty && cv.invoiceId.isNotEmpty && ev.invoiceId != 'INV-SHEET' && cv.invoiceId != 'INV-SHEET' && ev.invoiceId.toLowerCase() == cv.invoiceId.toLowerCase()) ||
                          (ev.date == cv.date && (ev.amount - cv.amount).abs() < 0.5));
                      if (!dup) mergedVisits.add(cv);
                    }
                    patients[idx] = ex.copyWith(
                      opNumber: ex.opNumber.isNotEmpty ? ex.opNumber : cp.opNumber,
                      address: ex.address.isNotEmpty ? ex.address : cp.address,
                      email: ex.email.isNotEmpty ? ex.email : cp.email,
                      dob: ex.dob.isNotEmpty ? ex.dob : cp.dob,
                      age: ex.age > 0 ? ex.age : cp.age,
                      gender: ex.gender.isNotEmpty && ex.gender != 'Not Specified' ? ex.gender : cp.gender,
                      doctor: ex.doctor.isNotEmpty && !ex.doctor.contains('Attending') ? ex.doctor : cp.doctor,
                      totalVisits: mergedVisits.length,
                      visits: mergedVisits,
                    );
                  } else {
                    patients.add(cp);
                  }
                }
              }
            }
        }
      }
    } catch (_) {}
    }

    // 3. Fetch Google Sheet Appointments CSV directly + Apps Script status
    try {
      final res = await http.get(Uri.parse(_withCacheBuster(appointmentsSheetCsvUrl))).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        appointmentsCloudOk = true;
        final rows = _parseCsv(res.body);
        if (rows.isNotEmpty) {
          final headers = rows[0];
          final hasHeader = headers.any((h) =>
              h.toLowerCase().contains('appointment') ||
              h.toLowerCase().contains('name') ||
              h.toLowerCase().contains('phone'));

          final colId = _findCol(headers, ['appointment', 'id', 'booking'], 0);
          final colName = _findCol(headers, ['patient', 'name'], 1);
          final colPhone = _findCol(headers, ['phone', 'mobile'], 2);
          final colDate = _findCol(headers, ['date', 'day'], 4);
          final colTime = _findCol(headers, ['time', 'slot'], 5);
          final colDoctor = _findCol(headers, ['doctor'], 6);
          final colReason = _findCol(headers, ['reason', 'procedure', 'purpose'], 7);
          final colStatus = _findCol(headers, ['status'], 8);
          final colNotes = _findCol(headers, ['note', 'remark'], 11);

          final startIdx = hasHeader ? 1 : 0;
          for (int i = startIdx; i < rows.length; i++) {
            final r = rows[i];
            if (r.isEmpty) continue;
            final aptId = _safeCell(r, colId);
            if (aptId.toLowerCase().contains('appointment') && hasHeader) continue;
            final pName = _safeCell(r, colName);
            final phone = _safeCell(r, colPhone);
            if (pName.isEmpty && phone.isEmpty) continue;
            if (isDummyAppointment(aptId, pName, phone)) continue;

            final rawDate = _safeCell(r, colDate);
            final dateStr = rawDate.isNotEmpty ? rawDate : '2026-10-14';
            final rawTime = _safeCell(r, colTime);
            final timeSlot = rawTime.isNotEmpty ? rawTime : '10:00 AM';
            final rawDoc = _safeCell(r, colDoctor);
            final doctor = rawDoc.isNotEmpty ? rawDoc : 'Dr. Jeswin Jose BDS';
            final rawReason = _safeCell(r, colReason);
            final reason = rawReason.isNotEmpty ? rawReason : 'General Consultation & Checkup';
            final rawStatus = _safeCell(r, colStatus);
            final status = rawStatus.isNotEmpty ? rawStatus : 'Upcoming';
            final notes = _safeCell(r, colNotes);

            final apt = Appointment(
              id: aptId,
              patientName: pName,
              phone: phone,
              doctor: doctor,
              date: dateStr,
              timeSlot: timeSlot.contains('AM') || timeSlot.contains('PM') ? timeSlot : '$timeSlot AM',
              reason: reason,
              status: status == 'Scheduled' ? 'Upcoming' : status,
              notes: notes,
            );

            final existingIdx = appointments.indexWhere((a) => a.id == apt.id);
            if (existingIdx >= 0) {
              appointments[existingIdx] = apt;
            } else {
              appointments.add(apt);
            }
          }
        }
      }
    } catch (_) {}

    // Apps Script appointments for latest statuses
    try {
      final res = await http.get(Uri.parse(_withCacheBuster('$defaultScriptUrl?action=getAppointments&type=all'))).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        final data = jsonDecode(res.body);
        if (data is Map && data['status'] == 'success' && data['data'] is List) {
          appointmentsCloudOk = true;
          for (final item in data['data']) {
            final aptId = item['appointmentId']?.toString().trim() ?? '';
            final pName = item['patientName']?.toString().trim() ?? '';
            final phone = item['phone']?.toString().trim() ?? '';
            if (aptId.isEmpty || isDummyAppointment(aptId, pName, phone)) continue;

            final existingIdx = appointments.indexWhere((a) => a.id == aptId);
            if (existingIdx >= 0) {
              if (item['status'] != null) {
                final st = item['status'].toString().trim();
                appointments[existingIdx].status = st == 'Scheduled' ? 'Upcoming' : st;
              }
            }
          }
        }
      }
    } catch (_) {}

    // 4. Fetch Google Sheet Invoices CSV & Accounts
    if (liveInvoicesEmpty) {
      invoicesCloudOk = true;
    } else {
    try {
      final res = await http.get(Uri.parse(_withCacheBuster(invoicesSheetCsvUrl))).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        invoicesCloudOk = true;
        final rows = _parseCsv(res.body);
        if (rows.isNotEmpty) {
          final headers = rows[0];
          final hasHeader = headers.any((h) =>
              h.toLowerCase().contains('invoice') ||
              h.toLowerCase().contains('name') ||
              h.toLowerCase().contains('bill') ||
              h.toLowerCase().contains('date'));

          final colId = _findCol(headers, ['invoice no', 'invoice number', 'invoice', 'inv', 'bill', 'id'], 0);
          final colOp = _findCol(headers, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op'], -1, excludes: ['option', 'copy', 'hospital', 'operation', 'stop']);
          final colDate = _findCol(headers, ['date', 'time', 'timestamp'], -1);
          final colName = _findCol(headers, ['patient name', 'full name', 'patient', 'name'], -1);
          final colPhone = _findCol(headers, ['phone', 'mobile', 'contact', 'cell'], -1);
          final colDoctor = _findCol(headers, ['doctor', 'dentist', 'attending', 'consulted'], -1, excludes: ['charge', 'fee', 'amount']);
          final colTreatment = _findCol(headers, ['treatment name', 'treatment procedure', 'treatment'], -1, excludes: ['charge', 'rate', 'nos', 'cost', 'fee', 'amount']);
          final colTreatmentCharge = _findCol(headers, ['treatment charge', 'procedure charge', 'treatment fee'], -1);
          final colTreatmentNos = _findCol(headers, ['treatment nos', 'nos', 'qty', 'quantity'], -1);
          final colTreatmentRate = _findCol(headers, ['treatment rate', 'rate', 'unit price'], -1);
          final colConsult = _findCol(headers, ['consultation charge', 'consult charge', 'consultation fee', 'consultation', 'consult'], -1, excludes: ['doctor', 'dentist']);
          final colXray = _findCol(headers, ['xray', 'x-ray'], -1);
          final colPharm = _findCol(headers, ['pharm', 'medicin', 'medicine'], -1);
          final colCustom = _findCol(headers, ['custom charges', 'custom', 'extra'], -1);
          final colTotal = _findCol(headers, ['total amount', 'total', 'amount', 'fee'], -1);
          final colAdvance = _findCol(headers, ['advance payment', 'advance paid', 'advance'], -1);
          final colBalance = _findCol(headers, ['balance remaining', 'balance due', 'balance'], -1);
          final colPayMode = _findCol(headers, ['payment mode', 'payment', 'mode', 'method'], -1);
          final colAddress = _findCol(headers, ['address', 'place', 'location', 'city'], -1);

          final startIdx = hasHeader ? 1 : 0;
          for (int i = startIdx; i < rows.length; i++) {
            final r = rows[i];
            if (r.isEmpty) continue;

            final invId = _safeCell(r, colId);
            if (invId.toLowerCase().contains('invoice') && hasHeader) continue;

            // Handle column fallback if header is absent
            String rawOp = colOp >= 0 ? _safeCell(r, colOp) : '';
            String rawDate = colDate >= 0 ? _safeCell(r, colDate) : '';
            String pName = colName >= 0 ? _safeCell(r, colName) : '';
            String phone = colPhone >= 0 ? _safeCell(r, colPhone) : '';
            String rawDoc = colDoctor >= 0 ? _safeCell(r, colDoctor) : '';
            String rawTreatment = colTreatment >= 0 ? _safeCell(r, colTreatment) : '';
            String rawTreatmentCharge = colTreatmentCharge >= 0 ? _safeCell(r, colTreatmentCharge) : '';
            String rawTreatmentNos = colTreatmentNos >= 0 ? _safeCell(r, colTreatmentNos) : '';
            String rawTreatmentRate = colTreatmentRate >= 0 ? _safeCell(r, colTreatmentRate) : '';
            String rawConsult = colConsult >= 0 ? _safeCell(r, colConsult) : '';
            String rawXray = colXray >= 0 ? _safeCell(r, colXray) : '';
            String rawPharm = colPharm >= 0 ? _safeCell(r, colPharm) : '';
            String rawCustom = colCustom >= 0 ? _safeCell(r, colCustom) : '';
            String rawTotal = colTotal >= 0 ? _safeCell(r, colTotal) : '';
            String rawAdvance = colAdvance >= 0 ? _safeCell(r, colAdvance) : '';
            String rawBalance = colBalance >= 0 ? _safeCell(r, colBalance) : '';
            String rawPayMode = colPayMode >= 0 ? _safeCell(r, colPayMode) : '';
            String rawAddress = colAddress >= 0 ? _safeCell(r, colAddress) : '';

            // Handle legacy 11 or 12 column format without headers
            if (!hasHeader) {
              if (r.length >= 12) {
                // 0: inv, 1: op, 2: date, 3: name, 4: phone, 5: doc, 6: consult, 7: xray, 8: pharm, 9: total, 10: mode
                rawOp = _safeCell(r, 1);
                rawDate = _safeCell(r, 2);
                pName = _safeCell(r, 3);
                phone = _safeCell(r, 4);
                rawDoc = _safeCell(r, 5);
                rawConsult = _safeCell(r, 6);
                rawXray = _safeCell(r, 7);
                rawPharm = _safeCell(r, 8);
                rawTotal = _safeCell(r, 9);
                rawPayMode = _safeCell(r, 10);
              } else if (r.length >= 10) {
                // 0: inv, 1: date, 2: name, 3: phone, 4: doc, 5: consult, 6: xray, 7: pharm, 8: total, 9: mode
                rawDate = _safeCell(r, 1);
                pName = _safeCell(r, 2);
                phone = _safeCell(r, 3);
                rawDoc = _safeCell(r, 4);
                rawConsult = _safeCell(r, 5);
                rawXray = _safeCell(r, 6);
                rawPharm = _safeCell(r, 7);
                rawTotal = _safeCell(r, 8);
                rawPayMode = _safeCell(r, 9);
              }
            }

            if (pName.isEmpty && phone.isEmpty && invId.isEmpty) continue;
            if (isDummyInvoice(invId, pName)) continue;

            String dateStr = rawDate;
            if (dateStr.isEmpty) dateStr = '2026-10-14';
            final dMatch = RegExp(r'^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})').firstMatch(dateStr);
            if (dMatch != null) {
              final day = dMatch.group(1)!.padLeft(2, '0');
              final month = dMatch.group(2)!.padLeft(2, '0');
              final year = dMatch.group(3)!;
              dateStr = '$year-$month-$day';
            } else if (dateStr.length >= 10 && RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(dateStr)) {
              dateStr = dateStr.substring(0, 10);
            }

            final doctor = rawDoc.isNotEmpty ? rawDoc : 'Dr. Jeswin Jose BDS';
            final consult = double.tryParse(rawConsult.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final xray = double.tryParse(rawXray.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final pharm = double.tryParse(rawPharm.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final tCharge = double.tryParse(rawTreatmentCharge.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final tNos = int.tryParse(rawTreatmentNos.replaceAll(RegExp(r'[^0-9]'), '')) ?? 1;
            final tRate = double.tryParse(rawTreatmentRate.replaceAll(RegExp(r'[^0-9.]'), '')) ?? (tNos > 0 && tCharge > 0 ? (tCharge / tNos) : tCharge);

            List<CustomChargeItem> customs = [];
            if (rawCustom.isNotEmpty) {
              try {
                final dec = jsonDecode(rawCustom);
                if (dec is List) {
                  for (final item in dec) {
                    if (item is Map) customs.add(CustomChargeItem.fromJson(Map<String, dynamic>.from(item)));
                  }
                }
              } catch (_) {}
            }

            final rawTot = double.tryParse(rawTotal.replaceAll(RegExp(r'[^0-9.]'), ''));
            final advAmt = double.tryParse(rawAdvance.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final balAmt = double.tryParse(rawBalance.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0.0;
            final customSum = customs.fold<double>(0.0, (s, c) => s + c.amount);
            final total = (rawTot != null && rawTot > 0) ? rawTot : (consult + xray + pharm + tCharge + customSum);
            final payMode = rawPayMode.isNotEmpty ? rawPayMode : 'Cash';

            final knownCharges = consult + xray + pharm + customSum;
            double resolvedTreatmentCharge = tCharge;
            if (knownCharges >= total) {
              resolvedTreatmentCharge = 0.0;
            } else {
              resolvedTreatmentCharge = total - knownCharges;
            }
            String resolvedTreatment = rawTreatment;
            if (resolvedTreatment.isEmpty) {
              final cleanIId = invId.replaceAll(RegExp(r'^INV-'), '').toLowerCase().trim();
              for (final p in patients) {
                for (final v in p.visits) {
                  final cleanVId = v.invoiceId.replaceAll(RegExp(r'^INV-'), '').toLowerCase().trim();
                  if (cleanVId.isNotEmpty && cleanIId.isNotEmpty && cleanVId == cleanIId) {
                    if (v.notes.isNotEmpty) resolvedTreatment = v.notes;
                    break;
                  }
                }
                if (resolvedTreatment.isNotEmpty) break;
              }
              if (resolvedTreatment.isEmpty) {
                final pMatch = patients.where((p) => samePatientIdentity(p, name: pName, phone: phone, opNumber: rawOp));
                if (pMatch.isNotEmpty && pMatch.first.diseaseHistory.isNotEmpty) {
                  resolvedTreatment = pMatch.first.diseaseHistory;
                }
              }
            }
            if (resolvedTreatment.isEmpty) {
              resolvedTreatment = 'Dental Treatment & Procedure';
            }
            final resolvedRate = tRate > 0 ? tRate : (tNos > 0 ? (resolvedTreatmentCharge / tNos) : resolvedTreatmentCharge);

            final inv = Invoice(
              id: invId,
              patientName: pName,
              phone: phone,
              doctor: doctor,
              date: dateStr,
              address: rawAddress,
              opNumber: rawOp,
              consultationCharge: consult,
              xrayCharge: xray,
              pharmacyCharge: pharm,
              treatmentCharge: resolvedTreatmentCharge,
              treatment: resolvedTreatment,
              treatmentNos: tNos > 0 ? tNos : 1,
              treatmentRate: resolvedRate,
              customCharges: customs,
              totalAmount: total,
              advancePayment: advAmt,
              balanceRemaining: balAmt,
              paymentMode: payMode,
            );

            final existingIdx = invoices.indexWhere((it) => it.id.toLowerCase() == inv.id.toLowerCase());
            if (existingIdx >= 0) {
              final cur = invoices[existingIdx];
              invoices[existingIdx] = inv.copyWith(
                treatment: inv.treatment.isNotEmpty ? inv.treatment : cur.treatment,
                treatmentCharge: inv.treatmentCharge > 0 ? inv.treatmentCharge : cur.treatmentCharge,
                consultationCharge: inv.consultationCharge > 0 ? inv.consultationCharge : cur.consultationCharge,
                xrayCharge: inv.xrayCharge > 0 ? inv.xrayCharge : cur.xrayCharge,
                pharmacyCharge: inv.pharmacyCharge > 0 ? inv.pharmacyCharge : cur.pharmacyCharge,
                advancePayment: inv.advancePayment > 0 ? inv.advancePayment : cur.advancePayment,
                balanceRemaining: inv.balanceRemaining > 0 ? inv.balanceRemaining : cur.balanceRemaining,
                opNumber: inv.opNumber.isNotEmpty ? inv.opNumber : cur.opNumber,
                address: inv.address.isNotEmpty ? inv.address : cur.address,
                notes: inv.notes.isNotEmpty ? inv.notes : cur.notes,
                customCharges: inv.customCharges.isNotEmpty ? inv.customCharges : cur.customCharges,
              );
            } else {
              invoices.add(inv);
            }
          }
        }
      }
    } catch (_) {}
    }

    // Bidirectional OP & address enrichment between Patients and Invoices sheets
    for (int i = 0; i < invoices.length; i++) {
      final inv = invoices[i];
      if (inv.opNumber.isEmpty) continue;
      final pIdx = patients.indexWhere((p) => samePatientIdentity(p, name: inv.patientName, phone: inv.phone, opNumber: inv.opNumber));
      if (pIdx >= 0 && patients[pIdx].opNumber.isEmpty) {
        patients[pIdx] = patients[pIdx].copyWith(
          opNumber: inv.opNumber,
          address: patients[pIdx].address.isNotEmpty ? patients[pIdx].address : inv.address,
        );
      }
    }
    for (int i = 0; i < invoices.length; i++) {
      final inv = invoices[i];
      if (inv.opNumber.isNotEmpty && inv.address.isNotEmpty) continue;
      final pIdx = patients.indexWhere((p) => samePatientIdentity(p, name: inv.patientName, phone: inv.phone, opNumber: inv.opNumber));
      if (pIdx >= 0) {
        final pat = patients[pIdx];
        if ((inv.opNumber.isEmpty && pat.opNumber.isNotEmpty) || (inv.address.isEmpty && pat.address.isNotEmpty)) {
          invoices[i] = inv.copyWith(
            opNumber: inv.opNumber.isNotEmpty ? inv.opNumber : pat.opNumber,
            address: inv.address.isNotEmpty ? inv.address : pat.address,
          );
        }
      }
    }

    // 5. Fetch Google Apps Script live Pharmacy Stock
    try {
      final res = await http.get(Uri.parse('$defaultScriptUrl?action=getPharmacyStock')).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        final data = jsonDecode(res.body);
        if (data is Map && data['status'] == 'success' && data['data'] is List) {
          for (final it in data['data']) {
            final id = it['itemId']?.toString().trim() ?? '';
            final name = it['itemName']?.toString().trim() ?? '';
            if (id.isEmpty && name.isEmpty) continue;

            final invItem = InventoryItem(
              id: id.isNotEmpty ? id : 'MED-${inventory.length + 1001}',
              name: name,
              category: it['category']?.toString() ?? 'Medicines',
              batch: it['batchNo']?.toString() ?? 'AMX-2026-A1',
              expiryDate: it['expiryDate']?.toString() ?? '2027-12-31',
              unitPrice: (it['unitPrice'] as num?)?.toDouble() ?? 10.0,
              quantity: (it['quantity'] as num?)?.toInt() ?? 100,
              minStockThreshold: (it['minThreshold'] as num?)?.toInt() ?? 20,
            );

            final existingIdx = inventory.indexWhere((x) => x.id == invItem.id);
            if (existingIdx >= 0) {
              inventory[existingIdx] = invItem;
            } else {
              inventory.add(invItem);
            }
          }
        }
      }
    } catch (_) {}

    // Enrich appointments with patient OP numbers for OP-based search
    for (int i = 0; i < appointments.length; i++) {
      final apt = appointments[i];
      if (apt.opNumber.isNotEmpty) continue;
      final pMatch = patients.where((p) => samePatientIdentity(p, name: apt.patientName, phone: apt.phone));
      if (pMatch.isNotEmpty && pMatch.first.opNumber.isNotEmpty) {
        appointments[i] = Appointment(
          id: apt.id,
          opNumber: pMatch.first.opNumber,
          patientName: apt.patientName,
          phone: apt.phone,
          doctor: apt.doctor,
          date: apt.date,
          timeSlot: apt.timeSlot,
          reason: apt.reason,
          status: apt.status,
          notes: apt.notes,
        );
      }
    }

    // Final strict filter: remove any dummy test data
    patients.removeWhere((p) => isDummyPatient(p.name, p.phone, p.id));
    appointments.removeWhere((a) => isDummyAppointment(a.id, a.patientName, a.phone));
    invoices.removeWhere((i) => isDummyInvoice(i.id, i.patientName));

    return {
      'patients': patients,
      'appointments': appointments,
      'invoices': invoices,
      'inventory': inventory,
      'patientsCloudOk': patientsCloudOk,
      'appointmentsCloudOk': appointmentsCloudOk,
      'invoicesCloudOk': invoicesCloudOk,
    };
  }

  /// Alias for backward compatibility
  static Future<Map<String, dynamic>> fetchGoogleSheetData() async {
    return fetchCloudData();
  }
}
