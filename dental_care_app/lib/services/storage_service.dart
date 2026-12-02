import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/patient.dart';
import '../models/appointment.dart';
import '../models/invoice.dart';
import '../models/inventory_item.dart';
import 'api_service.dart';

class StorageService extends ChangeNotifier {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final List<Patient> _patients = [];
  final List<Appointment> _appointments = [];
  final List<Invoice> _invoices = [];
  final List<InventoryItem> _inventory = [];

  String _userRole = 'staff'; // Always opens in staff mode
  bool _initialized = false;

  List<Patient> get patients => List.unmodifiable(_patients);
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  List<Invoice> get invoices => List.unmodifiable(_invoices);
  List<InventoryItem> get inventory => List.unmodifiable(_inventory);

  String get userRole => _userRole;
  bool get isAdmin => _userRole == 'admin';

  Future<void> setUserRole(String role) async {
    _userRole = (role == 'admin') ? 'admin' : 'staff';
    notifyListeners();
  }

  static bool isDummyPatient(String name, String phone, String id) {
    final n = name.trim().toLowerCase();
    final p = phone.trim();
    return n == 'test patient' || p == '133564456156' || id == 'PAT-133564456156';
  }

  static bool isDummyAppointment(String id, String name, String phone) {
    final n = name.trim().toLowerCase();
    return n == 'test patient' || id.contains('DUMMY');
  }

  static bool isDummyInvoice(String id, String name) {
    final n = name.trim().toLowerCase();
    return n == 'test patient' || id.contains('DUMMY');
  }

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      // App always opens in staff mode per clinic security requirements
      _userRole = 'staff';
      try {
        await prefs.remove('manjaly_user_role');
      } catch (_) {}

      final patientsJson = prefs.getString('manjaly_patients');
      final appointmentsJson = prefs.getString('manjaly_appointments');
      final invoicesJson = prefs.getString('manjaly_invoices');
      final inventoryJson = prefs.getString('manjaly_inventory');

      if (patientsJson != null && patientsJson.isNotEmpty) {
        final List list = jsonDecode(patientsJson);
        _patients.clear();
        for (final e in list) {
          final p = Patient.fromJson(e);
          if (!isDummyPatient(p.name, p.phone, p.id)) {
            _patients.add(p);
          }
        }
      } else {
        _patients.clear();
      }

      if (appointmentsJson != null && appointmentsJson.isNotEmpty) {
        final List list = jsonDecode(appointmentsJson);
        _appointments.clear();
        for (final e in list) {
          final a = Appointment.fromJson(e);
          if (!isDummyAppointment(a.id, a.patientName, a.phone)) {
            _appointments.add(a);
          }
        }
      } else {
        _appointments.clear();
      }

      if (invoicesJson != null && invoicesJson.isNotEmpty) {
        final List list = jsonDecode(invoicesJson);
        _invoices.clear();
        for (final e in list) {
          final i = Invoice.fromJson(e);
          if (!isDummyInvoice(i.id, i.patientName)) {
            _invoices.add(i);
          }
        }
      } else {
        _invoices.clear();
      }

      if (inventoryJson != null && inventoryJson.isNotEmpty) {
        final List list = jsonDecode(inventoryJson);
        _inventory.clear();
        _inventory.addAll(list.map((e) => InventoryItem.fromJson(e)));
      } else {
        _inventory.clear();
      }

      // Sanitize any previously cached dummy entries from local disk
      _patients.removeWhere((p) => isDummyPatient(p.name, p.phone, p.id));
      _appointments.removeWhere((a) => isDummyAppointment(a.id, a.patientName, a.phone));
      _invoices.removeWhere((i) => isDummyInvoice(i.id, i.patientName));
    } catch (e) {
      _patients.clear();
      _appointments.clear();
      _invoices.clear();
      _inventory.clear();
    }

    _initialized = true;
    notifyListeners();

    // Auto-sync with connected Google Sheet in background
    syncWithCloud();
  }

  /// Queues a registration that could not reach Google Sheets so it syncs on the next cloud sync.
  Future<void> queuePendingRegistration(Patient patient, Invoice invoice) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('manjaly_pending_registrations');
      final List<Map<String, dynamic>> queue = [];
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) queue.add(Map<String, dynamic>.from(item));
          }
        }
      }
      queue.removeWhere((e) =>
          (e['invoice'] is Map) &&
          (e['invoice']['id']?.toString() ?? '') == invoice.id);
      queue.add({
        'patient': patient.toJson(),
        'invoice': invoice.toJson(),
      });
      await prefs.setString('manjaly_pending_registrations', jsonEncode(queue));
    } catch (_) {}
  }

  /// Attempts to flush any queued offline registrations to Google Sheets.
  Future<void> flushPendingRegistrations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('manjaly_pending_registrations');
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List || decoded.isEmpty) return;

      final List<Map<String, dynamic>> remaining = [];
      for (final item in decoded) {
        if (item is! Map) continue;
        try {
          final p = Patient.fromJson(Map<String, dynamic>.from(item['patient'] as Map));
          final inv = Invoice.fromJson(Map<String, dynamic>.from(item['invoice'] as Map));
          final res = await ApiService.syncRegistrationOnlineWithResult(p, inv);
          if (res != null) {
            final serverOp = (res['invoice'] is Map ? res['invoice']['opNumber'] : null)?.toString().trim() ?? '';
            if (serverOp.isNotEmpty && serverOp != p.opNumber) {
              await updatePatientAndInvoiceOp(p.id, inv.id, serverOp);
            }
          } else {
            remaining.add(Map<String, dynamic>.from(item));
          }
        } catch (_) {
          remaining.add(Map<String, dynamic>.from(item));
        }
      }
      await prefs.setString('manjaly_pending_registrations', jsonEncode(remaining));
    } catch (_) {}
  }

  /// Updates local patient and invoice OP number when Google Sheets returns a canonical fixed OP.
  Future<void> updatePatientAndInvoiceOp(String patientId, String invoiceId, String opNumber) async {
    final trimmedOp = opNumber.trim();
    if (trimmedOp.isEmpty) return;
    bool changed = false;
    for (int i = 0; i < _patients.length; i++) {
      if (_patients[i].id == patientId) {
        _patients[i] = _patients[i].copyWith(opNumber: trimmedOp);
        changed = true;
        break;
      }
    }
    for (int i = 0; i < _invoices.length; i++) {
      if (_invoices[i].id == invoiceId) {
        _invoices[i] = _invoices[i].copyWith(opNumber: trimmedOp);
        changed = true;
        break;
      }
    }
    if (changed) {
      await _persist();
      notifyListeners();
    }
  }

  /// Syncs app state directly with connected Google Sheet cloud database
  Future<bool> syncWithCloud() async {
    try {
      await flushPendingRegistrations();
      final data = await ApiService.fetchCloudData();
      final cloudPatients = data['patients'] as List<Patient>? ?? [];
      final cloudAppointments = data['appointments'] as List<Appointment>? ?? [];
      final cloudInvoices = data['invoices'] as List<Invoice>? ?? [];
      final cloudInventory = data['inventory'] as List<InventoryItem>? ?? [];

      // Purge any dummy data
      _patients.removeWhere((p) => isDummyPatient(p.name, p.phone, p.id));
      _appointments.removeWhere((a) => isDummyAppointment(a.id, a.patientName, a.phone));
      _invoices.removeWhere((i) => isDummyInvoice(i.id, i.patientName));

      // Helper function to clean invoice ID for reliable matching
      String cleanInvId(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'^inv-'), '');

      // Sync Patients from Google Sheet - merge cloud records while preserving local OP/details/visits when cloud lacks them
      final existingLocal = List<Patient>.from(_patients);
      final matchedLocalIds = <String>{};
      final mergedPatients = <Patient>[];

      for (final cp in cloudPatients) {
        final localMatch = existingLocal.where((p) =>
          (p.id.isNotEmpty && cp.id.isNotEmpty && p.id == cp.id) ||
          ApiService.samePatientIdentity(p, name: cp.name, phone: cp.phone, opNumber: cp.opNumber)
        ).toList();

        if (localMatch.isNotEmpty) {
          final loc = localMatch.firstWhere(
            (m) => m.opNumber.trim().isNotEmpty,
            orElse: () => localMatch.first,
          );
          for (final lm in localMatch) {
            matchedLocalIds.add(lm.id);
          }
          final mergedVisits = List<VisitRecord>.from(cp.visits);
          for (final lm in localMatch) {
            for (final lv in lm.visits) {
              final lClean = cleanInvId(lv.invoiceId);
              final alreadyPresent = mergedVisits.any((cv) {
                final cClean = cleanInvId(cv.invoiceId);
                if (lClean.isNotEmpty && cClean.isNotEmpty) return lClean == cClean;
                return cv.date == lv.date && cv.doctor == lv.doctor && cv.notes == lv.notes && (cv.amount - lv.amount).abs() < 0.01;
              });
              if (!alreadyPresent) mergedVisits.add(lv);
            }
          }
          mergedPatients.add(Patient(
            id: cp.id.isNotEmpty ? cp.id : loc.id,
            opNumber: cp.opNumber.isNotEmpty ? cp.opNumber : loc.opNumber,
            name: cp.name.isNotEmpty ? cp.name : loc.name,
            phone: cp.phone.isNotEmpty ? cp.phone : loc.phone,
            dob: cp.dob.isNotEmpty ? cp.dob : loc.dob,
            age: cp.age > 0 ? cp.age : loc.age,
            address: cp.address.isNotEmpty ? cp.address : loc.address,
            gender: cp.gender.isNotEmpty ? cp.gender : loc.gender,
            doctor: cp.doctor.isNotEmpty ? cp.doctor : loc.doctor,
            registrationDate: cp.registrationDate.isNotEmpty ? cp.registrationDate : loc.registrationDate,
            totalVisits: mergedVisits.isNotEmpty ? mergedVisits.length : cp.totalVisits,
            totalBilled: cp.totalBilled > 0 ? cp.totalBilled : loc.totalBilled,
            visits: mergedVisits,
          ));
        } else {
          mergedPatients.add(cp);
        }
      }

      for (final loc in existingLocal) {
        if (!matchedLocalIds.contains(loc.id)) {
          mergedPatients.insert(0, loc);
        }
      }

      _patients.clear();
      _patients.addAll(mergedPatients);

      // Sync Appointments from Google Sheet while preserving local OP numbers
      final prevAppointments = List<Appointment>.from(_appointments);
      final localCreated = prevAppointments.where((a) => a.id.startsWith('APT-LOCAL-')).toList();
      _appointments.clear();
      for (final ca in cloudAppointments) {
        String aptOp = ca.opNumber;
        if (aptOp.isEmpty) {
          final prevIdx = prevAppointments.indexWhere((pa) => pa.id == ca.id);
          if (prevIdx >= 0 && prevAppointments[prevIdx].opNumber.isNotEmpty) {
            aptOp = prevAppointments[prevIdx].opNumber;
          } else {
            final pMatch = _patients.where((p) => ApiService.samePatientIdentity(p, name: ca.patientName, phone: ca.phone));
            if (pMatch.isNotEmpty && pMatch.first.opNumber.isNotEmpty) {
              aptOp = pMatch.first.opNumber;
            }
          }
        }
        _appointments.add(aptOp != ca.opNumber
            ? Appointment(
                id: ca.id,
                opNumber: aptOp,
                patientName: ca.patientName,
                phone: ca.phone,
                doctor: ca.doctor,
                date: ca.date,
                timeSlot: ca.timeSlot,
                reason: ca.reason,
                status: ca.status,
                notes: ca.notes,
              )
            : ca);
      }
      for (final loc in localCreated) {
        if (!_appointments.any((a) => a.id == loc.id)) {
          _appointments.insert(0, loc);
        }
      }

      // Sync Invoices from Google Sheet while preserving and enriching all local invoices
      final mergedInvoices = <Invoice>[];
      final processedLocalIds = <String>{};

      for (final ci in cloudInvoices) {
        final cCleanId = cleanInvId(ci.id);
        final localIdx = _invoices.indexWhere((li) {
          final lCleanId = cleanInvId(li.id);
          return (cCleanId.isNotEmpty && lCleanId == cCleanId) ||
                 (ci.id.isNotEmpty && li.id.trim().toLowerCase() == ci.id.trim().toLowerCase());
        });

        if (localIdx >= 0) {
          final li = _invoices[localIdx];
          processedLocalIds.add(li.id);

          final resolvedConsult = ci.consultationCharge > 0 ? ci.consultationCharge : li.consultationCharge;
          final resolvedXray = ci.xrayCharge > 0 ? ci.xrayCharge : li.xrayCharge;
          final resolvedPharm = ci.pharmacyCharge > 0 ? ci.pharmacyCharge : li.pharmacyCharge;
          final resolvedCustoms = ci.customCharges.isNotEmpty ? ci.customCharges : li.customCharges;
          final resolvedCustomSum = resolvedCustoms.fold<double>(0.0, (s, c) => s + c.amount);
          final resolvedTotal = ci.totalAmount > 0 ? ci.totalAmount : li.totalAmount;
          final knownSum = resolvedConsult + resolvedXray + resolvedPharm + resolvedCustomSum;
          double resolvedTreatmentCharge = ci.treatmentCharge > 0 ? ci.treatmentCharge : li.treatmentCharge;
          if (knownSum >= resolvedTotal) {
            resolvedTreatmentCharge = 0.0;
          } else {
            resolvedTreatmentCharge = resolvedTotal - knownSum;
          }

          // Merge preserving canonical cloud data while keeping any rich local entries
          mergedInvoices.add(Invoice(
            id: ci.id.isNotEmpty ? ci.id : li.id,
            patientName: ci.patientName.isNotEmpty ? ci.patientName : li.patientName,
            phone: ci.phone.isNotEmpty ? ci.phone : li.phone,
            doctor: ci.doctor.isNotEmpty && !ci.doctor.contains('Attending')
                ? ci.doctor
                : (li.doctor.isNotEmpty && !li.doctor.contains('Attending') ? li.doctor : ci.doctor),
            date: ci.date.isNotEmpty ? ci.date : li.date,
            address: ci.address.isNotEmpty ? ci.address : li.address,
            opNumber: ci.opNumber.isNotEmpty ? ci.opNumber : li.opNumber,
            consultationCharge: resolvedConsult,
            xrayCharge: resolvedXray,
            pharmacyCharge: resolvedPharm,
            treatmentCharge: resolvedTreatmentCharge,
            treatment: ci.treatment.isNotEmpty ? ci.treatment : li.treatment,
            treatmentNos: ci.treatmentNos > 0 ? ci.treatmentNos : li.treatmentNos,
            treatmentRate: ci.treatmentRate > 0 ? ci.treatmentRate : (ci.treatmentNos > 0 && resolvedTreatmentCharge > 0 ? (resolvedTreatmentCharge / ci.treatmentNos) : resolvedTreatmentCharge),
            customCharges: resolvedCustoms,
            totalAmount: resolvedTotal,
            paymentMode: ci.paymentMode.isNotEmpty ? ci.paymentMode : li.paymentMode,
            notes: ci.notes.isNotEmpty ? ci.notes : li.notes,
          ));
        } else {
          mergedInvoices.add(ci);
        }
      }

      // Add any local invoices that were not present in cloud
      for (final li in _invoices) {
        if (!processedLocalIds.contains(li.id)) {
          mergedInvoices.insert(0, li);
        }
      }

      // Backfill patient OP/address from invoices when cloud patient record lacks OP
      for (final inv in mergedInvoices) {
        if (inv.opNumber.isEmpty && inv.address.isEmpty) continue;
        for (int pIdx = 0; pIdx < _patients.length; pIdx++) {
          final pat = _patients[pIdx];
          if (ApiService.samePatientIdentity(pat, name: inv.patientName, phone: inv.phone, opNumber: inv.opNumber)) {
            if ((pat.opNumber.isEmpty && inv.opNumber.isNotEmpty) || (pat.address.isEmpty && inv.address.isNotEmpty)) {
              _patients[pIdx] = pat.copyWith(
                opNumber: pat.opNumber.isNotEmpty ? pat.opNumber : inv.opNumber,
                address: pat.address.isNotEmpty ? pat.address : inv.address,
              );
            }
            break;
          }
        }
      }

      // Cross-enrich any invoice missing opNumber, address, treatment, or charges from patient directory
      for (int i = 0; i < mergedInvoices.length; i++) {
        var inv = mergedInvoices[i];
        final pMatch = _patients.where((p) {
          final pDigits = p.phone.replaceAll(RegExp(r'\D'), '');
          final iDigits = inv.phone.replaceAll(RegExp(r'\D'), '');
          final p10 = pDigits.length >= 10 ? pDigits.substring(pDigits.length - 10) : pDigits;
          final i10 = iDigits.length >= 10 ? iDigits.substring(iDigits.length - 10) : iDigits;
          final phoneSame = p10.isNotEmpty && i10.isNotEmpty && p10 == i10;
          final nameSame = p.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
              inv.patientName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
          final opSame = p.opNumber.isNotEmpty && inv.opNumber.isNotEmpty &&
              p.opNumber.trim().toLowerCase() == inv.opNumber.trim().toLowerCase();
          return opSame || (phoneSame && nameSame) || (inv.phone.trim().isEmpty && nameSame);
        });

        if (pMatch.isNotEmpty) {
          final pat = pMatch.first;
          var updated = false;
          String newOp = inv.opNumber;
          String newAddr = inv.address;
          String newTreatment = inv.treatment;
          double newTreatmentCharge = inv.treatmentCharge;
          double newConsult = inv.consultationCharge;
          double newXray = inv.xrayCharge;
          double newPharm = inv.pharmacyCharge;

          if (newOp.isEmpty && pat.opNumber.isNotEmpty) {
            newOp = pat.opNumber;
            updated = true;
          }
          if (newAddr.isEmpty && pat.address.isNotEmpty) {
            newAddr = pat.address;
            updated = true;
          }

          final cleanId = cleanInvId(inv.id);
          VisitRecord? matchedVisit;
          for (final v in pat.visits) {
            final vClean = cleanInvId(v.invoiceId);
            if (vClean.isNotEmpty && vClean == cleanId) {
              matchedVisit = v;
              break;
            }
          }
          if (matchedVisit == null) {
            for (final v in pat.visits) {
              if (v.date.isNotEmpty && (inv.date == v.date || inv.date.contains(v.date) || v.date.contains(inv.date))) {
                if ((v.amount - inv.totalAmount).abs() < 1.0) {
                  matchedVisit = v;
                  break;
                }
              }
            }
          }
          if (matchedVisit == null) {
            for (final v in pat.visits) {
              if ((v.amount - inv.totalAmount).abs() < 1.0) {
                matchedVisit = v;
                break;
              }
            }
          }
          if (matchedVisit == null && pat.visits.length == 1) {
            matchedVisit = pat.visits.first;
          }

          List<CustomChargeItem> updatedCustoms = List.from(inv.customCharges);

          if (matchedVisit != null) {
            if (newConsult <= 0 && matchedVisit.consultationCharge > 0) {
              newConsult = matchedVisit.consultationCharge;
              updated = true;
            }
            if (newXray <= 0 && matchedVisit.xrayCharge > 0) {
              newXray = matchedVisit.xrayCharge;
              updated = true;
            }
            if (newPharm <= 0 && matchedVisit.pharmacyCharge > 0) {
              newPharm = matchedVisit.pharmacyCharge;
              updated = true;
            }
            if (newTreatment.isEmpty && matchedVisit.notes.isNotEmpty) {
              newTreatment = matchedVisit.notes;
              updated = true;
            }
            if (newTreatmentCharge <= 0 && matchedVisit.treatmentCharge > 0) {
              newTreatmentCharge = matchedVisit.treatmentCharge;
              updated = true;
            }
            if (updatedCustoms.isEmpty && matchedVisit.customCharges.isNotEmpty) {
              updatedCustoms = List.from(matchedVisit.customCharges);
              updated = true;
            }
          }

          if (newTreatment.isEmpty) {
            if (pat.diseaseHistory.isNotEmpty) {
              newTreatment = pat.diseaseHistory;
              updated = true;
            } else if (inv.notes.isNotEmpty) {
              newTreatment = inv.notes;
              updated = true;
            }
          }

          final known = newConsult + newXray + newPharm + updatedCustoms.fold<double>(0.0, (s, c) => s + c.amount);
          if (known >= inv.totalAmount) {
            if (newTreatmentCharge > 0) {
              newTreatmentCharge = 0.0;
              updated = true;
            }
          } else {
            final expectedTreatment = inv.totalAmount - known;
            if ((newTreatmentCharge - expectedTreatment).abs() > 0.01) {
              newTreatmentCharge = expectedTreatment;
              updated = true;
            }
          }

          if (newTreatment.isEmpty && (newTreatmentCharge > 0 || inv.totalAmount > known)) {
            newTreatment = pat.diseaseHistory.isNotEmpty ? pat.diseaseHistory : 'Dental Treatment & Procedure';
            updated = true;
          }

          if (updated) {
            mergedInvoices[i] = inv.copyWith(
              opNumber: newOp,
              address: newAddr,
              treatment: newTreatment,
              treatmentCharge: newTreatmentCharge,
              consultationCharge: newConsult,
              xrayCharge: newXray,
              pharmacyCharge: newPharm,
              customCharges: updatedCustoms,
            );
          }
        }
      }

      _invoices.clear();
      _invoices.addAll(mergedInvoices);

      // Sync Inventory from Google Sheet
      _inventory.clear();
      _inventory.addAll(cloudInventory);

      await _persist();
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Cloud sync notice: $e');
      return false;
    }
  }

  /// Alias for backward compatibility
  Future<bool> syncWithGoogleSheet() async {
    return syncWithCloud();
  }

  // --- CRUD Operations ---

  Future<void> savePatient(Patient patient) async {
    final pDigits = patient.phone.replaceAll(RegExp(r'\D'), '');
    final p10 = pDigits.length >= 10 ? pDigits.substring(pDigits.length - 10) : '';
    final pName = patient.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    final pOp = patient.opNumber.trim().toLowerCase();

    final idx = _patients.indexWhere((p) {
      if (p.id == patient.id) return true;
      final cDigits = p.phone.replaceAll(RegExp(r'\D'), '');
      final c10 = cDigits.length >= 10 ? cDigits.substring(cDigits.length - 10) : '';
      final cName = p.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      final cOp = p.opNumber.trim().toLowerCase();

      final opMatch = pOp.isNotEmpty && cOp.isNotEmpty && pOp == cOp;
      if (opMatch) return true;

      final phoneMatch = (p10.isNotEmpty && c10.isNotEmpty && p10 == c10) ||
          (pDigits.isNotEmpty && cDigits.isNotEmpty && pDigits == cDigits);
      if (phoneMatch) {
        if (pName.isEmpty || cName.isEmpty || pName == cName || pName.contains(cName) || cName.contains(pName)) {
          return true;
        }
      }

      return false;
    });
    if (idx >= 0) {
      final existing = _patients[idx];
      // Preserve established OP for existing patient; otherwise adopt incoming OP entered at registration.
      final effectiveOp = existing.opNumber.isNotEmpty
          ? existing.opNumber
          : patient.opNumber;
      final addedBilled = patient.totalBilled > 0 ? patient.totalBilled : patient.visits.fold<double>(0.0, (s, v) => s + v.amount);
      _patients[idx] = Patient(
        id: existing.id.isNotEmpty ? existing.id : patient.id,
        opNumber: effectiveOp,
        name: patient.name.isNotEmpty ? patient.name : existing.name,
        phone: patient.phone.isNotEmpty ? patient.phone : existing.phone,
        email: patient.email.isNotEmpty ? patient.email : existing.email,
        dob: patient.dob.isNotEmpty ? patient.dob : existing.dob,
        age: patient.age > 0 ? patient.age : existing.age,
        gender: patient.gender.isNotEmpty ? patient.gender : existing.gender,
        address: patient.address.isNotEmpty ? patient.address : existing.address,
        doctor: patient.doctor.isNotEmpty ? patient.doctor : existing.doctor,
        medicalHistory: patient.medicalHistory.isNotEmpty ? patient.medicalHistory : existing.medicalHistory,
        drugAllergies: patient.drugAllergies.isNotEmpty ? patient.drugAllergies : existing.drugAllergies,
        diseaseHistory: patient.diseaseHistory.isNotEmpty ? patient.diseaseHistory : existing.diseaseHistory,
        registrationDate: patient.registrationDate.isNotEmpty ? patient.registrationDate : existing.registrationDate,
        totalVisits: existing.totalVisits + (patient.visits.isNotEmpty ? patient.visits.length : 1),
        totalBilled: existing.totalBilled + addedBilled,
        visits: [...existing.visits, ...patient.visits],
      );
      if (effectiveOp.isNotEmpty) {
        for (int i = 0; i < _invoices.length; i++) {
          final inv = _invoices[i];
          if (inv.opNumber.isEmpty &&
              ApiService.samePatientIdentity(_patients[idx], name: inv.patientName, phone: inv.phone)) {
            _invoices[i] = inv.copyWith(opNumber: effectiveOp);
          }
        }
      }
    } else {
      _patients.insert(0, patient);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> saveAppointment(Appointment apt) async {
    final idx = _appointments.indexWhere((a) => a.id == apt.id);
    if (idx >= 0) {
      _appointments[idx] = apt;
    } else {
      _appointments.insert(0, apt);
    }
    await _persist();
    notifyListeners();

    // Push to Google Cloud in background and sync
    ApiService.syncAppointmentOnline(apt).then((ok) {
      if (ok) syncWithCloud();
    });
  }

  Future<void> updateAppointmentStatus(String id, String newStatus) async {
    final apt = _appointments.firstWhere((a) => a.id == id, orElse: () => Appointment(id: '', patientName: '', phone: '', doctor: '', date: '', timeSlot: ''));
    if (apt.id.isNotEmpty) {
      apt.status = newStatus;
      await _persist();
      notifyListeners();

      // Push update to Google Cloud and sync
      ApiService.updateAppointmentStatusOnline(apt.id, newStatus).then((ok) {
        if (ok) syncWithCloud();
      });
    }
  }

  Future<void> rescheduleAppointment(String id, String newDate, String newTime, String doctor, String notes) async {
    final apt = _appointments.firstWhere((a) => a.id == id, orElse: () => Appointment(id: '', patientName: '', phone: '', doctor: '', date: '', timeSlot: ''));
    if (apt.id.isNotEmpty) {
      apt.date = newDate;
      apt.timeSlot = newTime;
      apt.notes = notes;
      await _persist();
      notifyListeners();

      // Push reschedule to Google Cloud and sync
      ApiService.rescheduleAppointmentOnline(apt.id, apt.phone, newDate, newTime, doctor, notes).then((ok) {
        if (ok) syncWithCloud();
      });
    }
  }

  Future<void> saveInvoice(Invoice invoice) async {
    final idx = _invoices.indexWhere((i) => i.id == invoice.id);
    if (idx >= 0) {
      _invoices[idx] = invoice;
    } else {
      _invoices.insert(0, invoice);
    }

    // Also update or link to existing patient safely without cross-linking different patients
    final pIdx = _patients.indexWhere((p) {
      final opSame = invoice.opNumber.isNotEmpty && p.opNumber.isNotEmpty &&
          p.opNumber.trim().toLowerCase() == invoice.opNumber.trim().toLowerCase();
      if (opSame) return true;
      final inv10 = invoice.phone.replaceAll(RegExp(r'\D'), '');
      final p10 = p.phone.replaceAll(RegExp(r'\D'), '');
      final invTail = inv10.length >= 10 ? inv10.substring(inv10.length - 10) : inv10;
      final pTail = p10.length >= 10 ? p10.substring(p10.length - 10) : p10;
      final phoneSame = invTail.isNotEmpty && pTail.isNotEmpty && invTail == pTail;
      final nameSame = invoice.patientName.isNotEmpty &&
          p.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ') ==
              invoice.patientName.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      return (phoneSame && nameSame) || (invoice.phone.trim().isEmpty && nameSame);
    });
    if (pIdx >= 0) {
      if (_patients[pIdx].opNumber.isEmpty && invoice.opNumber.isNotEmpty) {
        _patients[pIdx] = _patients[pIdx].copyWith(opNumber: invoice.opNumber);
      }
      final existingVisitIdx = _patients[pIdx].visits.indexWhere((v) => v.invoiceId == invoice.id);
      if (existingVisitIdx < 0) {
        _patients[pIdx].totalVisits += 1;
        _patients[pIdx].totalBilled += invoice.totalAmount;
        _patients[pIdx].visits.insert(0, VisitRecord(
          date: invoice.date,
          doctor: invoice.doctor,
          notes: invoice.notes.isNotEmpty ? invoice.notes : (invoice.treatment.isNotEmpty ? invoice.treatment : 'Clinical consultation & billing'),
          invoiceId: invoice.id,
          amount: invoice.totalAmount,
          consultationCharge: invoice.consultationCharge,
          xrayCharge: invoice.xrayCharge,
          pharmacyCharge: invoice.pharmacyCharge,
          treatmentCharge: invoice.treatmentCharge,
          customCharges: invoice.customCharges,
        ));
      } else {
        final ev = _patients[pIdx].visits[existingVisitIdx];
        _patients[pIdx].visits[existingVisitIdx] = ev.copyWith(
          notes: invoice.treatment.isNotEmpty ? invoice.treatment : (invoice.notes.isNotEmpty ? invoice.notes : ev.notes),
          consultationCharge: invoice.consultationCharge > 0 ? invoice.consultationCharge : ev.consultationCharge,
          xrayCharge: invoice.xrayCharge > 0 ? invoice.xrayCharge : ev.xrayCharge,
          pharmacyCharge: invoice.pharmacyCharge > 0 ? invoice.pharmacyCharge : ev.pharmacyCharge,
          treatmentCharge: invoice.treatmentCharge > 0 ? invoice.treatmentCharge : ev.treatmentCharge,
          customCharges: invoice.customCharges.isNotEmpty ? invoice.customCharges : ev.customCharges,
          amount: invoice.totalAmount > 0 ? invoice.totalAmount : ev.amount,
        );
      }
    }

    await _persist();
    notifyListeners();
  }

  Future<void> adjustStock(String itemId, int delta) async {
    final idx = _inventory.indexWhere((i) => i.id == itemId);
    if (idx >= 0) {
      final current = _inventory[idx].quantity;
      final updated = (current + delta).clamp(0, 99999);
      _inventory[idx].quantity = updated;
      await _persist();
      notifyListeners();
    }
  }

  Future<void> saveInventoryItem(InventoryItem item) async {
    final idx = _inventory.indexWhere((i) => i.id == item.id);
    if (idx >= 0) {
      _inventory[idx] = item;
    } else {
      _inventory.insert(0, item);
    }
    await _persist();
    notifyListeners();
  }

  // --- Financial Analytics Calculations ---

  Map<String, dynamic> getAccountsSummary(String period) {
    // Periods: 'today', 'week', 'month', 'all'
    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);

    List<Invoice> filteredInvoices = [];

    if (period == 'today') {
      filteredInvoices = _invoices.where((i) => i.date == todayStr).toList();
    } else if (period == 'week') {
      final sevenDaysAgo = now.subtract(const Duration(days: 7));
      filteredInvoices = _invoices.where((i) {
        try {
          final dt = DateTime.parse(i.date);
          return dt.isAfter(sevenDaysAgo) && dt.isBefore(now.add(const Duration(days: 1)));
        } catch (_) {
          return false;
        }
      }).toList();
    } else if (period == 'month') {
      final monthPrefix = DateFormat('yyyy-MM').format(now);
      filteredInvoices = _invoices.where((i) => i.date.startsWith(monthPrefix)).toList();
    } else {
      filteredInvoices = List.from(_invoices);
    }

    double totalRevenue = 0.0;
    double consultationTotal = 0.0;
    double xrayTotal = 0.0;
    double pharmacyTotal = 0.0;

    double cashTotal = 0.0;
    double upiTotal = 0.0;
    double cardTotal = 0.0;
    double pendingTotal = 0.0;

    for (var inv in filteredInvoices) {
      totalRevenue += inv.totalAmount;
      consultationTotal += inv.consultationCharge;
      xrayTotal += inv.xrayCharge;
      pharmacyTotal += inv.pharmacyCharge;

      final mode = inv.paymentMode.toLowerCase();
      if (mode.contains('upi') || mode.contains('online')) {
        upiTotal += inv.totalAmount;
      } else if (mode.contains('card')) {
        cardTotal += inv.totalAmount;
      } else if (mode.contains('pending')) {
        pendingTotal += inv.totalAmount;
      } else {
        cashTotal += inv.totalAmount;
      }
    }

    // Overall metrics for the 4 stat cards
    double dailyTotal = 0;
    int dailyVisits = 0;
    double weeklyTotal = 0;
    int weeklyVisits = 0;
    double monthlyTotal = 0;
    int monthlyVisits = 0;
    double lifetimeTotal = 0;
    int lifetimeVisits = _invoices.length;

    final sevenDaysAgo = now.subtract(const Duration(days: 7));
    final monthPrefix = DateFormat('yyyy-MM').format(now);

    for (var inv in _invoices) {
      lifetimeTotal += inv.totalAmount;
      if (inv.date == todayStr) {
        dailyTotal += inv.totalAmount;
        dailyVisits++;
      }
      try {
        final dt = DateTime.parse(inv.date);
        if (dt.isAfter(sevenDaysAgo) && dt.isBefore(now.add(const Duration(days: 1)))) {
          weeklyTotal += inv.totalAmount;
          weeklyVisits++;
        }
      } catch (_) {}
      if (inv.date.startsWith(monthPrefix)) {
        monthlyTotal += inv.totalAmount;
        monthlyVisits++;
      }
    }

    return {
      'dailyTotal': dailyTotal,
      'dailyVisits': dailyVisits,
      'weeklyTotal': weeklyTotal,
      'weeklyVisits': weeklyVisits,
      'monthlyTotal': monthlyTotal,
      'monthlyVisits': monthlyVisits,
      'lifetimeTotal': lifetimeTotal,
      'lifetimeVisits': lifetimeVisits,
      // Active period breakdown
      'filteredRevenue': totalRevenue,
      'filteredVisits': filteredInvoices.length,
      'consultationTotal': consultationTotal,
      'xrayTotal': xrayTotal,
      'pharmacyTotal': pharmacyTotal,
      'cashTotal': cashTotal,
      'upiTotal': upiTotal,
      'cardTotal': cardTotal,
      'pendingTotal': pendingTotal,
      'invoices': filteredInvoices,
    };
  }

  // Stock summary
  Map<String, dynamic> getStockSummary() {
    int totalItems = _inventory.length;
    int lowStockCount = _inventory.where((i) => i.isLowStock).length;
    int expiringSoonCount = _inventory.where((i) => i.isExpiringSoon).length;
    double totalValuation = _inventory.fold(0.0, (acc, i) => acc + (i.unitPrice * i.quantity));

    return {
      'totalItems': totalItems,
      'lowStockCount': lowStockCount,
      'expiringSoonCount': expiringSoonCount,
      'totalValuation': totalValuation,
    };
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('manjaly_patients', jsonEncode(_patients.map((p) => p.toJson()).toList()));
      await prefs.setString('manjaly_appointments', jsonEncode(_appointments.map((a) => a.toJson()).toList()));
      await prefs.setString('manjaly_invoices', jsonEncode(_invoices.map((i) => i.toJson()).toList()));
      await prefs.setString('manjaly_inventory', jsonEncode(_inventory.map((i) => i.toJson()).toList()));
    } catch (e) {
      debugPrint('Persistence error: $e');
    }
  }
}
