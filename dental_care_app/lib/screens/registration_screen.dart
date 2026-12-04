import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/patient.dart';
import '../models/invoice.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/invoice_receipt_dialog.dart';
import '../constants/treatments.dart';

class RegistrationScreen extends StatefulWidget {
  final StorageService storage;
  final VoidCallback? onNavigateToAppointments;
  final Patient? initialPatient;

  const RegistrationScreen({
    super.key,
    required this.storage,
    this.onNavigateToAppointments,
    this.initialPatient,
  });

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isRevisit = false;
  bool _isAlreadyRegistered = false;
  bool _opAutoFilled = false;
  bool _manualOpMode = false;
  bool _isCheckingPatient = false;
  String? _checkStatusMessage;
  bool _checkStatusSuccess = false;
  String? _suggestedOpNumber;
  String? _suggestedPatientName;
  DateTime _selectedDate = DateTime.now();
  final _dateController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _opController = TextEditingController();
  final _ageController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _treatmentController = TextEditingController();
  final _chiefComplaintController = TextEditingController();
  final _diseaseHistoryController = TextEditingController();
  final _drugAllergiesController = TextEditingController();
  final _consultationController = TextEditingController();
  final _xrayController = TextEditingController();
  final _pharmacyController = TextEditingController();
  final _advancePaymentController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _dateController.text = DateFormat('yyyy-MM-dd').format(_selectedDate);
    widget.storage.addListener(_onStorageUpdated);
    if (widget.initialPatient != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _populatePatientData(widget.initialPatient!);
        }
      });
    }
  }

  void _onStorageUpdated() {
    if (!mounted) return;
    if (_phoneController.text.trim().isNotEmpty || _nameController.text.trim().isNotEmpty) {
      if (_opController.text.trim().isEmpty || _ageController.text.trim().isEmpty || _addressController.text.trim().isEmpty) {
        _checkExistingPatient();
      }
    }
  }

  String _gender = 'Male';
  String _doctor = kClinicDoctors[0];
  final _manualDoctorController = TextEditingController();
  String _medicalHistory = 'No Significant Medical History';
  String _paymentMode = 'UPI / Online';

  final _treatmentChargeController = TextEditingController();
  final List<Map<String, TextEditingController>> _customChargeRows = [];
  String? _selectedChargeDropdown;

  final List<String> _medicalHistoryOptions = [
    'No Significant Medical History',
    'Hypertension',
    'Diabetes',
    'Cardiac Condition',
    'Asthma',
    'Bleeding Disorders',
    'Pregnant / Lactating',
  ];

  final List<String> _paymentModes = [
    'Cash',
    'UPI / Online',
    'Card',
    'Payment Pending',
  ];

  @override
  void dispose() {
    widget.storage.removeListener(_onStorageUpdated);
    _dateController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _opController.dispose();
    _ageController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _treatmentController.dispose();
    _chiefComplaintController.dispose();
    _diseaseHistoryController.dispose();
    _drugAllergiesController.dispose();
    _manualDoctorController.dispose();
    _consultationController.dispose();
    _treatmentChargeController.dispose();
    _xrayController.dispose();
    _pharmacyController.dispose();
    _advancePaymentController.dispose();
    _notesController.dispose();
    for (final row in _customChargeRows) {
      row['title']?.dispose();
      row['amount']?.dispose();
    }
    super.dispose();
  }

  Future<void> _selectRegistrationDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000), // allows selecting previous dates
      lastDate: DateTime(2100),
      helpText: 'SELECT DATE',
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _dateController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  double get _totalAmount {
    final c = (double.tryParse(_consultationController.text) ?? 0.0).clamp(0.0, double.infinity);
    final t = (double.tryParse(_treatmentChargeController.text) ?? 0.0).clamp(0.0, double.infinity);
    final x = (double.tryParse(_xrayController.text) ?? 0.0).clamp(0.0, double.infinity);
    final p = (double.tryParse(_pharmacyController.text) ?? 0.0).clamp(0.0, double.infinity);
    double customs = 0.0;
    for (final row in _customChargeRows) {
      customs += (double.tryParse(row['amount']?.text ?? '') ?? 0.0).clamp(0.0, double.infinity);
    }
    return c + t + x + p + customs;
  }

  double get _advancePayment {
    final raw = _advancePaymentController.text.trim();
    final isPending = _paymentMode.toLowerCase().contains('pending');
    if (raw.isEmpty && !isPending) return 0.0;
    return (double.tryParse(raw) ?? 0.0).clamp(0.0, double.infinity);
  }

  double get _balanceRemaining {
    final raw = _advancePaymentController.text.trim();
    final isPending = _paymentMode.toLowerCase().contains('pending');
    if (raw.isEmpty && !isPending) return 0.0;
    return (_totalAmount - _advancePayment).clamp(0.0, double.infinity);
  }

  void _addCustomChargeRow([String title = '', String amount = '']) {
    setState(() {
      _customChargeRows.add({
        'title': TextEditingController(text: title),
        'amount': TextEditingController(text: amount),
      });
    });
  }

  void _removeCustomChargeRow(int index) {
    setState(() {
      if (index >= 0 && index < _customChargeRows.length) {
        final removed = _customChargeRows.removeAt(index);
        removed['title']?.dispose();
        removed['amount']?.dispose();
      }
    });
  }

  void _checkExistingPatient() {
    final qDigits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final q10 = qDigits.length >= 10 ? qDigits.substring(qDigits.length - 10) : '';
    final nameVal = _nameController.text.trim();
    final opQuery = _opController.text.trim();
    final opKey = ApiService.normalizeOpKey(opQuery);

    List<Patient> matches = [];
    if (_isRevisit) {
      if (q10.isNotEmpty) {
        matches = widget.storage.patients.where((p) =>
          ApiService.samePatientIdentity(p, name: nameVal, phone: _phoneController.text)
        ).toList();
      } else if (opKey.length >= 3 && !_opAutoFilled && nameVal.isEmpty) {
        matches = widget.storage.patients.where((p) {
          final pKey = ApiService.normalizeOpKey(p.opNumber);
          return p.opNumber.trim().isNotEmpty &&
              (p.opNumber.trim().toLowerCase() == opQuery.toLowerCase() || pKey == opKey);
        }).toList();
      }
    } else if (q10.isNotEmpty && nameVal.length >= 2) {
      // On New Patient registration page, require both phone and exact/matching name
      // so family members sharing a phone number do not collide or auto-lock OP.
      final cleanQName = nameVal.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
      matches = widget.storage.patients.where((p) {
        final pName = p.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
        return pName == cleanQName &&
            ApiService.samePatientIdentity(p, name: nameVal, phone: _phoneController.text);
      }).toList();
    }

    if (matches.isNotEmpty) {
      String op = '';
      int bestAge = 0;
      String bestAddr = '';
      final matched = matches.firstWhere(
        (p) => p.opNumber.trim().isNotEmpty,
        orElse: () => matches.first,
      );
      for (final m in matches) {
        if (op.isEmpty && m.opNumber.trim().isNotEmpty) op = m.opNumber.trim();
        if (bestAge == 0 && m.age > 0) bestAge = m.age;
        if (bestAddr.isEmpty && m.address.trim().isNotEmpty) bestAddr = m.address.trim();
      }
      final hasUserTypedOp = _opController.text.trim().isNotEmpty && !_opAutoFilled;
      setState(() {
        _isAlreadyRegistered = true;
        _suggestedOpNumber = op.isNotEmpty ? op : null;
        _suggestedPatientName = matched.name;
        if (op.isNotEmpty && (_isRevisit || !hasUserTypedOp)) {
          _opController.text = op;
          _opAutoFilled = true;
        }
        if (_ageController.text.trim().isEmpty && bestAge > 0) {
          _ageController.text = bestAge.toString();
        }
        if (_addressController.text.trim().isEmpty && bestAddr.isNotEmpty) {
          _addressController.text = bestAddr;
        }
      });
      if (_isRevisit && nameVal.isEmpty) {
        _populatePatientData(matched.copyWith(
          opNumber: op.isNotEmpty ? op : matched.opNumber,
          age: bestAge > 0 ? bestAge : matched.age,
          address: bestAddr.isNotEmpty ? bestAddr : matched.address,
        ));
      }
      return;
    }

    if (_isAlreadyRegistered) {
      setState(() {
        _isAlreadyRegistered = false;
        _suggestedOpNumber = null;
        _suggestedPatientName = null;
        if (_opAutoFilled) {
          _opController.clear();
          _opAutoFilled = false;
        }
      });
    }
  }

  /// Checks Google Sheets & local patient directory by matching Name + Phone (or OP Number), then autofills OP, Age & Address.
  Future<void> _handleCheckPatientPressed() async {
    final nameVal = _nameController.text.trim();
    final phoneVal = _phoneController.text.trim();
    final opVal = _opController.text.trim();
    final qDigits = phoneVal.replaceAll(RegExp(r'\D'), '');
    final q10 = qDigits.length >= 10 ? qDigits.substring(qDigits.length - 10) : '';
    final opOnlyLookup = opVal.length >= 3 && nameVal.isEmpty && qDigits.isEmpty;

    if (!opOnlyLookup && (nameVal.length < 2 || q10.length < 10)) {
      setState(() {
        _checkStatusSuccess = false;
        _checkStatusMessage = 'Please enter Full Name and a 10-digit Phone Number to check the patient.';
      });
      return;
    }

    setState(() {
      _isCheckingPatient = true;
      _checkStatusMessage = null;
    });

    try {
      Patient? matched;

      // 1. Query cloud search by phone or OP first for fresh sheet data
      final cloudQuery = q10.isNotEmpty ? q10 : opVal;
      final cloudResults = await ApiService.searchPatientsInCloud(cloudQuery);
      final cloudMatches = cloudResults.where((p) =>
        opOnlyLookup
            ? ApiService.samePatientIdentity(p, opNumber: opVal)
            : ApiService.samePatientIdentity(p, name: nameVal, phone: phoneVal)
      ).toList();

      if (cloudMatches.isNotEmpty) {
        matched = cloudMatches.firstWhere(
          (p) => p.opNumber.trim().isNotEmpty,
          orElse: () => cloudMatches.first,
        );
      }

      // 2. Sync full sheet directory if not found yet (or to enrich missing OP/age/address)
      if (matched == null || matched.opNumber.trim().isEmpty || matched.age == 0 || matched.address.trim().isEmpty) {
        await widget.storage.syncWithCloud();
        final localMatches = widget.storage.patients.where((p) =>
          opOnlyLookup
              ? ApiService.samePatientIdentity(p, opNumber: opVal)
              : ApiService.samePatientIdentity(p, name: nameVal, phone: phoneVal)
        ).toList();
        if (localMatches.isNotEmpty) {
          final bestLocal = localMatches.firstWhere(
            (p) => p.opNumber.trim().isNotEmpty,
            orElse: () => localMatches.first,
          );
          if (matched == null) {
            matched = bestLocal;
          } else {
            matched = Patient(
              id: matched.id.isNotEmpty ? matched.id : bestLocal.id,
              opNumber: matched.opNumber.trim().isNotEmpty ? matched.opNumber : bestLocal.opNumber,
              name: matched.name.isNotEmpty ? matched.name : bestLocal.name,
              phone: matched.phone.isNotEmpty ? matched.phone : bestLocal.phone,
              dob: matched.dob.isNotEmpty ? matched.dob : bestLocal.dob,
              age: matched.age > 0 ? matched.age : bestLocal.age,
              address: matched.address.trim().isNotEmpty ? matched.address : bestLocal.address,
              gender: matched.gender.isNotEmpty ? matched.gender : bestLocal.gender,
              doctor: matched.doctor.isNotEmpty ? matched.doctor : bestLocal.doctor,
              registrationDate: matched.registrationDate.isNotEmpty ? matched.registrationDate : bestLocal.registrationDate,
              visits: bestLocal.visits.isNotEmpty ? bestLocal.visits : matched.visits,
            );
          }
        }
      }

      if (!mounted) return;

      if (matched != null) {
        final op = matched.opNumber.trim();
        final filledParts = <String>[];
        setState(() {
          _isRevisit = true;
          _isAlreadyRegistered = true;
          _suggestedPatientName = matched!.name;
          _suggestedOpNumber = op.isNotEmpty ? op : null;
          if (_nameController.text.trim().isEmpty && matched.name.trim().isNotEmpty) {
            _nameController.text = matched.name.trim();
          }
          if (_phoneController.text.trim().isEmpty && matched.phone.trim().isNotEmpty) {
            _phoneController.text = matched.phone.trim();
          }
          if (op.isNotEmpty) {
            _opController.text = op;
            _opAutoFilled = true;
            filledParts.add('OP: $op');
          }
          if (matched.age > 0) {
            _ageController.text = matched.age.toString();
            filledParts.add('Age: ${matched.age}');
          }
          if (matched.address.trim().isNotEmpty) {
            _addressController.text = matched.address.trim();
            filledParts.add('Address');
          }
          if (matched.gender.trim().isNotEmpty) {
            _gender = matched.gender.trim();
          }
          _checkStatusSuccess = true;
          _checkStatusMessage = filledParts.isNotEmpty
              ? 'Existing patient found (${matched.name})! Auto-filled ${filledParts.join(', ')}.'
              : 'Existing patient found (${matched.name}), but OP, Age, and Address are blank in sheet.';
        });
      } else {
        setState(() {
          _checkStatusSuccess = false;
          _checkStatusMessage = 'No existing patient found matching Name "$nameVal" & Phone "$phoneVal".';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _checkStatusSuccess = false;
          _checkStatusMessage = 'Could not reach sheet right now; checked local records.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingPatient = false);
      }
    }
  }

  void _onPhoneChanged(String val) {
    _checkExistingPatient();
  }

  void _onNameChanged(String val) {
    _checkExistingPatient();
  }

  void _populatePatientData(Patient existing) {
    String op = existing.opNumber.trim();
    if (op.isEmpty) {
      for (final p in widget.storage.patients) {
        if (p.opNumber.trim().isNotEmpty &&
            ApiService.samePatientIdentity(p, name: existing.name, phone: existing.phone)) {
          op = p.opNumber.trim();
          break;
        }
      }
    }
    setState(() {
      _isRevisit = true;
      _isAlreadyRegistered = true;
      _suggestedOpNumber = op.isNotEmpty ? op : null;
      _suggestedPatientName = existing.name;
      _nameController.text = existing.name;
      _phoneController.text = existing.phone;
      if (op.isNotEmpty) {
        _opController.text = op;
        _opAutoFilled = true;
      } else if (_opAutoFilled) {
        _opController.clear();
        _opAutoFilled = false;
      }
      _ageController.text = existing.age > 0 ? existing.age.toString() : '';
      _emailController.text = existing.email;
      _addressController.text = existing.address;
      _gender = existing.gender.isNotEmpty ? existing.gender : 'Male';
      final existingDoc = existing.doctor.isNotEmpty ? existing.doctor : kClinicDoctors[0];
      if (kClinicDoctors.contains(existingDoc)) {
        _doctor = existingDoc;
      } else {
        _doctor = 'Other (Type Manually)';
        _manualDoctorController.text = existingDoc;
      }
      if (existing.diseaseHistory.contains(' - ')) {
        final parts = existing.diseaseHistory.split(' - ');
        _chiefComplaintController.text = parts[0].trim();
        _treatmentController.text = parts.sublist(1).join(' - ').trim();
      } else {
        _treatmentController.text = existing.diseaseHistory;
        _chiefComplaintController.text = '';
      }
      _diseaseHistoryController.text = existing.diseaseHistory;
      _drugAllergiesController.text = existing.drugAllergies == 'None' ? '' : existing.drugAllergies;
      if (_medicalHistoryOptions.contains(existing.medicalHistory)) {
        _medicalHistory = existing.medicalHistory;
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Already registered patient recognized: ${existing.name} ($op)'),
        backgroundColor: AppTheme.primaryTeal,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _openPatientLookupModal() {
    final searchCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final query = searchCtrl.text.trim().toLowerCase();
          final qDigits = query.replaceAll(RegExp(r'\D'), '');

          final matched = widget.storage.patients.where((p) {
            if (query.isEmpty) return true;
            final pDigits = p.phone.replaceAll(RegExp(r'\D'), '');
            return p.name.toLowerCase().contains(query) ||
                p.phone.contains(query) ||
                (qDigits.length >= 3 && pDigits.contains(qDigits)) ||
                p.opNumber.toLowerCase().contains(query) ||
                p.doctor.toLowerCase().contains(query);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              top: 20,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.65,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Select Patient for Revisit',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Search by Name, Phone, or OP #...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                searchCtrl.clear();
                                setModalState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: matched.isEmpty
                        ? const Center(child: Text('No matching registered patients found.'))
                        : ListView.separated(
                            itemCount: matched.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final p = matched[idx];
                              return ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: AppTheme.primarySubtle,
                                  child: Text(
                                    p.name.isNotEmpty ? p.name[0].toUpperCase() : 'P',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.primaryDark),
                                  ),
                                ),
                                title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text('${p.opNumber} • ${p.phone} • ${p.doctor}'),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: const BorderSide(color: Color(0xFFE2E8F0)),
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  _populatePatientData(p);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openTreatmentPickerModal() {
    final searchCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final query = searchCtrl.text.trim().toLowerCase();
          final filteredTreatments = kDentalTreatments.where((t) {
            if (query.isEmpty) return true;
            return t.toLowerCase().contains(query);
          }).toList();

          return Padding(
            padding: EdgeInsets.only(
              top: 20,
              left: 20,
              right: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.7,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Select Dental Treatment',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Search from ${kDentalTreatments.length} treatments (e.g. RCT, CROWN, ALIGNER)...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                searchCtrl.clear();
                                setModalState(() {});
                              },
                            )
                          : null,
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filteredTreatments.isEmpty
                        ? const Center(child: Text('No treatments matched your search.'))
                        : ListView.separated(
                            itemCount: filteredTreatments.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 6),
                            itemBuilder: (context, idx) {
                              final treatment = filteredTreatments[idx];
                              final isSelected = _treatmentController.text == treatment;

                              return ListTile(
                                leading: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? AppTheme.primaryTeal : AppTheme.primarySubtle,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.healing_outlined,
                                    size: 16,
                                    color: isSelected ? Colors.white : AppTheme.primaryDark,
                                  ),
                                ),
                                title: Text(
                                  treatment,
                                  style: TextStyle(
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                    color: isSelected ? AppTheme.primaryDark : const Color(0xFF0F172A),
                                    fontSize: 13,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(Icons.check_circle, color: AppTheme.primaryTeal, size: 20)
                                    : null,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: isSelected ? AppTheme.primaryTeal : const Color(0xFFE2E8F0),
                                  ),
                                ),
                                onTap: () {
                                  Navigator.pop(ctx);
                                  setState(() {
                                    _treatmentController.text = treatment;
                                    _selectedChargeDropdown = treatment;
                                    if (kTreatmentSuggestedCharges.containsKey(treatment)) {
                                      _treatmentChargeController.text =
                                          kTreatmentSuggestedCharges[treatment]!.toStringAsFixed(0);
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final now = DateTime.now();
    final selectedDateStr = _dateController.text.trim().isNotEmpty
        ? _dateController.text.trim()
        : DateFormat('yyyy-MM-dd').format(_selectedDate);
    final invId = 'INV-${now.year}-${DateFormat('MMddHHmm').format(now)}';

    final qDigits = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final q10 = qDigits.length >= 10 ? qDigits.substring(qDigits.length - 10) : '';

    // 1. Check returning patient identity by Phone + Name first
    final enteredOp = _opController.text.trim();
    final cleanInputName = _nameController.text.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    Patient existing = Patient(id: '', opNumber: '', name: '', phone: '', gender: '', doctor: '', registrationDate: '');
    if (q10.isNotEmpty) {
      final identityMatches = widget.storage.patients.where((p) {
        if (!_isRevisit && enteredOp.isNotEmpty && p.opNumber.trim().isNotEmpty &&
            ApiService.normalizeOpKey(p.opNumber) != ApiService.normalizeOpKey(enteredOp)) {
          // On Registration page with a distinct custom OP entered, only treat as same person if name matches exactly.
          final pCleanName = p.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
          if (pCleanName != cleanInputName) return false;
        }
        return ApiService.samePatientIdentity(p, name: _nameController.text, phone: _phoneController.text);
      }).toList();
      if (identityMatches.isNotEmpty) {
        existing = identityMatches.firstWhere(
          (p) => p.opNumber.trim().isNotEmpty,
          orElse: () => identityMatches.first,
        );
      }
    }

    // 2. Enforce unique OP number per customer
    if (enteredOp.isNotEmpty) {
      final opKey = ApiService.normalizeOpKey(enteredOp);
      final opOwner = widget.storage.patients.firstWhere(
        (p) => p.opNumber.trim().isNotEmpty &&
            (p.opNumber.trim().toLowerCase() == enteredOp.toLowerCase() ||
                (opKey.isNotEmpty && ApiService.normalizeOpKey(p.opNumber) == opKey)),
        orElse: () => Patient(id: '', opNumber: '', name: '', phone: '', gender: '', doctor: '', registrationDate: ''),
      );
      if (opOwner.id.isNotEmpty) {
        final samePerson = ApiService.samePatientIdentity(
          opOwner,
          name: _nameController.text,
          phone: _phoneController.text,
        );
        if (!samePerson) {
          setState(() => _isSubmitting = false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('OP Number "$enteredOp" is already assigned to ${opOwner.name}. Please enter a unique OP Number or clear it to auto-assign.'),
                backgroundColor: Colors.red.shade700,
              ),
            );
          }
          return;
        }
        if (existing.id.isEmpty) {
          existing = opOwner;
        }
      }
    }

    // 3. Resolve fixed OP: keep existing permanent OP if established, else keep user-entered OP, else generate unique OP
    String opNumber = '';
    if (existing.id.isNotEmpty && existing.opNumber.trim().isNotEmpty) {
      _isRevisit = true;
      opNumber = existing.opNumber.trim();
    } else if (existing.id.isNotEmpty) {
      _isRevisit = true;
      opNumber = enteredOp;
    } else {
      opNumber = enteredOp;
    }

    if (opNumber.isEmpty) {
      final pfx = DateFormat('yyMM').format(now);
      final usedOps = widget.storage.patients
          .map((p) => p.opNumber.trim().toLowerCase())
          .where((o) => o.isNotEmpty)
          .toSet();
      int seq = 1000 + (now.millisecondsSinceEpoch % 9000);
      for (int attempt = 0; attempt < 50; attempt++) {
        final candidate = 'OP-$pfx-${seq + attempt}';
        if (!usedOps.contains(candidate.toLowerCase())) {
          opNumber = candidate;
          break;
        }
      }
      if (opNumber.isEmpty) {
        opNumber = 'OP-$pfx-${now.millisecondsSinceEpoch % 100000}';
      }
    }
    _opController.text = opNumber;

    final patientId = existing.id.isNotEmpty
        ? existing.id
        : (opNumber.isNotEmpty
            ? 'PAT-$opNumber'
            : 'PAT-${DateFormat('ddHHmm').format(now)}');

    final effectiveDoctor = _doctor == 'Other (Type Manually)'
        ? (_manualDoctorController.text.trim().isNotEmpty
            ? _manualDoctorController.text.trim()
            : 'Attending Doctor')
        : _doctor;

    final combinedTreatments = [
      _chiefComplaintController.text.trim(),
      _treatmentController.text.trim(),
    ].where((s) => s.isNotEmpty).join(' - ');
    final effectiveDisease = combinedTreatments.isNotEmpty
        ? combinedTreatments
        : _diseaseHistoryController.text.trim();

    final customChargesList = _customChargeRows
        .map((r) => CustomChargeItem(
              title: r['title']?.text.trim() ?? '',
              amount: double.tryParse(r['amount']?.text.trim() ?? '') ?? 0.0,
            ))
        .where((c) => c.title.isNotEmpty || c.amount > 0)
        .toList();

    final tChargeVal = (double.tryParse(_treatmentChargeController.text) ?? 0.0).clamp(0.0, double.infinity);
    final consultVal = (double.tryParse(_consultationController.text) ?? 0.0).clamp(0.0, double.infinity);
    final xrayVal = (double.tryParse(_xrayController.text) ?? 0.0).clamp(0.0, double.infinity);
    final pharmVal = (double.tryParse(_pharmacyController.text) ?? 0.0).clamp(0.0, double.infinity);
    final treatText = _treatmentController.text.trim().isNotEmpty
        ? _treatmentController.text.trim()
        : effectiveDisease;

    final newVisit = VisitRecord(
      date: selectedDateStr,
      doctor: effectiveDoctor,
      notes: treatText,
      invoiceId: invId,
      amount: _totalAmount,
      consultationCharge: consultVal,
      xrayCharge: xrayVal,
      pharmacyCharge: pharmVal,
      treatmentCharge: tChargeVal,
      advancePayment: _advancePayment,
      balanceRemaining: _balanceRemaining,
      customCharges: customChargesList,
    );

    final patient = Patient(
      id: patientId,
      opNumber: opNumber,
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      email: _emailController.text.trim(),
      age: int.tryParse(_ageController.text.trim()) ?? 0,
      gender: _gender,
      address: _addressController.text.trim(),
      doctor: effectiveDoctor,
      medicalHistory: _medicalHistory == 'No Significant Medical History' ? '' : _medicalHistory,
      drugAllergies: _drugAllergiesController.text.trim(),
      diseaseHistory: effectiveDisease,
      registrationDate: selectedDateStr,
      totalVisits: 1,
      totalBilled: _totalAmount,
      visits: [newVisit],
    );

    final invoice = Invoice(
      id: invId,
      patientName: patient.name,
      phone: patient.phone,
      doctor: effectiveDoctor,
      date: selectedDateStr,
      address: patient.address,
      opNumber: patient.opNumber,
      consultationCharge: consultVal,
      treatmentCharge: tChargeVal,
      treatment: treatText,
      treatmentNos: 1,
      treatmentRate: tChargeVal,
      xrayCharge: xrayVal,
      pharmacyCharge: pharmVal,
      customCharges: customChargesList,
      totalAmount: _totalAmount,
      advancePayment: _advancePayment,
      balanceRemaining: _balanceRemaining,
      paymentMode: _paymentMode,
      notes: _notesController.text.trim(),
    );

    // Save locally
    await widget.storage.savePatient(patient);
    await widget.storage.saveInvoice(invoice);

    // Sync online with Google Sheet and refresh state once sheet commits
    ApiService.syncRegistrationOnlineWithResult(patient, invoice).then((result) async {
      if (result != null) {
        final serverOp = (result['invoice'] is Map ? result['invoice']['opNumber'] : null)?.toString().trim() ?? '';
        if (serverOp.isNotEmpty && serverOp != patient.opNumber) {
          await widget.storage.updatePatientAndInvoiceOp(patient.id, invoice.id, serverOp);
        }
        await Future.delayed(const Duration(seconds: 2));
        await widget.storage.syncWithCloud();
      } else {
        await widget.storage.queuePendingRegistration(patient, invoice);
      }
    });

    setState(() => _isSubmitting = false);

    if (!mounted) return;

    // Show Invoice Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => InvoiceReceiptDialog(invoice: invoice),
    );

    // Reset Form for next patient
    _resetForm();
  }

  void _resetForm() {
    _formKey.currentState?.reset();
    _isRevisit = false;
    _isAlreadyRegistered = false;
    _opAutoFilled = false;
    _manualOpMode = false;
    _isCheckingPatient = false;
    _checkStatusMessage = null;
    _checkStatusSuccess = false;
    _suggestedOpNumber = null;
    _suggestedPatientName = null;
    _selectedDate = DateTime.now();
    _dateController.text = DateFormat('yyyy-MM-dd').format(_selectedDate);
    _nameController.clear();
    _phoneController.clear();
    _opController.clear();
    _ageController.clear();
    _emailController.clear();
    _addressController.clear();
    _treatmentController.clear();
    _chiefComplaintController.clear();
    _diseaseHistoryController.clear();
    _drugAllergiesController.clear();
    _medicalHistory = 'No Significant Medical History';
    _notesController.clear();
    _consultationController.clear();
    _treatmentChargeController.clear();
    _xrayController.clear();
    _pharmacyController.clear();
    _advancePaymentController.clear();
    for (final row in _customChargeRows) {
      row['title']?.dispose();
      row['amount']?.dispose();
    }
    _customChargeRows.clear();
    _selectedChargeDropdown = null;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryTeal.withValues(alpha: 0.25),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isRevisit ? 'Patient Revisit & Consultation' : 'New Patient Registration',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Quick clinical admission, vitals & instant billing',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Revisit Toggle
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _isRevisit = false;
                          _isAlreadyRegistered = false;
                          _suggestedOpNumber = null;
                          _suggestedPatientName = null;
                          if (_opAutoFilled) {
                            _opAutoFilled = false;
                            _opController.clear();
                          }
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !_isRevisit ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: !_isRevisit
                                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4)]
                                : [],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '✨ New Patient',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: !_isRevisit ? AppTheme.primaryTeal : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isRevisit = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: _isRevisit ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: _isRevisit
                                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4)]
                                : [],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '🔄 Revisit Consultation',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: _isRevisit ? AppTheme.primaryTeal : const Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (_isRevisit) ...[
                OutlinedButton.icon(
                  onPressed: _openPatientLookupModal,
                  icon: const Icon(Icons.person_search_rounded, color: AppTheme.primaryTeal),
                  label: const Text(
                    'Search & Select Returning Patient',
                    style: TextStyle(color: AppTheme.primaryTeal, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppTheme.primaryTeal, width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // Section 1: Demographics
              _sectionTitle('1. Patient Demographics & Contact'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      if (_isAlreadyRegistered && (_suggestedOpNumber?.isNotEmpty ?? false)) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF10B981), width: 1.5),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10B981).withValues(alpha: 0.1),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 2),
                                child: Icon(Icons.verified_user_rounded, color: Color(0xFF0F766E), size: 24),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Already Registered Patient Detected',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF065F46),
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    RichText(
                                      text: TextSpan(
                                        style: const TextStyle(color: Color(0xFF047857), fontSize: 12),
                                        children: [
                                          TextSpan(
                                            text: _suggestedPatientName != null && _suggestedPatientName!.isNotEmpty
                                                ? 'Patient "$_suggestedPatientName" is already registered. Suggested OP: '
                                                : 'Patient is already registered. Suggested OP: ',
                                          ),
                                          TextSpan(
                                            text: _suggestedOpNumber!,
                                            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF0F766E)),
                                          ),
                                          const TextSpan(text: ' (Auto-filled)'),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F766E),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  _suggestedOpNumber!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      TextFormField(
                        controller: _dateController,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Date *',
                          prefixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.edit_calendar_rounded, color: AppTheme.primaryTeal),
                            onPressed: _selectRegistrationDate,
                          ),
                        ),
                        onTap: _selectRegistrationDate,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Mobile Phone Number *',
                          prefixIcon: Icon(Icons.phone_android, size: 20),
                          hintText: 'Enter 10-digit phone number',
                        ),
                        validator: (v) => (v == null || v.trim().length < 10) ? 'Enter valid 10-digit phone' : null,
                        onChanged: _onPhoneChanged,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Patient Full Name *',
                          prefixIcon: Icon(Icons.person_outline, size: 20),
                          hintText: 'Enter patient full name',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter patient name' : null,
                        onChanged: _onNameChanged,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isCheckingPatient ? null : _handleCheckPatientPressed,
                          icon: _isCheckingPatient
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.person_search, size: 19),
                          label: Text(
                            _isCheckingPatient ? 'Checking Sheet...' : 'Check the Patient',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF0F766E),
                            side: const BorderSide(color: Color(0xFF0F766E), width: 1.3),
                            backgroundColor: const Color(0xFFF0FDFA),
                            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                      if (_checkStatusMessage != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: _checkStatusSuccess ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: _checkStatusSuccess ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                _checkStatusSuccess ? Icons.check_circle_outline : Icons.info_outline,
                                size: 17,
                                color: _checkStatusSuccess ? const Color(0xFF047857) : const Color(0xFFB45309),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _checkStatusMessage!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _checkStatusSuccess ? const Color(0xFF065F46) : const Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _ageController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Age (Years)',
                                prefixIcon: Icon(Icons.cake_outlined, size: 20),
                                hintText: '35',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _gender,
                              decoration: const InputDecoration(
                                labelText: 'Gender',
                                prefixIcon: Icon(Icons.wc_outlined, size: 20),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'Male', child: Text('Male')),
                                DropdownMenuItem(value: 'Female', child: Text('Female')),
                                DropdownMenuItem(value: 'Other', child: Text('Other')),
                              ],
                              onChanged: (v) => setState(() => _gender = v ?? 'Male'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (!_isRevisit)
                        Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: _manualOpMode ? const Color(0xFFF0FDFA) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _manualOpMode ? AppTheme.primaryTeal : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.edit_note_rounded, size: 18, color: AppTheme.primaryTeal),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Enter OP Number Manually',
                                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)),
                                ),
                              ),
                              Switch.adaptive(
                                value: _manualOpMode,
                                activeTrackColor: AppTheme.primaryTeal,
                                onChanged: (val) {
                                  setState(() {
                                    _manualOpMode = val;
                                    if (val) {
                                      _opAutoFilled = false;
                                    }
                                  });
                                },
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _opController,
                              readOnly: _isRevisit,
                              onChanged: (val) {
                                if (_isRevisit) return;
                                if (_opAutoFilled) {
                                  setState(() => _opAutoFilled = false);
                                }
                                if (!_manualOpMode && val.trim().isNotEmpty) {
                                  setState(() => _manualOpMode = true);
                                }
                              },
                              decoration: InputDecoration(
                                labelText: _isRevisit
                                    ? 'Fixed OP Number (Locked)'
                                    : (_manualOpMode ? 'Manual OP Number' : 'OP / Record Number'),
                                prefixIcon: const Icon(Icons.tag, size: 20),
                                suffixIcon: _isRevisit
                                    ? const Icon(Icons.lock_outline, size: 16, color: Color(0xFF0F766E))
                                    : null,
                                filled: _isRevisit,
                                fillColor: _isRevisit ? const Color(0xFFF1F5F9) : null,
                                hintText: _isRevisit
                                    ? 'Select patient to fill OP'
                                    : (_manualOpMode ? 'Enter custom OP (e.g. OP-101)' : 'Enter OP or leave blank to auto-assign'),
                                helperText: _isRevisit
                                    ? (_opController.text.trim().isNotEmpty
                                        ? 'Fixed OP Number (locked on Revisit)'
                                        : 'Search & select patient to auto-fill fixed OP')
                                    : (_manualOpMode
                                        ? 'Manual OP will be saved & fixed for this patient'
                                        : 'Unlocked — enter OP or leave blank to auto-assign'),
                                helperStyle: const TextStyle(
                                  color: Color(0xFF0F766E),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email (Optional)',
                                prefixIcon: Icon(Icons.email_outlined, size: 20),
                                hintText: 'patient@email.com',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _addressController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Residential Address',
                          prefixIcon: Icon(Icons.location_on_outlined, size: 20),
                          hintText: 'City, Street / Landmark',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Section 2: Clinical Information
              _sectionTitle('2. Medical & Clinical Assessment'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _doctor,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Attending Doctor *',
                          prefixIcon: Icon(Icons.medical_services_outlined, size: 20),
                        ),
                        items: kClinicDoctors.map((d) => DropdownMenuItem(value: d, child: Text(d, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) => setState(() => _doctor = v ?? kClinicDoctors[0]),
                      ),
                      if (_doctor == 'Other (Type Manually)') ...[
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _manualDoctorController,
                          decoration: const InputDecoration(
                            labelText: 'Type Doctor Name Manually *',
                            prefixIcon: Icon(Icons.person_add_alt_outlined, size: 20),
                            hintText: 'e.g. Dr. Jeswin Jose BDS',
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter doctor name' : null,
                        ),
                      ],
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: _medicalHistory,
                        decoration: const InputDecoration(
                          labelText: 'Systemic Medical Condition',
                          prefixIcon: Icon(Icons.favorite_border, size: 20),
                        ),
                        items: _medicalHistoryOptions.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                        onChanged: (v) => setState(() => _medicalHistory = v ?? 'No Significant Medical History'),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _drugAllergiesController,
                        decoration: const InputDecoration(
                          labelText: 'Drug Allergies (e.g. Penicillin, NSAIDs)',
                          prefixIcon: Icon(Icons.warning_amber_rounded, size: 20),
                          hintText: 'Enter allergies (if any)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _chiefComplaintController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Chief Complaint',
                          prefixIcon: Icon(Icons.edit_note_outlined, size: 20),
                          hintText: 'Enter chief complaint (e.g. Toothache, Cavity, Bleeding gums)',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Treatment',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                          ),
                          InkWell(
                            onTap: _openTreatmentPickerModal,
                            child: const Text(
                              'Browse All 58 Treatments →',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.primaryTeal),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            'CONSULTATION',
                            'SCALING',
                            'RCT',
                            'COMPOSITE',
                            'CROWN PFM',
                            'POST & CORE',
                            'NORMAL EXTRACTION',
                            'CLEAR ALIGNERS',
                          ].map((t) {
                            final isSel = _treatmentController.text == t;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                label: Text(t, style: TextStyle(fontSize: 11, fontWeight: isSel ? FontWeight.w700 : FontWeight.w500, color: isSel ? AppTheme.primaryDark : const Color(0xFF334155))),
                                backgroundColor: isSel ? AppTheme.primarySubtle : const Color(0xFFF1F5F9),
                                side: BorderSide(color: isSel ? AppTheme.primaryTeal : const Color(0xFFCBD5E1)),
                                onPressed: () {
                                  setState(() {
                                    _treatmentController.text = t;
                                    _selectedChargeDropdown = t;
                                    if (kTreatmentSuggestedCharges.containsKey(t)) {
                                      _treatmentChargeController.text =
                                          kTreatmentSuggestedCharges[t]!.toStringAsFixed(0);
                                    }
                                  });
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _treatmentController,
                        decoration: InputDecoration(
                          labelText: 'Treatment',
                          prefixIcon: const Icon(Icons.medical_services_outlined, size: 20),
                          hintText: 'Select treatment above or enter treatment',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.list_alt_rounded, color: AppTheme.primaryTeal),
                            tooltip: 'Browse treatments',
                            onPressed: _openTreatmentPickerModal,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Section 3: Billing & Charges
              _sectionTitle('3. Clinical Billing & Charges'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Charge dropdown: only contains treatment names; charge is in another option
                      DropdownButtonFormField<String>(
                        initialValue: _selectedChargeDropdown,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: '🦷 Treatment / Procedure (Charge Dropdown)',
                          prefixIcon: Icon(Icons.medical_services_outlined, size: 20),
                        ),
                        hint: const Text('-- Select Treatment Name --'),
                        items: kDentalTreatments.toSet().map((treatName) {
                          return DropdownMenuItem<String>(
                            value: treatName,
                            child: Text(
                              treatName,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).toList(),
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() {
                            _selectedChargeDropdown = v;
                            _treatmentController.text = v;
                            if (kTreatmentSuggestedCharges.containsKey(v)) {
                              _treatmentChargeController.text =
                                  kTreatmentSuggestedCharges[v]!.toStringAsFixed(0);
                            }
                          });
                        },
                      ),
                      const SizedBox(height: 14),

                      // Consultation Charge
                      TextFormField(
                        controller: _consultationController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '🩺 Consultation Charge (₹)',
                          prefixIcon: Icon(Icons.currency_rupee, size: 20),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _presetChip('Free (₹0)', 0, _consultationController),
                          _presetChip('₹200', 200, _consultationController),
                          _presetChip('₹350 (Std)', 350, _consultationController),
                          _presetChip('₹500 (Spl)', 500, _consultationController),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Treatment Charge
                      TextFormField(
                        controller: _treatmentChargeController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: _treatmentController.text.isNotEmpty
                              ? '🦷 Treatment Charge: ${_treatmentController.text} (₹)'
                              : '🦷 Treatment / Procedure Charge (₹)',
                          prefixIcon: const Icon(Icons.healing_outlined, size: 20),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _presetChip('₹500', 500, _treatmentChargeController),
                          _presetChip('₹1,000', 1000, _treatmentChargeController),
                          _presetChip('₹2,500', 2500, _treatmentChargeController),
                          _presetChip('₹3,000', 3000, _treatmentChargeController),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // X-Ray Charge
                      TextFormField(
                        controller: _xrayController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '🩻 X-Ray Examination Charge (₹)',
                          prefixIcon: Icon(Icons.camera_alt_outlined, size: 20),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _presetChip('No X-Ray (₹0)', 0, _xrayController),
                          _presetChip('RVG Single (₹200)', 200, _xrayController),
                          _presetChip('Bite-wing (₹300)', 300, _xrayController),
                          _presetChip('OPG Panoramic (₹500)', 500, _xrayController),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Pharmacy Charge
                      TextFormField(
                        controller: _pharmacyController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: '💊 Pharmacy / Medicines Charge (₹)',
                          prefixIcon: Icon(Icons.medication_outlined, size: 20),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _presetChip('No Meds (₹0)', 0, _pharmacyController),
                          _presetChip('₹100', 100, _pharmacyController),
                          _presetChip('₹200', 200, _pharmacyController),
                          _presetChip('₹350', 350, _pharmacyController),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Custom Charges Section (Add Manually like Treatment)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Expanded(
                                  child: Text(
                                    '➕ Custom Charges (Add Manually):',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                                ElevatedButton.icon(
                                  onPressed: () => _addCustomChargeRow(),
                                  icon: const Icon(Icons.add, size: 14),
                                  label: const Text('+ Add Charge', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppTheme.primaryTeal,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                    minimumSize: Size.zero,
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                ),
                              ],
                            ),
                            if (_customChargeRows.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Tap "+ Add Charge" to add custom procedures, lab fees, or other charges manually.',
                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontStyle: FontStyle.italic),
                                ),
                              ),
                            ...List.generate(_customChargeRows.length, (idx) {
                              final row = _customChargeRows[idx];
                              return Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: TextFormField(
                                        controller: row['title'],
                                        decoration: InputDecoration(
                                          labelText: 'Charge Description #${idx + 1}',
                                          hintText: 'e.g. Scaling, Lab Fee',
                                          isDense: true,
                                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      flex: 2,
                                      child: TextFormField(
                                        controller: row['amount'],
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Amount (₹)',
                                          isDense: true,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle, color: Colors.redAccent, size: 22),
                                      tooltip: 'Remove',
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      onPressed: () => _removeCustomChargeRow(idx),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Payment Mode
                      DropdownButtonFormField<String>(
                        initialValue: _paymentMode,
                        decoration: const InputDecoration(
                          labelText: 'Payment Mode',
                          prefixIcon: Icon(Icons.payments_outlined, size: 20),
                        ),
                        items: _paymentModes.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
                        onChanged: (v) => setState(() => _paymentMode = v ?? 'Cash'),
                      ),
                      const SizedBox(height: 14),

                      TextFormField(
                        controller: _notesController,
                        decoration: const InputDecoration(
                          labelText: 'Billing Notes / Remarks',
                          prefixIcon: Icon(Icons.note_alt_outlined, size: 20),
                          hintText: 'e.g. Paid in full, Next visit in 5 days',
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Advance Payment & Balance Remaining
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _advancePaymentController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'Advance Payment (₹)',
                                prefixIcon: Icon(Icons.account_balance_wallet_outlined, size: 20),
                                hintText: 'Optional',
                              ),
                              onChanged: (_) => setState(() {}),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Balance Remaining',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    currency.format(_balanceRemaining),
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: _balanceRemaining > 0 ? const Color(0xFFB45309) : AppTheme.primaryTeal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Total Calculation Box
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.primarySubtle, width: 2),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'TOTAL DUE:',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                Text(
                                  currency.format(_totalAmount),
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.primaryTeal,
                                  ),
                                ),
                              ],
                            ),
                            if (_advancePayment > 0 || _balanceRemaining > 0) ...[
                              const Divider(height: 16),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Advance Paid:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155))),
                                  Text(currency.format(_advancePayment), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF0F766E))),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('Balance Remaining:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF92400E))),
                                  Text(currency.format(_balanceRemaining), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFFB45309))),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Action Buttons
              ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitForm,
                icon: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Icon(Icons.check_circle_outline, size: 20),
                label: Text(
                  _isSubmitting
                      ? 'Processing...'
                      : (_isRevisit ? 'Complete Revisit & Generate Invoice' : 'Register Patient & Generate Invoice'),
                ),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: Color(0xFF334155),
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _presetChip(String label, double amount, TextEditingController controller) {
    final curVal = double.tryParse(controller.text);
    final isSelected = curVal != null && curVal == amount && controller.text.trim().isNotEmpty;

    return InkWell(
      onTap: () {
        controller.text = amount.toStringAsFixed(0);
        setState(() {});
      },
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryTeal : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppTheme.primaryDark : const Color(0xFFCBD5E1),
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.primaryTeal.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              const Icon(Icons.check_rounded, size: 13, color: Colors.white),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
