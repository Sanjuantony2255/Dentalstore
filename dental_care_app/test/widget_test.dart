import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dental_care_app/models/patient.dart';
import 'package:dental_care_app/models/appointment.dart';
import 'package:dental_care_app/models/invoice.dart';
import 'package:dental_care_app/services/storage_service.dart';
import 'package:dental_care_app/services/api_service.dart';
import 'package:dental_care_app/constants/treatments.dart';
import 'package:dental_care_app/widgets/invoice_receipt_dialog.dart';
import 'package:dental_care_app/screens/registration_screen.dart';
import 'package:dental_care_app/screens/patients_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('Dental Care App Models & Service Unit Tests', () {
    test('Patient model serialization and deserialization', () {
      final patient = Patient(
        id: 'PAT-TEST-1',
        opNumber: 'OP-999',
        name: 'Test Patient',
        phone: '9845000000',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-10-24',
        medicalHistory: 'None',
        totalVisits: 2,
        totalBilled: 1500.0,
      );

      final json = patient.toJson();
      final fromJson = Patient.fromJson(json);

      expect(fromJson.name, 'Test Patient');
      expect(fromJson.phone, '9845000000');
      expect(fromJson.totalBilled, 1500.0);
    });

    test('Invoice calculation and charge validation', () {
      final invoice = Invoice(
        id: 'INV-TEST-001',
        patientName: 'Test Patient',
        phone: '9845000000',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-10-24',
        consultationCharge: 350.0,
        treatmentCharge: 1000.0,
        treatment: 'SCALING & POLISHING',
        xrayCharge: 200.0,
        pharmacyCharge: 450.0,
        customCharges: [
          CustomChargeItem(title: 'Lab Fee', amount: 500.0),
          CustomChargeItem(title: 'Anesthesia Kit', amount: 200.0),
        ],
        totalAmount: 2700.0,
        paymentMode: 'UPI / Online',
      );

      expect(invoice.totalAmount, 2700.0);
      expect(invoice.treatment, 'SCALING & POLISHING');
      expect(invoice.treatmentCharge, 1000.0);
      expect(invoice.customCharges.length, 2);
      expect(invoice.customCharges[0].title, 'Lab Fee');
      expect(invoice.customCharges[0].amount, 500.0);

      final sum = invoice.consultationCharge +
          invoice.treatmentCharge +
          invoice.xrayCharge +
          invoice.pharmacyCharge +
          invoice.customCharges.fold(0.0, (acc, c) => acc + c.amount);
      expect(sum, 2700.0);

      // Verify InvoiceReceiptDialog.getInvoiceItemRows exactly matches totalAmount
      final rows = InvoiceReceiptDialog.getInvoiceItemRows(invoice);
      final rowsSum = rows.fold<double>(0.0, (s, r) => s + r.amount);
      expect(rowsSum, 2700.0);

      // JSON serialization & deserialization check
      final json = invoice.toJson();
      final fromJson = Invoice.fromJson(json);
      expect(fromJson.treatment, 'SCALING & POLISHING');
      expect(fromJson.treatmentCharge, 1000.0);
      expect(fromJson.customCharges.length, 2);
      expect(fromJson.customCharges[1].title, 'Anesthesia Kit');
      expect(fromJson.customCharges[1].amount, 200.0);
      expect(fromJson.totalAmount, 2700.0);
    });

    test('Invoice breakdown reconciles exactly when extra charges match total amount (Vishnu case)', () {
      final invoice = Invoice(
        id: '2026-11171158',
        patientName: 'Vishnu',
        phone: '8921399906',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '17/11/2026',
        consultationCharge: 0.0,
        treatmentCharge: 450.0, // legacy sheet might have mistakenly calculated 450
        xrayCharge: 200.0,
        pharmacyCharge: 200.0,
        customCharges: [
          CustomChargeItem(title: 'SS', amount: 450.0),
        ],
        totalAmount: 850.0,
        paymentMode: 'Cash',
      );

      final rows = InvoiceReceiptDialog.getInvoiceItemRows(invoice);
      final rowsTotal = rows.fold<double>(0.0, (s, r) => s + r.amount);

      // Rows total must equal net amount 850.0 exactly
      expect(rowsTotal, 850.0);
      // There must be 3 rows: X-Ray (200), Pharmacy (200), SS (450)
      expect(rows.length, 3);
      expect(rows.any((r) => r.treatment.contains('Dental Treatment')), false);
      expect(rows.firstWhere((r) => r.treatment.contains('X-Ray')).amount, 200.0);
      expect(rows.firstWhere((r) => r.treatment.contains('Pharmacy')).amount, 200.0);
      expect(rows.firstWhere((r) => r.treatment == 'SS').amount, 450.0);
    });

    test('Appointment model properties', () {
      final apt = Appointment(
        id: 'APT-TEST-01',
        patientName: 'John Doe',
        phone: '9988776655',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-10-25',
        timeSlot: '11:00 AM',
        reason: 'Tooth extraction review',
      );

      expect(apt.status, 'Upcoming');
      apt.status = 'Completed';
      expect(apt.status, 'Completed');
    });

    test('StorageService initializes clean and manages records', () async {
      final storage = StorageService();
      await storage.initialize();

      expect(storage.patients.isEmpty, true);
      expect(storage.appointments.isEmpty, true);
      expect(storage.invoices.isEmpty, true);
      expect(storage.inventory.isEmpty, true);
    });

    test('Revisit for registered patient preserves the single permanent OP number', () async {
      final storage = StorageService();
      await storage.initialize();

      // 1. Initial Registration
      final patient = Patient(
        id: 'PAT-OP-401',
        opNumber: 'OP-401',
        name: 'Vishnu',
        phone: '8921399906',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS (Doctor)',
        registrationDate: '2026-11-17',
        medicalHistory: 'None',
        totalVisits: 1,
        totalBilled: 850.0,
      );
      await storage.savePatient(patient);

      expect(storage.patients.length, 1);
      expect(storage.patients.first.opNumber, 'OP-401');

      // 2. Revisit with same phone number and slight name variation
      final revisitPatient = Patient(
        id: 'PAT-TEMP-999',
        opNumber: 'OP-DIFF-999', // Even if submitted with different OP
        name: 'Vishnu K',
        phone: '8921399906',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS (Doctor)',
        registrationDate: '2026-11-18',
        medicalHistory: 'None',
        totalVisits: 1,
        totalBilled: 500.0,
        visits: [
          VisitRecord(
            date: '2026-11-18',
            doctor: 'Dr. Jeswin Jose BDS (Doctor)',
            notes: 'Follow-up consultation',
            invoiceId: 'INV-2026-111801',
            amount: 500.0,
          ),
        ],
      );
      await storage.savePatient(revisitPatient);

      // Must NOT create duplicate patient, and must PRESERVE OP-401
      expect(storage.patients.length, 1);
      expect(storage.patients.first.opNumber, 'OP-401');
      expect(storage.patients.first.totalVisits, 2);
    });

    test('Search matching finds records by name, normalized phone, and OP number', () async {
      final storage = StorageService();
      await storage.initialize();

      // Add a test patient record to test search functionality
      final testPatient = Patient(
        id: 'PAT-TEST-001',
        opNumber: 'OP-102',
        name: 'Gokul Test',
        phone: '133564456156',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-10-24',
        medicalHistory: 'None',
        totalVisits: 1,
        totalBilled: 1000.0,
      );
      await storage.savePatient(testPatient);

      final testInvoice = Invoice(
        id: 'INV-20261014-9713',
        patientName: 'Gokul Test',
        phone: '133564456156',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-10-14',
        consultationCharge: 1000.0,
        totalAmount: 1000.0,
        paymentMode: 'Cash',
      );
      await storage.saveInvoice(testInvoice);

      final testApt = Appointment(
        id: 'APT-TEST-001',
        patientName: 'Gokul Test',
        phone: '133564456156',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-10-25',
        timeSlot: '10:00 AM',
        reason: 'General Consultation & Checkup',
      );
      await storage.saveAppointment(testApt);

      // Search by name
      final nameMatches = storage.patients.where(
        (p) => p.name.toLowerCase().contains('gokul'),
      ).toList();
      expect(nameMatches.isNotEmpty, true);
      expect(nameMatches.first.name, 'Gokul Test');

      // Search by normalized phone digits (e.g. searching '133564456156')
      const qDigits = '133564456156';
      final phoneMatches = storage.patients.where(
        (p) => p.phone.replaceAll(RegExp(r'\D'), '').contains(qDigits),
      ).toList();
      expect(phoneMatches.isNotEmpty, true);
      expect(phoneMatches.first.name, 'Gokul Test');

      // Search by OP number
      final opMatches = storage.patients.where(
        (p) => p.opNumber.toLowerCase().contains('op-102'),
      ).toList();
      expect(opMatches.isNotEmpty, true);
      expect(opMatches.first.name, 'Gokul Test');

      // Search invoice by ID
      final invMatches = storage.invoices.where(
        (i) => i.id.toLowerCase().contains('inv-20261014-9713'),
      ).toList();
      expect(invMatches.isNotEmpty, true);

      // Search appointment by procedure
      final aptMatches = storage.appointments.where(
        (a) => a.reason.toLowerCase().contains('consultation'),
      ).toList();
      expect(aptMatches.isNotEmpty, true);
    });

    test('All requested clinic dental treatments are registered', () {
      expect(kDentalTreatments.contains('POST & CORE'), true);
      expect(kDentalTreatments.contains('CROWN METAL'), true);
      expect(kDentalTreatments.contains('CROWN PFM'), true);
      expect(kDentalTreatments.contains('CROWN PFZ'), true);
      expect(kDentalTreatments.contains('EMAX CROWN, VENEER, INLAY'), true);
      expect(kDentalTreatments.contains('SCALING'), true);
      expect(kDentalTreatments.contains('RCT'), true);
      expect(kDentalTreatments.contains('CLEAR ALIGNERS'), true);
      expect(kDentalTreatments.contains('DENTAL IMPLANTS'), true);
      expect(kDentalTreatments.length, greaterThanOrEqualTo(50));
      expect(kTreatmentSuggestedCharges.containsKey('SCALING'), true);
      expect(kTreatmentSuggestedCharges['SCALING'], 1000.0);
      expect(kTreatmentSuggestedCharges.containsKey('RCT'), true);
      expect(kTreatmentSuggestedCharges['RCT'], 2500.0);
    });

    test('Invoice PDF generation produces valid non-empty PDF bytes', () async {
      final invoice = Invoice(
        id: 'INV-TEST-002',
        patientName: 'John Patient',
        phone: '9845012345',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-10-27',
        consultationCharge: 300.0,
        treatmentCharge: 2500.0,
        treatment: 'ROOT CANAL TREATMENT - RCT',
        xrayCharge: 200.0,
        pharmacyCharge: 150.0,
        customCharges: [
          CustomChargeItem(title: 'Crown Preparation', amount: 1500.0),
        ],
        totalAmount: 4650.0,
        paymentMode: 'UPI / Online',
      );

      final pdfBytes = await InvoiceReceiptDialog.generateInvoicePdfBytes(invoice);
      expect(pdfBytes.isNotEmpty, true);
      expect(pdfBytes.length, greaterThan(100));
      expect(String.fromCharCodes(pdfBytes.sublist(0, 4)), '%PDF');
    });

    test('StorageService userRole toggles between Admin and Staff', () async {
      final storage = StorageService();
      expect(storage.userRole, 'staff');
      expect(storage.isAdmin, false);

      await storage.setUserRole('admin');
      expect(storage.userRole, 'admin');
      expect(storage.isAdmin, true);

      await storage.setUserRole('staff');
      expect(storage.userRole, 'staff');
      expect(storage.isAdmin, false);
    });

    test('savePatient preserves explicit OP number without inventing OP-PAT- IDs', () async {
      final storage = StorageService();
      await storage.savePatient(Patient(
        id: 'PAT-OP-501',
        opNumber: '',
        name: 'Asha Nair',
        phone: '9876501234',
        gender: 'Female',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-11-20',
      ));

      final blankSaved = storage.patients.firstWhere((p) => p.name == 'Asha Nair');
      expect(blankSaved.opNumber, '');

      await storage.savePatient(Patient(
        id: 'PAT-OP-501',
        opNumber: 'OP-501',
        name: 'Asha Nair',
        phone: '9876501234',
        gender: 'Female',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-11-21',
      ));

      final saved = storage.patients.firstWhere((p) => p.name == 'Asha Nair');
      expect(saved.opNumber, 'OP-501');

      // Subsequent revisit with blank or changed OP keeps established permanent OP
      await storage.savePatient(Patient(
        id: 'PAT-OP-501',
        opNumber: '',
        name: 'Asha Nair',
        phone: '9876501234',
        gender: 'Female',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-11-22',
      ));
      final updated = storage.patients.firstWhere((p) => p.name == 'Asha Nair');
      expect(updated.opNumber, 'OP-501');
    });

    test('samePatientIdentity distinguishes different names sharing one phone number', () {
      final spouseA = Patient(
        id: 'PAT-OP-701',
        opNumber: 'OP-701',
        name: 'Rahul Menon',
        phone: '+91 9847001122',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-11-01',
      );
      expect(ApiService.samePatientIdentity(spouseA, name: 'Rahul Menon', phone: '9847001122'), true);
      expect(ApiService.samePatientIdentity(spouseA, name: 'Meera Menon', phone: '9847001122'), false);
      expect(ApiService.samePatientIdentity(spouseA, opNumber: 'op-701'), true);
    });

    test('InvoiceReceiptDialog adds discount adjustment when fixed charges exceed totalAmount', () {
      final invWithTreatment = Invoice(
        id: 'INV-DISC-1',
        patientName: 'Test Discount',
        phone: '9999900000',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-11-25',
        consultationCharge: 300.0,
        treatmentCharge: 1000.0,
        treatment: 'SCALING',
        xrayCharge: 200.0,
        pharmacyCharge: 0.0,
        totalAmount: 1300.0,
        paymentMode: 'Cash',
      );
      final adjRows = InvoiceReceiptDialog.getInvoiceItemRows(invWithTreatment);
      expect(adjRows.fold<double>(0.0, (s, r) => s + r.amount), 1300.0);

      final invFixedOnly = Invoice(
        id: 'INV-DISC-2',
        patientName: 'Test Discount Fixed',
        phone: '9999900001',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-11-25',
        consultationCharge: 300.0,
        treatmentCharge: 0.0,
        treatment: 'CONSULTATION',
        xrayCharge: 200.0,
        customCharges: [CustomChargeItem(title: 'CROWN', amount: 1000.0)],
        totalAmount: 1300.0,
        paymentMode: 'Cash',
      );
      final rows = InvoiceReceiptDialog.getInvoiceItemRows(invFixedOnly);
      final sum = rows.fold<double>(0.0, (s, r) => s + r.amount);
      expect(sum, 1300.0);
      expect(rows.any((r) => r.treatment == 'Discount / Adjustment' && r.amount == -200.0), true);
    });

    testWidgets('RegistrationScreen renders Check the Patient button and auto-fills OP/Age/Address on phone/name entry', (WidgetTester tester) async {
      final storage = StorageService();
      await tester.runAsync(() async {
        await storage.savePatient(Patient(
          id: 'PAT-OP-888',
          opNumber: 'OP-888',
          name: 'Sreelakshmi K',
          phone: '9447008899',
          age: 29,
          address: 'Kottayam, Kerala',
          gender: 'Female',
          doctor: 'Dr. Jeswin Jose BDS',
          registrationDate: '2026-11-10',
        ));
      });

      await tester.pumpWidget(MaterialApp(
        home: RegistrationScreen(storage: storage),
      ));
      await tester.pump();

      expect(find.text('Check the Patient'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Mobile Phone Number *'), '9447008899');
      await tester.enterText(find.widgetWithText(TextFormField, 'Patient Full Name *'), 'Sreelakshmi K');
      await tester.pump();

      expect(find.text('OP-888'), findsWidgets);

      // Tapping Check the Patient without a matching 10-digit phone or name shows validation prompt locally
      await tester.enterText(find.widgetWithText(TextFormField, 'Mobile Phone Number *'), '123');
      await tester.pump();
      final checkBtn = find.text('Check the Patient');
      await tester.ensureVisible(checkBtn);
      await tester.tap(checkBtn);
      await tester.pump();

      expect(find.textContaining('Please enter Full Name and a 10-digit Phone Number'), findsOneWidget);
    });

    test('matchesOpQuery supports exact, partial, and dash-insensitive OP searches', () {
      expect(ApiService.matchesOpQuery('OP-2612-401', 'OP-2612-401'), true);
      expect(ApiService.matchesOpQuery('OP-2612-401', 'op2612401'), true);
      expect(ApiService.matchesOpQuery('OP-2612-401', '401'), true);
      expect(ApiService.matchesOpQuery('OP-2612-401', '999'), false);
    });

    test('saveInvoice backfills blank patient OP number while keeping existing fixed OP', () async {
      final storage = StorageService();
      await storage.savePatient(Patient(
        id: 'PAT-NO-OP',
        opNumber: '',
        name: 'Kavya Menon',
        phone: '9895112233',
        gender: 'Female',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-12-01',
      ));

      await storage.saveInvoice(Invoice(
        id: 'INV-2026-9901',
        patientName: 'Kavya Menon',
        phone: '9895112233',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-12-01',
        opNumber: 'OP-2612-7777',
        totalAmount: 500.0,
        paymentMode: 'Cash',
      ));

      final kavya = storage.patients.firstWhere((p) => p.name == 'Kavya Menon');
      expect(kavya.opNumber, 'OP-2612-7777');
    });

    test('updatePatientAndInvoiceOp updates OP number and samePatientIdentity supports dash-insensitive OP', () async {
      final storage = StorageService();
      await storage.savePatient(Patient(
        id: 'PAT-SYNC-1',
        opNumber: 'OP-LOCAL-1',
        name: 'Deepak V',
        phone: '9847112233',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-12-02',
      ));
      await storage.saveInvoice(Invoice(
        id: 'INV-SYNC-1',
        patientName: 'Deepak V',
        phone: '9847112233',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-12-02',
        opNumber: 'OP-LOCAL-1',
        totalAmount: 400.0,
        paymentMode: 'Cash',
      ));

      await storage.updatePatientAndInvoiceOp('PAT-SYNC-1', 'INV-SYNC-1', 'OP-2612-9001');
      final pat = storage.patients.firstWhere((p) => p.id == 'PAT-SYNC-1');
      final inv = storage.invoices.firstWhere((i) => i.id == 'INV-SYNC-1');
      expect(pat.opNumber, 'OP-2612-9001');
      expect(inv.opNumber, 'OP-2612-9001');
      expect(ApiService.samePatientIdentity(pat, opNumber: 'op26129001'), true);
    });

    test('parsePatientsImportText parses CSV and JSON rows with manual or blank OP', () {
      const csvInput =
          'OP Number,Full Name,Phone,Address,Age,Gender,Doctor\n'
          'OP-M-101,Neha Raj,9847123456,"Thrissur, Kerala",28,Female,Dr. Jeswin Jose BDS\n'
          ',Arjun K,9847654321,Kochi,35,Male,Dr. Jeswin Jose BDS';
      final csvParsed = ApiService.parsePatientsImportText(csvInput);
      expect(csvParsed.length, 2);
      expect(csvParsed[0]['opNumber'], 'OP-M-101');
      expect(csvParsed[0]['fullName'], 'Neha Raj');
      expect(csvParsed[0]['age'], '28');
      expect(csvParsed[1]['opNumber'], '');
      expect(csvParsed[1]['fullName'], 'Arjun K');

      const jsonInput = '[{"op":"OP-J-5","name":"Meera","phone":"9995001122","age":31}]';
      final jsonParsed = ApiService.parsePatientsImportText(jsonInput);
      expect(jsonParsed.length, 1);
      expect(jsonParsed[0]['opNumber'], 'OP-J-5');
      expect(jsonParsed[0]['fullName'], 'Meera');
    });

    test('clearAllDataLocally removes all patients, invoices, and appointments', () async {
      final storage = StorageService();
      await storage.savePatient(Patient(
        id: 'PAT-DEL-1',
        opNumber: 'OP-DEL-1',
        name: 'Delete Test',
        phone: '9800000001',
        gender: 'Male',
        doctor: 'Dr. Jeswin Jose BDS',
        registrationDate: '2026-12-02',
      ));
      expect(storage.patients.isNotEmpty, true);

      await storage.clearAllDataLocally();
      expect(storage.patients.isEmpty, true);
      expect(storage.invoices.isEmpty, true);
      expect(storage.appointments.isEmpty, true);
    });

    testWidgets('RegistrationScreen shows Enter OP Number Manually switch for new patient', (WidgetTester tester) async {
      final storage = StorageService();
      await tester.pumpWidget(MaterialApp(
        home: RegistrationScreen(storage: storage),
      ));
      await tester.pump();

      expect(find.text('Enter OP Number Manually'), findsOneWidget);

      // Registration page: OP Number must NOT be locked (readOnly == false)
      final opFieldNew = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'OP / Record Number'),
          matching: find.byType(TextField),
        ),
      );
      expect(opFieldNew.readOnly, false);

      // Revisit page: OP Number MUST be locked (readOnly == true)
      await tester.tap(find.text('🔄 Revisit Consultation'));
      await tester.pump();

      final opFieldRevisit = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Fixed OP Number (Locked)'),
          matching: find.byType(TextField),
        ),
      );
      expect(opFieldRevisit.readOnly, true);

      // Switching back to New Patient unlocks OP Number again
      await tester.tap(find.text('✨ New Patient'));
      await tester.pump();

      final opFieldUnlockedAgain = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'OP / Record Number'),
          matching: find.byType(TextField),
        ),
      );
      expect(opFieldUnlockedAgain.readOnly, false);
    });

    test('Invoice model serializes advancePayment and balanceRemaining and renders in HTML/PDF', () async {
      final inv = Invoice(
        id: 'INV-ADV-01',
        patientName: 'Ananya S',
        phone: '9847005566',
        doctor: 'Dr. Jeswin Jose BDS',
        date: '2026-12-04',
        treatment: 'RCT',
        treatmentCharge: 2500.0,
        consultationCharge: 500.0,
        totalAmount: 3000.0,
        advancePayment: 1200.0,
        balanceRemaining: 1800.0,
        paymentMode: 'UPI / Online',
      );
      final roundTrip = Invoice.fromJson(inv.toJson());
      expect(roundTrip.advancePayment, 1200.0);
      expect(roundTrip.balanceRemaining, 1800.0);

      final html = InvoiceReceiptDialog.generatePrintableHtml(roundTrip);
      expect(html.contains('Advance Paid Rs:'), true);
      expect(html.contains('1200.00'), true);
      expect(html.contains('Balance Remaining Rs:'), true);
      expect(html.contains('1800.00'), true);

      final pdfBytes = await InvoiceReceiptDialog.generateInvoicePdfBytes(roundTrip);
      expect(pdfBytes.isNotEmpty, true);
    });

    testWidgets('RegistrationScreen calculates Balance Remaining from Advance Payment in Registration and Revisit modes', (WidgetTester tester) async {
      final storage = StorageService();
      await tester.pumpWidget(MaterialApp(
        home: RegistrationScreen(storage: storage),
      ));
      await tester.pump();

      await tester.enterText(find.widgetWithText(TextFormField, '🩺 Consultation Charge (₹)'), '500');
      await tester.enterText(find.widgetWithText(TextFormField, '🦷 Treatment / Procedure Charge (₹)'), '2000');
      await tester.enterText(find.widgetWithText(TextFormField, 'Advance Payment (₹)'), '1000');
      await tester.pump();

      expect(find.textContaining('1,500.00'), findsWidgets);

      // Switch to Revisit mode and confirm Advance Payment & Balance Remaining remain available
      final revisitTab = find.text('🔄 Revisit Consultation');
      await tester.ensureVisible(revisitTab);
      await tester.tap(revisitTab);
      await tester.pump();
      expect(find.widgetWithText(TextFormField, 'Advance Payment (₹)'), findsOneWidget);
      expect(find.text('Balance Remaining'), findsOneWidget);
    });

    testWidgets('PatientsScreen hides billed amount on patient card and shows correct invoice per patient', (WidgetTester tester) async {
      final storage = StorageService();
      await tester.runAsync(() async {
        await storage.clearAllDataLocally();
        await storage.savePatient(Patient(
          id: 'PAT-OP-A',
          opNumber: 'OP-A',
          name: 'Kiran Raj',
          phone: '9847000011',
          gender: 'Male',
          doctor: 'Dr. Jeswin Jose BDS',
          registrationDate: '2026-12-03',
          totalVisits: 1,
          totalBilled: 1500.0,
          visits: [
            VisitRecord(
              date: '2026-12-03',
              doctor: 'Dr. Jeswin Jose BDS',
              notes: 'SCALING',
              invoiceId: 'INV-20261203-1111',
              amount: 1500.0,
            ),
          ],
        ));
        await storage.savePatient(Patient(
          id: 'PAT-OP-B',
          opNumber: 'OP-B',
          name: 'Meera Raj',
          phone: '9847000011',
          gender: 'Female',
          doctor: 'Dr. Jeswin Jose BDS',
          registrationDate: '2026-12-04',
          totalVisits: 1,
          totalBilled: 350.0,
          visits: [
            VisitRecord(
              date: '2026-12-04',
              doctor: 'Dr. Jeswin Jose BDS',
              notes: 'CONSULTATION',
              invoiceId: 'INV-20261204-2222',
              amount: 350.0,
            ),
          ],
        ));
        await storage.saveInvoice(Invoice(
          id: 'INV-20261203-1111',
          patientName: 'Kiran Raj',
          phone: '9847000011',
          opNumber: 'OP-A',
          doctor: 'Dr. Jeswin Jose BDS',
          date: '2026-12-03',
          treatment: 'SCALING',
          treatmentCharge: 1500.0,
          totalAmount: 1500.0,
          paymentMode: 'Cash',
        ));
        await storage.saveInvoice(Invoice(
          id: 'INV-20261204-2222',
          patientName: 'Meera Raj',
          phone: '9847000011',
          opNumber: 'OP-B',
          doctor: 'Dr. Jeswin Jose BDS',
          date: '2026-12-04',
          consultationCharge: 350.0,
          totalAmount: 350.0,
          paymentMode: 'Cash',
        ));
      });

      await tester.pumpWidget(MaterialApp(
        home: PatientsScreen(storage: storage),
      ));
      await tester.pump();

      // Patient card must NOT show "Billed:" amount
      expect(find.textContaining('Billed:'), findsNothing);
      // Both patients should show single "Show Invoice" button (not cross-linked)
      expect(find.text('Show Invoice'), findsNWidgets(2));

      // Tapping Show Invoice on Meera Raj (first in list) opens INV-20261204-2222 with 350.00
      await tester.tap(find.text('Show Invoice').first);
      await tester.pumpAndSettle();
      expect(find.text('20261204-2222'), findsOneWidget);
      expect(find.text('350.00'), findsWidgets);
    });
  });
}
