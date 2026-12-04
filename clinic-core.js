/**
 * Manjaly Multi Speciality Dental Care
 * Shared Cloud Sync, Offline Storage & Invoice Engine (Mirrors Flutter App)
 */
(function (global) {
    'use strict';

    const SCRIPT_URL = 'https://script.google.com/macros/s/AKfycbyC1zFwfNFa8w-wLJGdEE9ladkNL2rZk-gIfx68CX76upxyQrI1Lar8Tb6BGEvLX4q0/exec';
    const SPREADSHEET_ID = '1MuzymftW2wzDV5C-ljLKXHo_NyqK6Xxp-PlI7pqbhls';
    const PATIENTS_CSV_URL = `https://docs.google.com/spreadsheets/d/${SPREADSHEET_ID}/gviz/tq?tqx=out:csv&sheet=Patients`;
    const APPOINTMENTS_CSV_URL = `https://docs.google.com/spreadsheets/d/${SPREADSHEET_ID}/gviz/tq?tqx=out:csv&sheet=Appointments`;
    const INVOICES_CSV_URL = `https://docs.google.com/spreadsheets/d/${SPREADSHEET_ID}/gviz/tq?tqx=out:csv&sheet=Invoices`;

    const STORAGE_KEYS = {
        patients: 'dental_cached_patients',
        invoices: 'dental_cached_invoices',
        appointments: 'dental_cached_appointments',
        pendingSync: 'dental_pending_sync'
    };

    const CLINIC_TREATMENTS = [
        'SELECT ANY OPTION / OTHER',
        'GENERAL CONSULTATION / CHECKUP',
        'POST & CORE', 'CROWN METAL', 'CROWN PFM', 'CROWN PFZ', 'EMAX CROWN, VENEER, INLAY',
        'CROWN REMOVAL', 'ACRYLIC PARTIAL DENTURE', 'FLEXIBLE PARTIAL DENTURE', 'COMPLETE DENTURE',
        'FLEXIBLE', 'BPS', 'SS CROWNS', 'SCALING', 'GINGIVECTOMY', 'SUBGINGIVAL SCALING/ CURETTAGE',
        'GRAFT', 'DEPIGMENTATION', 'PERIODONTAL FLAP', 'SPLINTING', 'LASER', 'PULPOTOMY/ PULPECTOMY',
        'PIT & FISSURE SEALANTS', 'FLUORIDE APPPLICATIONS', 'SPACE MAINTAINERS', 'PREFORMED ZIRCONIA',
        'BLEACHING', 'DENTAL IMPLANTS', 'REGISTRATION', 'CONSULTATION', 'SPECIALIST CONSULTATION',
        'DENTAL RADIOGRAPHS', 'GLASS IONOMER', 'AMALGAM', 'COMPOSITE', 'RCT', 'RE RCT',
        'MICROSCOPE RCT', 'APICECTOMY', 'MTA', 'DECIDUOUS TOOTH EXTRACTION', 'NORMAL EXTRACTION',
        'DIFFICULT EXTRACTION', '3RD MOLAR', 'CANINE IMPACTION', 'INCISION AND DRAINAGE',
        'VESTIBULOPLASTY', 'ALVEOLOPLASTY', 'OPERCULECTOMY', 'FIXED ORTHODONTICS PREADJUSTED',
        'FIXED ORTHODONTICS PREADJUSTED- TOOTH COLORED', 'FIXED- SELF LIGATING',
        'HAWLEYS APPLIANCE- ACTIVE', 'RETENTION APPLIANCE- PASSIVE', 'FIXED LINGUAL RETAINERS',
        'VACCUFORM RETAINERS-', 'ORAL SCREEN', 'MYO FUNCTIONAL FIXED', 'MYOFUNCTIONAL REMOVABLE',
        'CLEAR ALIGNERS'
    ];

    const TREATMENT_SUGGESTED_FEES = {
        'POST & CORE': 1500,
        'CROWN METAL': 1500,
        'CROWN PFM': 3000,
        'CROWN PFZ': 5500,
        'EMAX CROWN, VENEER, INLAY': 7500,
        'CROWN REMOVAL': 500,
        'ACRYLIC PARTIAL DENTURE': 2000,
        'FLEXIBLE PARTIAL DENTURE': 7000,
        'COMPLETE DENTURE': 15000,
        'FLEXIBLE': 7500,
        'BPS': 25000,
        'SS CROWNS': 1800,
        'SCALING': 1000,
        'GINGIVECTOMY': 1500,
        'SUBGINGIVAL SCALING/ CURETTAGE': 1500,
        'GRAFT': 5000,
        'DEPIGMENTATION': 3000,
        'PERIODONTAL FLAP': 4000,
        'SPLINTING': 1500,
        'LASER': 2000,
        'PULPOTOMY/ PULPECTOMY': 1500,
        'PIT & FISSURE SEALANTS': 600,
        'FLUORIDE APPPLICATIONS': 800,
        'SPACE MAINTAINERS': 2500,
        'PREFORMED ZIRCONIA': 3500,
        'BLEACHING': 5000,
        'DENTAL IMPLANTS': 25000,
        'REGISTRATION': 100,
        'CONSULTATION': 300,
        'SPECIALIST CONSULTATION': 500,
        'DENTAL RADIOGRAPHS': 250,
        'GLASS IONOMER': 600,
        'AMALGAM': 600,
        'COMPOSITE': 800,
        'RCT': 2500,
        'RE RCT': 3500,
        'MICROSCOPE RCT': 4500,
        'APICECTOMY': 3500,
        'MTA': 1200,
        'DECIDUOUS TOOTH EXTRACTION': 300,
        'NORMAL EXTRACTION': 500,
        'DIFFICULT EXTRACTION': 1500,
        '3RD MOLAR': 3500,
        'CANINE IMPACTION': 4000,
        'INCISION AND DRAINAGE': 800,
        'VESTIBULOPLASTY': 3000,
        'ALVEOLOPLASTY': 2000,
        'OPERCULECTOMY': 1000,
        'FIXED ORTHODONTICS PREADJUSTED': 25000,
        'FIXED ORTHODONTICS PREADJUSTED- TOOTH COLORED': 30000,
        'FIXED- SELF LIGATING': 40000,
        'HAWLEYS APPLIANCE- ACTIVE': 3500,
        'RETENTION APPLIANCE- PASSIVE': 2500,
        'FIXED LINGUAL RETAINERS': 3000,
        'VACCUFORM RETAINERS-': 2500,
        'ORAL SCREEN': 2000,
        'MYO FUNCTIONAL FIXED': 8000,
        'MYOFUNCTIONAL REMOVABLE': 6000,
        'CLEAR ALIGNERS': 35000
    };

    // --- Basic Helpers ---
    function escapeHtml(text) {
        if (text === null || text === undefined) return '';
        const map = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;' };
        return String(text).replace(/[&<>"']/g, m => map[m]);
    }

    function digitsOnly(str) {
        return (str || '').toString().replace(/\D/g, '');
    }

    function last10Digits(str) {
        const d = digitsOnly(str);
        return d.length >= 10 ? d.slice(-10) : d;
    }

    function parseNum(val) {
        if (val === null || val === undefined || val === '') return 0;
        if (typeof val === 'number') return isFinite(val) ? val : 0;
        const cleaned = String(val).replace(/[^0-9.\-]/g, '');
        const n = parseFloat(cleaned);
        return isFinite(n) ? n : 0;
    }

    function roundMoney(val) {
        const n = parseNum(val);
        return Math.round((n + Number.EPSILON) * 100) / 100;
    }

    function cleanDoctor(name) {
        if (!name) return '';
        const t = String(name).trim();
        if (t.toLowerCase().includes('consulting specialist')) return '';
        return t;
    }

    function cleanBillNo(id) {
        if (!id) return '1';
        const s = String(id).trim().replace(/^INV-/i, '');
        return s || String(id).trim();
    }

    function cleanInvKey(id) {
        return String(id || '').trim().toLowerCase().replace(/^inv-/i, '');
    }

    function localDateYmd(dateObj) {
        const d = dateObj instanceof Date ? dateObj : new Date();
        const y = d.getFullYear();
        const m = String(d.getMonth() + 1).padStart(2, '0');
        const day = String(d.getDate()).padStart(2, '0');
        return `${y}-${m}-${day}`;
    }

    function localTimestampStr(dateObj) {
        const d = dateObj instanceof Date ? dateObj : new Date();
        const pad = n => String(n).padStart(2, '0');
        return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`;
    }

    function normalizeYmd(val) {
        if (!val) return '';
        const s = String(val).trim();
        if (!s) return '';
        // YYYY-MM-DD at start
        let m = s.match(/^(\d{4})[-/](\d{1,2})[-/](\d{1,2})/);
        if (m) {
            return `${m[1]}-${m[2].padStart(2, '0')}-${m[3].padStart(2, '0')}`;
        }
        // DD/MM/YYYY or DD-MM-YYYY
        m = s.match(/^(\d{1,2})[-/](\d{1,2})[-/](\d{4})/);
        if (m) {
            return `${m[3]}-${m[2].padStart(2, '0')}-${m[1].padStart(2, '0')}`;
        }
        const parsed = new Date(s);
        if (!isNaN(parsed.getTime())) {
            return localDateYmd(parsed);
        }
        return '';
    }

    function formatDisplayDate(d) {
        if (!d) {
            const now = new Date();
            return `${String(now.getDate()).padStart(2, '0')}/${String(now.getMonth() + 1).padStart(2, '0')}/${now.getFullYear()}`;
        }
        const ymd = normalizeYmd(d);
        if (ymd) {
            const p = ymd.split('-');
            if (p.length === 3) return `${p[2]}/${p[1]}/${p[0]}`;
        }
        return String(d).trim();
    }

    function extractAgeFromDob(dobVal, ageVal) {
        const numAge = parseInt(ageVal, 10);
        if (!isNaN(numAge) && numAge >= 1 && numAge <= 125) return String(numAge);
        const s = String(dobVal || '').trim();
        if (!s) return '';
        const yrsMatch = s.match(/^(\d{1,3})\s*(?:yrs?|years?)?$/i);
        if (yrsMatch) {
            const n = parseInt(yrsMatch[1], 10);
            if (n >= 1 && n <= 125) return String(n);
        }
        const ymd = normalizeYmd(s);
        if (ymd) {
            const parts = ymd.split('-');
            const birth = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10));
            const today = new Date();
            let age = today.getFullYear() - birth.getFullYear();
            const m = today.getMonth() - birth.getMonth();
            if (m < 0 || (m === 0 && today.getDate() < birth.getDate())) age--;
            if (age >= 1 && age <= 125) return String(age);
        }
        return '';
    }

    function isDummyPatient(name, phone, id) {
        const n = String(name || '').trim().toLowerCase();
        const p = String(phone || '').trim();
        const i = String(id || '').trim();
        if (!n && !p) return true;
        return n === 'test patient' || n === 'rajesh kumar' || n === 'ramesh kumar' ||
            p === '9845012345' || p === '9876543210' || p === '9998887776' ||
            p === '133564456156' || i === 'PAT-133564456156' || i === 'PAT-1001' || i === 'PAT-9876543210';
    }

    function isDummyInvoice(id, name, phone) {
        const n = String(name || '').trim().toLowerCase();
        const p = String(phone || '').trim();
        const i = String(id || '').trim();
        if (!n && !p) return true;
        return n === 'test patient' || n === 'rajesh kumar' || n === 'ramesh kumar' ||
            i === 'INV-2026-001' || i === 'INV-20261013-3604' || i === 'INV-20261013-3503' ||
            i === 'INV-20261013-2386' || i === 'INV-20261014-9713' || i.includes('DUMMY');
    }

    function isDummyAppointment(id, name, phone) {
        const n = String(name || '').trim().toLowerCase();
        const p = String(phone || '').trim();
        const i = String(id || '').trim();
        if (!n && !p) return true;
        return n === 'test patient' || n === 'rajesh kumar' || n === 'ramesh kumar' ||
            p === '9845012345' || p === '9876543210' || p === '9998887776' ||
            i.includes('20261024-00') || i === 'APT-20261014-4821' || i === 'APT-20261013-2755' || i.includes('DUMMY');
    }

    function parseCustomCharges(raw) {
        if (Array.isArray(raw)) {
            return raw.map(c => ({
                title: String(c.title || c.name || c.description || 'Extra Charge').trim(),
                amount: parseNum(c.amount)
            })).filter(c => c.title || c.amount > 0);
        }
        if (typeof raw === 'string' && raw.trim().startsWith('[')) {
            try {
                const dec = JSON.parse(raw.trim());
                if (Array.isArray(dec)) return parseCustomCharges(dec);
            } catch (_) {}
        }
        return [];
    }

    // --- CSV Helpers ---
    function parseCsv(csvText) {
        const rows = [];
        const text = String(csvText || '');
        let row = [];
        let cell = '';
        let inQuotes = false;

        for (let i = 0; i < text.length; i++) {
            const ch = text[i];
            if (inQuotes) {
                if (ch === '"') {
                    if (i + 1 < text.length && text[i + 1] === '"') {
                        cell += '"';
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    cell += ch;
                }
            } else if (ch === '"') {
                inQuotes = true;
            } else if (ch === ',') {
                row.push(cell.trim());
                cell = '';
            } else if (ch === '\r' || ch === '\n') {
                if (ch === '\r' && i + 1 < text.length && text[i + 1] === '\n') i++;
                row.push(cell.trim());
                if (row.some(c => c !== '')) rows.push(row);
                row = [];
                cell = '';
            } else {
                cell += ch;
            }
        }
        if (cell.length > 0 || row.length > 0) {
            row.push(cell.trim());
            if (row.some(c => c !== '')) rows.push(row);
        }
        return rows;
    }

    function findCol(headers, patterns, fallback = -1, excludes = []) {
        const normHeaders = headers.map(h => String(h || '').toLowerCase().trim());
        const normExcludes = excludes.map(ex => ex.toLowerCase());
        for (const p of patterns) {
            const pat = p.toLowerCase();
            for (let i = 0; i < normHeaders.length; i++) {
                const h = normHeaders[i];
                if (!h || normExcludes.some(ex => h.includes(ex))) continue;
                if (pat === 'id' || pat === 'op') {
                    if (h === pat || h.startsWith(pat + ' ') || h.endsWith(' ' + pat) || h.includes(' ' + pat + ' ')) return i;
                } else if (h.includes(pat)) {
                    return i;
                }
            }
        }
        return fallback;
    }

    function safeCell(row, idx) {
        return (idx >= 0 && idx < row.length) ? String(row[idx] || '').trim() : '';
    }

    // --- Local Storage Layer ---
    function readJsonStorage(key, fallback) {
        try {
            const raw = localStorage.getItem(key);
            if (!raw) return fallback;
            const parsed = JSON.parse(raw);
            return parsed !== null && parsed !== undefined ? parsed : fallback;
        } catch (_) {
            return fallback;
        }
    }

    function writeJsonStorage(key, value) {
        try {
            localStorage.setItem(key, JSON.stringify(value));
        } catch (_) {}
    }

    function normalizeOpKey(op) {
        return String(op || '').trim().toLowerCase().replace(/[^a-z0-9]/g, '');
    }

    function samePatientIdentity(a, b) {
        if (!a || !b) return false;
        const aOp = String(a.opNumber || '').trim().toLowerCase();
        const bOp = String(b.opNumber || '').trim().toLowerCase();
        if (aOp && bOp) {
            if (aOp === bOp) return true;
            const aKey = normalizeOpKey(aOp);
            const bKey = normalizeOpKey(bOp);
            if (aKey.length >= 2 && aKey === bKey) return true;
            // Distinct non-empty OP numbers identify distinct patients even if sharing a phone.
            return false;
        }

        const a10 = last10Digits(a.phone);
        const b10 = last10Digits(b.phone);
        const aName = String(a.fullName || a.patientName || a.name || '').trim().toLowerCase().replace(/\s+/g, ' ');
        const bName = String(b.fullName || b.patientName || b.name || '').trim().toLowerCase().replace(/\s+/g, ' ');

        if (a10 && b10 && a10 === b10) {
            if (!aName || !bName || aName === bName || aName.includes(bName) || bName.includes(aName)) {
                return true;
            }
        }
        return false;
    }

    let _autoInvSeq = 1;
    function isPlaceholderInvKey(k) {
        return !k || k === 'sheet' || k === 'inv-sheet';
    }

    function normalizeInvoiceRecord(inv, fallbackPatient) {
        if (!inv) return null;
        const p = fallbackPatient || {};
        const customCharges = parseCustomCharges(inv.customCharges);
        const customSum = roundMoney(customCharges.reduce((s, c) => s + Math.max(0, parseNum(c.amount)), 0));
        const consult = roundMoney(Math.max(0, parseNum(inv.consultationCharge)));
        const xray = roundMoney(Math.max(0, parseNum(inv.xrayCharge)));
        const pharm = roundMoney(Math.max(0, parseNum(inv.pharmacyCharge)));
        let tCharge = roundMoney(Math.max(0, parseNum(inv.treatmentCharge)));
        const otherSum = roundMoney(consult + xray + pharm + customSum);
        const rawTotal = roundMoney(Math.max(0, parseNum(inv.totalAmount)));
        const total = rawTotal > 0 ? rawTotal : roundMoney(otherSum + tCharge);

        if (otherSum >= total) {
            tCharge = 0;
        } else {
            tCharge = roundMoney(total - otherSum);
        }

        const advancePayment = roundMoney(Math.max(0, parseNum(inv.advancePayment ?? inv.advancePaid ?? inv.advance)));
        const rawBal = inv.balanceRemaining ?? inv.balanceDue ?? inv.balance;
        const balanceRemaining = (rawBal !== undefined && rawBal !== null && rawBal !== '')
            ? roundMoney(Math.max(0, parseNum(rawBal)))
            : (advancePayment > 0 ? roundMoney(Math.max(0, total - advancePayment)) : 0);

        const nos = Math.max(1, parseInt(inv.treatmentNos || inv.nos, 10) || 1);
        const rate = roundMoney(parseNum(inv.treatmentRate || inv.rate) || (nos > 0 && tCharge > 0 ? tCharge / nos : tCharge));
        const rawDate = inv.date || inv.timestamp || p.latestVisit || localDateYmd();
        const dateYmd = normalizeYmd(rawDate) || String(rawDate).split(' ')[0];
        const doc = cleanDoctor(inv.doctorConsulted || inv.doctor || p.doctorConsulted || p.doctor) || 'Dr. Jeswin Jose BDS';
        const rawInvId = String(inv.invoiceNo || inv.id || '').trim();
        const resolvedInvId = rawInvId || (`INV-${(dateYmd || localDateYmd()).replace(/-/g, '')}-${String(_autoInvSeq++).padStart(4, '0')}`);

        return {
            invoiceNo: resolvedInvId,
            id: resolvedInvId,
            opNumber: String(inv.opNumber || p.opNumber || '').trim(),
            timestamp: String(inv.timestamp || dateYmd || ''),
            date: dateYmd,
            fullName: String(inv.fullName || inv.patientName || inv.name || p.fullName || p.name || '').trim(),
            patientName: String(inv.patientName || inv.fullName || inv.name || p.fullName || p.name || '').trim(),
            phone: String(inv.phone || p.phone || '').trim(),
            address: String(inv.address || inv.email || p.address || p.email || '').trim(),
            email: String(inv.email || inv.address || p.email || p.address || '').trim(),
            dob: String(inv.dob || p.dob || ''),
            age: String(inv.age || p.age || ''),
            doctorConsulted: doc,
            doctor: doc,
            treatment: String(inv.treatment || inv.notes || inv.diseaseHistory || (tCharge > 0 ? p.diseaseHistory : '') || '').trim(),
            treatmentCharge: tCharge,
            treatmentNos: nos,
            treatmentRate: rate,
            consultationCharge: consult,
            xrayCharge: xray,
            pharmacyCharge: pharm,
            customCharges: customCharges,
            totalAmount: total,
            advancePayment: advancePayment,
            balanceRemaining: balanceRemaining,
            paymentMode: String(inv.paymentMode || 'Cash').trim() || 'Cash',
            notes: String(inv.notes || '').trim(),
            driveFileUrl: String(inv.driveFileUrl || '').trim(),
            driveDownloadUrl: String(inv.driveDownloadUrl || '').trim()
        };
    }

    function upsertLocalInvoice(invoiceRecord) {
        const norm = normalizeInvoiceRecord(invoiceRecord);
        if (!norm || isDummyInvoice(norm.invoiceNo, norm.fullName, norm.phone)) return norm;

        const invList = readJsonStorage(STORAGE_KEYS.invoices, []);
        const key = cleanInvKey(norm.invoiceNo);
        const idx = invList.findIndex(i => cleanInvKey(i.invoiceNo || i.id) === key);
        if (idx >= 0) {
            const old = invList[idx];
            invList[idx] = normalizeInvoiceRecord({
                ...old,
                ...norm,
                opNumber: norm.opNumber || old.opNumber || '',
                address: norm.address || old.address || '',
                treatment: norm.treatment || old.treatment || '',
                driveFileUrl: norm.driveFileUrl || old.driveFileUrl || ''
            });
        } else {
            invList.unshift(norm);
        }
        writeJsonStorage(STORAGE_KEYS.invoices, invList.slice(0, 300));

        // Also update matching patient's invoices & visits
        const patients = readJsonStorage(STORAGE_KEYS.patients, []);
        const pIdx = patients.findIndex(p => samePatientIdentity(p, norm));
        if (pIdx >= 0) {
            const pat = patients[pIdx];
            if (!Array.isArray(pat.invoices)) pat.invoices = [];
            if (!Array.isArray(pat.visits)) pat.visits = [];

            const piIdx = pat.invoices.findIndex(i => cleanInvKey(i.invoiceNo || i.id) === key);
            if (piIdx >= 0) {
                pat.invoices[piIdx] = { ...pat.invoices[piIdx], ...norm };
            } else {
                pat.invoices.unshift(norm);
            }

            const pvIdx = pat.visits.findIndex(v => cleanInvKey(v.invoiceNo || v.invoiceId) === key);
            const visitPatch = {
                timestamp: norm.timestamp || norm.date,
                date: norm.date,
                fullName: norm.fullName,
                phone: norm.phone,
                opNumber: norm.opNumber || pat.opNumber,
                address: norm.address || pat.address,
                doctorConsulted: norm.doctorConsulted,
                diseaseHistory: norm.treatment || pat.diseaseHistory || '',
                treatment: norm.treatment,
                treatmentCharge: norm.treatmentCharge,
                treatmentNos: norm.treatmentNos,
                treatmentRate: norm.treatmentRate,
                consultationCharge: norm.consultationCharge,
                xrayCharge: norm.xrayCharge,
                pharmacyCharge: norm.pharmacyCharge,
                customCharges: norm.customCharges,
                totalAmount: norm.totalAmount,
                advancePayment: norm.advancePayment,
                balanceRemaining: norm.balanceRemaining,
                paymentMode: norm.paymentMode,
                invoiceNo: norm.invoiceNo,
                driveFileUrl: norm.driveFileUrl
            };
            if (pvIdx >= 0) {
                pat.visits[pvIdx] = { ...pat.visits[pvIdx], ...visitPatch };
            } else {
                pat.visits.unshift(visitPatch);
            }
            pat.visitsCount = pat.visits.length;
            pat.totalBilled = pat.visits.reduce((s, v) => s + parseNum(v.totalAmount), 0);
            if (!pat.opNumber && norm.opNumber) pat.opNumber = norm.opNumber;
            patients[pIdx] = pat;
            writeJsonStorage(STORAGE_KEYS.patients, patients.slice(0, 300));
        }

        return norm;
    }

    function upsertLocalPatient(patientRecord, invoiceRecord) {
        if (!patientRecord) return null;
        const patients = readJsonStorage(STORAGE_KEYS.patients, []);
        const normInv = invoiceRecord ? normalizeInvoiceRecord(invoiceRecord, patientRecord) : null;
        const visitEntry = {
            timestamp: patientRecord.timestamp || localTimestampStr(),
            date: patientRecord.date || normalizeYmd(patientRecord.timestamp) || localDateYmd(),
            fullName: patientRecord.fullName || patientRecord.name || '',
            phone: patientRecord.phone || '',
            address: patientRecord.address || patientRecord.email || '',
            email: patientRecord.email || patientRecord.address || '',
            dob: patientRecord.dob || '',
            age: patientRecord.age || '',
            opNumber: patientRecord.opNumber || (normInv ? normInv.opNumber : '') || '',
            gender: patientRecord.gender || '',
            medicalHistory: patientRecord.medicalHistory || '',
            drugAllergies: patientRecord.drugAllergies || '',
            diseaseHistory: patientRecord.diseaseHistory || patientRecord.treatment || '',
            treatment: patientRecord.treatment || patientRecord.diseaseHistory || '',
            treatmentCharge: parseNum(patientRecord.treatmentCharge),
            treatmentNos: parseInt(patientRecord.treatmentNos || 1, 10) || 1,
            treatmentRate: parseNum(patientRecord.treatmentRate),
            customCharges: parseCustomCharges(patientRecord.customCharges),
            lastVisitDate: patientRecord.lastVisitDate || '',
            doctorConsulted: cleanDoctor(patientRecord.doctorConsulted) || 'Dr. Jeswin Jose BDS',
            consultationCharge: parseNum(patientRecord.consultationCharge),
            xrayCharge: parseNum(patientRecord.xrayCharge),
            pharmacyCharge: parseNum(patientRecord.pharmacyCharge),
            totalAmount: parseNum(patientRecord.totalAmount),
            advancePayment: parseNum(patientRecord.advancePayment),
            balanceRemaining: parseNum(patientRecord.balanceRemaining),
            paymentMode: patientRecord.paymentMode || 'Cash',
            invoiceNo: normInv ? normInv.invoiceNo : (patientRecord.invoiceNo || ''),
            driveFileUrl: normInv ? normInv.driveFileUrl : (patientRecord.driveFileUrl || '')
        };

        const idx = patients.findIndex(p => samePatientIdentity(p, patientRecord));
        if (idx >= 0) {
            const existing = patients[idx];
            const visits = Array.isArray(existing.visits) ? [...existing.visits] : [];
            const invKey = cleanInvKey(visitEntry.invoiceNo);
            const vIdx = invKey ? visits.findIndex(v => cleanInvKey(v.invoiceNo) === invKey) : -1;
            if (vIdx >= 0) visits[vIdx] = { ...visits[vIdx], ...visitEntry };
            else visits.unshift(visitEntry);

            const invoices = Array.isArray(existing.invoices) ? [...existing.invoices] : [];
            if (normInv) {
                const nKey = cleanInvKey(normInv.invoiceNo);
                const iIdx = invoices.findIndex(i => cleanInvKey(i.invoiceNo || i.id) === nKey);
                if (iIdx >= 0) invoices[iIdx] = { ...invoices[iIdx], ...normInv };
                else invoices.unshift(normInv);
            }

            patients[idx] = {
                ...existing,
                ...patientRecord,
                opNumber: existing.opNumber || patientRecord.opNumber || '',
                latestVisit: visitEntry.timestamp,
                visitsCount: visits.length,
                totalBilled: visits.reduce((s, v) => s + parseNum(v.totalAmount), 0),
                visits: visits,
                invoices: invoices
            };
        } else {
            patients.unshift({
                ...patientRecord,
                latestVisit: visitEntry.timestamp,
                firstVisit: visitEntry.timestamp,
                visitsCount: 1,
                totalBilled: parseNum(visitEntry.totalAmount),
                visits: [visitEntry],
                invoices: normInv ? [normInv] : []
            });
        }

        writeJsonStorage(STORAGE_KEYS.patients, patients.slice(0, 300));
        if (normInv) upsertLocalInvoice(normInv);
        return patients[idx >= 0 ? idx : 0];
    }

    // --- Timeout Fetch ---
    async function fetchWithTimeout(url, options = {}, timeoutMs = 12000) {
        const controller = typeof AbortController !== 'undefined' ? new AbortController() : null;
        const timer = controller ? setTimeout(() => controller.abort(), timeoutMs) : null;
        try {
            const res = await fetch(url, {
                ...options,
                signal: controller ? controller.signal : undefined
            });
            return res;
        } finally {
            if (timer) clearTimeout(timer);
        }
    }

    // --- Cloud Sync Engine (Mirrors Flutter ApiService + StorageService) ---
    let _lastSyncPromise = null;
    let _lastSyncData = null;
    let _lastSyncAt = 0;

    async function fetchInvoicesCsv() {
        const invoices = [];
        try {
            const url = `${INVOICES_CSV_URL}&_ts=${Date.now()}`;
            const res = await fetchWithTimeout(url, { cache: 'no-store' }, 10000);
            if (!res.ok) return { ok: false, items: invoices };
            const text = await res.text();
            const rows = parseCsv(text);
            if (!rows.length) return { ok: true, items: invoices };

            const headers = rows[0];
            const hasHeader = headers.some(h => {
                const l = h.toLowerCase();
                return l.includes('invoice') || l.includes('name') || l.includes('bill') || l.includes('date');
            });

            const colId = findCol(headers, ['invoice no', 'invoice number', 'invoice', 'inv', 'bill', 'id'], 0);
            const colOp = findCol(headers, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op'], -1, ['option', 'copy', 'hospital', 'operation', 'stop']);
            const colDate = findCol(headers, ['date', 'time', 'timestamp'], -1);
            const colName = findCol(headers, ['patient name', 'full name', 'patient', 'name'], -1, ['doctor']);
            const colPhone = findCol(headers, ['phone', 'mobile', 'contact', 'cell'], -1);
            const colDoctor = findCol(headers, ['doctor', 'dentist', 'attending', 'consulted'], -1, ['charge', 'fee', 'amount']);
            const colTreatment = findCol(headers, ['treatment name', 'treatment procedure', 'treatment'], -1, ['charge', 'rate', 'nos', 'cost', 'fee', 'amount']);
            const colTreatmentCharge = findCol(headers, ['treatment charge', 'procedure charge', 'treatment fee'], -1);
            const colTreatmentNos = findCol(headers, ['treatment nos', 'nos', 'qty', 'quantity'], -1);
            const colTreatmentRate = findCol(headers, ['treatment rate', 'rate', 'unit price'], -1);
            const colConsult = findCol(headers, ['consultation charge', 'consult charge', 'consultation fee', 'consultation', 'consult'], -1, ['doctor', 'dentist']);
            const colXray = findCol(headers, ['xray', 'x-ray'], -1);
            const colPharm = findCol(headers, ['pharm', 'medicin', 'medicine'], -1);
            const colCustom = findCol(headers, ['custom charges', 'custom', 'extra'], -1);
            const colTotal = findCol(headers, ['total amount', 'total', 'amount', 'fee'], -1);
            const colAdvance = findCol(headers, ['advance payment', 'advance paid', 'advance'], -1);
            const colBalance = findCol(headers, ['balance remaining', 'balance due', 'balance'], -1);
            const colPayMode = findCol(headers, ['payment mode', 'payment', 'mode', 'method'], -1);
            const colAddress = findCol(headers, ['address', 'place', 'location', 'city'], -1);
            const colDrive = findCol(headers, ['drive', 'url', 'link'], -1);

            const startIdx = hasHeader ? 1 : 0;
            for (let i = startIdx; i < rows.length; i++) {
                const r = rows[i];
                if (!r.length) continue;
                const invId = safeCell(r, colId);
                if (hasHeader && invId.toLowerCase().includes('invoice no')) continue;

                let rawOp = colOp >= 0 ? safeCell(r, colOp) : '';
                let rawDate = colDate >= 0 ? safeCell(r, colDate) : '';
                let pName = colName >= 0 ? safeCell(r, colName) : '';
                let phone = colPhone >= 0 ? safeCell(r, colPhone) : '';
                let rawDoc = colDoctor >= 0 ? safeCell(r, colDoctor) : '';
                let rawConsult = colConsult >= 0 ? safeCell(r, colConsult) : '';
                let rawXray = colXray >= 0 ? safeCell(r, colXray) : '';
                let rawPharm = colPharm >= 0 ? safeCell(r, colPharm) : '';
                let rawTotal = colTotal >= 0 ? safeCell(r, colTotal) : '';
                let rawPayMode = colPayMode >= 0 ? safeCell(r, colPayMode) : '';
                let rawDrive = colDrive >= 0 ? safeCell(r, colDrive) : '';

                if (!hasHeader) {
                    if (r.length >= 12) {
                        rawOp = safeCell(r, 1); rawDate = safeCell(r, 2); pName = safeCell(r, 3);
                        phone = safeCell(r, 4); rawDoc = safeCell(r, 5); rawConsult = safeCell(r, 6);
                        rawXray = safeCell(r, 7); rawPharm = safeCell(r, 8); rawTotal = safeCell(r, 9);
                        rawPayMode = safeCell(r, 10); rawDrive = safeCell(r, 11);
                    } else if (r.length >= 10) {
                        rawDate = safeCell(r, 1); pName = safeCell(r, 2); phone = safeCell(r, 3);
                        rawDoc = safeCell(r, 4); rawConsult = safeCell(r, 5); rawXray = safeCell(r, 6);
                        rawPharm = safeCell(r, 7); rawTotal = safeCell(r, 8); rawPayMode = safeCell(r, 9);
                        rawDrive = safeCell(r, 10);
                    }
                }

                if (isDummyInvoice(invId, pName, phone)) continue;

                const inv = normalizeInvoiceRecord({
                    invoiceNo: invId,
                    opNumber: rawOp,
                    timestamp: rawDate,
                    date: normalizeYmd(rawDate) || rawDate,
                    patientName: pName,
                    fullName: pName,
                    phone: phone,
                    doctorConsulted: rawDoc,
                    treatment: colTreatment >= 0 ? safeCell(r, colTreatment) : '',
                    treatmentCharge: colTreatmentCharge >= 0 ? safeCell(r, colTreatmentCharge) : 0,
                    treatmentNos: colTreatmentNos >= 0 ? safeCell(r, colTreatmentNos) : 1,
                    treatmentRate: colTreatmentRate >= 0 ? safeCell(r, colTreatmentRate) : 0,
                    consultationCharge: rawConsult,
                    xrayCharge: rawXray,
                    pharmacyCharge: rawPharm,
                    customCharges: colCustom >= 0 ? safeCell(r, colCustom) : [],
                    totalAmount: rawTotal,
                    advancePayment: colAdvance >= 0 ? safeCell(r, colAdvance) : 0,
                    balanceRemaining: colBalance >= 0 ? safeCell(r, colBalance) : '',
                    paymentMode: rawPayMode || 'Cash',
                    address: colAddress >= 0 ? safeCell(r, colAddress) : '',
                    driveFileUrl: rawDrive
                });
                if (inv) invoices.push(inv);
            }
            return { ok: true, items: invoices };
        } catch (_) {}
        return { ok: false, items: invoices };
    }

    async function fetchPatientsCsv() {
        const patients = [];
        try {
            const url = `${PATIENTS_CSV_URL}&_ts=${Date.now()}`;
            const res = await fetchWithTimeout(url, { cache: 'no-store' }, 10000);
            if (!res.ok) return { ok: false, items: patients };
            const text = await res.text();
            const rows = parseCsv(text);
            if (!rows.length) return { ok: true, items: patients };

            const headers = rows[0];
            const hasHeader = headers.some(h => {
                const l = h.toLowerCase();
                return l.includes('time') || l.includes('name') || l.includes('phone') || l.includes('op');
            });

            const colTime = findCol(headers, ['timestamp', 'time', 'date'], 0, ['last visit', 'lastvisit']);
            let colOp = findCol(headers, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op'], -1, ['option', 'copy', 'hospital', 'operation', 'stop']);
            const colIdFallback = headers.findIndex(h => String(h || '').toLowerCase().trim() === 'id');
            if (colOp === -1) colOp = colIdFallback;
            const colName = findCol(headers, ['full name', 'patient name', 'name'], 1, ['doctor', 'dentist']);
            const colPhone = findCol(headers, ['phone', 'mobile', 'contact'], 2);
            const colAddress = findCol(headers, ['address', 'place', 'location', 'city'], -1);
            const colEmail = findCol(headers, ['email', 'mail'], 3);
            const colDob = findCol(headers, ['dob', 'birth', 'age'], 4);
            const colGender = findCol(headers, ['gender', 'sex'], 5);
            const colMed = findCol(headers, ['medical'], 6);
            const colDisease = findCol(headers, ['disease', 'complaint'], 7);
            const colLastVisit = findCol(headers, ['last visit', 'lastvisit'], 8);
            const colDoctor = findCol(headers, ['doctor', 'attending', 'consulted'], 9, ['charge', 'fee', 'amount']);
            const colTreatment = findCol(headers, ['treatment name', 'treatment procedure', 'treatment'], -1, ['charge', 'rate', 'nos', 'cost', 'fee', 'amount']);
            const colTreatmentCharge = findCol(headers, ['treatment charge', 'procedure charge', 'treatment fee'], -1);
            const colConsult = findCol(headers, ['consultation charge', 'consult charge', 'consultation fee', 'consultation', 'consult'], 10, ['doctor', 'dentist']);
            const colXray = findCol(headers, ['xray', 'x-ray'], 11);
            const colPharm = findCol(headers, ['pharm', 'medicin'], 12);
            const colCustom = findCol(headers, ['custom charges', 'custom', 'extra'], -1);
            const colTotal = findCol(headers, ['total amount', 'total', 'amount'], 13);
            const colAdvance = findCol(headers, ['advance payment', 'advance paid', 'advance'], -1);
            const colBalance = findCol(headers, ['balance remaining', 'balance due', 'balance'], -1);
            const colPay = findCol(headers, ['payment', 'mode'], 14);
            const colInv = findCol(headers, ['invoice'], 15, ['drive', 'url']);
            const colDrive = findCol(headers, ['drive', 'url', 'link'], 16);

            const startIdx = hasHeader ? 1 : 0;
            for (let i = startIdx; i < rows.length; i++) {
                const r = rows[i];
                if (!r.length) continue;
                const ts = safeCell(r, colTime);
                if (ts.toLowerCase().includes('timestamp')) continue;

                const name = safeCell(r, colName);
                const phone = safeCell(r, colPhone);
                const rawOpPrimary = colOp >= 0 ? safeCell(r, colOp) : '';
                const rawOp = rawOpPrimary || (colIdFallback >= 0 && colIdFallback !== colOp ? safeCell(r, colIdFallback) : '');
                if (isDummyPatient(name, phone, rawOp)) continue;

                const email = safeCell(r, colEmail);
                const addrRaw = colAddress >= 0 ? safeCell(r, colAddress) : '';
                const resolvedAddr = addrRaw || email;
                const dob = safeCell(r, colDob);
                const extractedAge = extractAgeFromDob(dob, '');
                const gender = safeCell(r, colGender) || '';
                const doctor = cleanDoctor(safeCell(r, colDoctor)) || 'Dr. Jeswin Jose BDS';
                const medHistory = safeCell(r, colMed);
                const disease = safeCell(r, colDisease);
                const treatVal = colTreatment >= 0 ? safeCell(r, colTreatment) : disease;
                const cCharge = roundMoney(Math.max(0, parseNum(safeCell(r, colConsult))));
                const xCharge = roundMoney(Math.max(0, parseNum(safeCell(r, colXray))));
                const pCharge = roundMoney(Math.max(0, parseNum(safeCell(r, colPharm))));
                const customs = colCustom >= 0 ? parseCustomCharges(safeCell(r, colCustom)) : [];
                const custSum = roundMoney(customs.reduce((s, c) => s + Math.max(0, c.amount), 0));
                let tCharge = colTreatmentCharge >= 0 ? roundMoney(Math.max(0, parseNum(safeCell(r, colTreatmentCharge)))) : 0;
                const known = roundMoney(cCharge + xCharge + pCharge + custSum);
                const totalAmt = roundMoney(Math.max(0, parseNum(safeCell(r, colTotal)))) || roundMoney(known + tCharge);
                if (known >= totalAmt) tCharge = 0;
                else tCharge = roundMoney(totalAmt - known);

                const invNo = safeCell(r, colInv) || 'INV-SHEET';
                const driveUrl = safeCell(r, colDrive);
                const payMode = safeCell(r, colPay) || 'Cash';

                const visitObj = {
                    timestamp: ts || safeCell(r, colLastVisit) || '',
                    date: normalizeYmd(ts) || normalizeYmd(safeCell(r, colLastVisit)) || '',
                    fullName: name,
                    phone: phone,
                    email: email || resolvedAddr,
                    address: resolvedAddr,
                    dob: dob,
                    age: extractedAge,
                    opNumber: rawOp,
                    gender: gender || 'Male',
                    doctorConsulted: doctor,
                    medicalHistory: medHistory,
                    diseaseHistory: disease,
                    treatment: treatVal || disease,
                    treatmentCharge: tCharge,
                    treatmentNos: 1,
                    treatmentRate: tCharge,
                    consultationCharge: cCharge,
                    xrayCharge: xCharge,
                    pharmacyCharge: pCharge,
                    customCharges: customs,
                    totalAmount: totalAmt,
                    advancePayment: colAdvance >= 0 ? roundMoney(Math.max(0, parseNum(safeCell(r, colAdvance)))) : 0,
                    balanceRemaining: colBalance >= 0 ? roundMoney(Math.max(0, parseNum(safeCell(r, colBalance)))) : 0,
                    paymentMode: payMode,
                    invoiceNo: invNo,
                    driveFileUrl: driveUrl
                };

                const existing = patients.find(p => samePatientIdentity(p, { fullName: name, phone, opNumber: rawOp }));
                if (existing) {
                    const isNewer = Boolean(ts && (!existing.latestVisit || ts >= existing.latestVisit));
                    if (rawOp && !existing.opNumber) existing.opNumber = rawOp;
                    if (resolvedAddr && (!existing.address || isNewer)) existing.address = resolvedAddr;
                    if (email && (!existing.email || isNewer)) existing.email = email;
                    if (dob && (!existing.dob || isNewer)) existing.dob = dob;
                    if (extractedAge && (!existing.age || isNewer)) existing.age = extractedAge;
                    if (gender && (!existing.gender || existing.gender === 'Not Specified' || isNewer)) existing.gender = gender;
                    if (medHistory && (!existing.medicalHistory || isNewer)) existing.medicalHistory = medHistory;
                    if (disease && (!existing.diseaseHistory || isNewer)) existing.diseaseHistory = disease;
                    if (doctor && (!existing.doctorConsulted || isNewer)) existing.doctorConsulted = doctor;
                    existing.visits.push(visitObj);
                    existing.visitsCount = existing.visits.length;
                    existing.totalBilled = roundMoney(existing.totalBilled + totalAmt);
                    if (isNewer) existing.latestVisit = ts;
                } else {
                    patients.push({
                        fullName: name,
                        phone: phone,
                        email: email || resolvedAddr,
                        address: resolvedAddr,
                        dob: dob,
                        age: extractedAge,
                        opNumber: rawOp,
                        gender: gender || 'Male',
                        doctorConsulted: doctor,
                        medicalHistory: medHistory,
                        diseaseHistory: disease,
                        latestVisit: ts || '',
                        firstVisit: ts || '',
                        visitsCount: 1,
                        totalBilled: totalAmt,
                        visits: [visitObj],
                        invoices: []
                    });
                }
            }
            return { ok: true, items: patients };
        } catch (_) {}
        return { ok: false, items: patients };
    }

    async function fetchAppointmentsCsv() {
        const list = [];
        try {
            const url = `${APPOINTMENTS_CSV_URL}&_ts=${Date.now()}`;
            const res = await fetchWithTimeout(url, { cache: 'no-store' }, 10000);
            if (!res.ok) return { ok: false, items: list };
            const rows = parseCsv(await res.text());
            if (!rows.length) return { ok: true, items: list };

            const headers = rows[0];
            const hasHeader = headers.some(h => {
                const l = h.toLowerCase();
                return l.includes('appointment') || l.includes('name') || l.includes('phone');
            });

            const colId = findCol(headers, ['appointment', 'id', 'booking'], 0);
            const colName = findCol(headers, ['patient', 'name'], 1, ['doctor']);
            const colPhone = findCol(headers, ['phone', 'mobile'], 2);
            const colEmail = findCol(headers, ['email'], 3);
            const colDate = findCol(headers, ['date', 'day'], 4);
            const colTime = findCol(headers, ['time', 'slot'], 5);
            const colDoctor = findCol(headers, ['doctor'], 6);
            const colReason = findCol(headers, ['reason', 'procedure', 'purpose', 'treatment'], 7);
            const colStatus = findCol(headers, ['status'], 8);
            const colNotes = findCol(headers, ['note', 'remark'], 11);

            const startIdx = hasHeader ? 1 : 0;
            for (let i = startIdx; i < rows.length; i++) {
                const r = rows[i];
                if (!r.length) continue;
                const aptId = safeCell(r, colId);
                if (hasHeader && aptId.toLowerCase().includes('appointment')) continue;
                const pName = safeCell(r, colName);
                const phone = safeCell(r, colPhone);
                if (isDummyAppointment(aptId, pName, phone)) continue;
                list.push({
                    appointmentId: aptId,
                    patientName: pName,
                    phone: phone,
                    email: safeCell(r, colEmail),
                    date: normalizeYmd(safeCell(r, colDate)) || safeCell(r, colDate),
                    time: safeCell(r, colTime) || '10:00',
                    doctor: cleanDoctor(safeCell(r, colDoctor)) || 'Dr. Jeswin Jose BDS',
                    reason: safeCell(r, colReason) || 'General Consultation',
                    status: safeCell(r, colStatus) || 'Scheduled',
                    notes: safeCell(r, colNotes)
                });
            }
            return { ok: true, items: list };
        } catch (_) {}
        return { ok: false, items: list };
    }

    function enrichPatientsAndInvoices(rawPatients, rawInvoices) {
        const patients = [];
        const invoices = [];

        // 1. Merge patients by identity
        (rawPatients || []).forEach(src => {
            if (!src) return;
            const name = String(src.fullName || src.patientName || src.name || '').trim();
            const phone = String(src.phone || '').trim();
            const opNo = String(src.opNumber || '').trim();
            if (isDummyPatient(name, phone, opNo)) return;

            let target = patients.find(p => samePatientIdentity(p, { fullName: name, phone, opNumber: opNo }));
            if (!target) {
                target = {
                    fullName: name,
                    phone: phone,
                    email: src.email || src.address || '',
                    address: src.address || src.email || '',
                    dob: src.dob || '',
                    age: extractAgeFromDob(src.dob, src.age),
                    opNumber: opNo,
                    gender: src.gender || 'Not Specified',
                    doctorConsulted: cleanDoctor(src.doctorConsulted || src.doctor) || 'Dr. Jeswin Jose BDS',
                    medicalHistory: src.medicalHistory || '',
                    drugAllergies: src.drugAllergies || '',
                    diseaseHistory: src.diseaseHistory || '',
                    latestVisit: src.latestVisit || '',
                    firstVisit: src.firstVisit || '',
                    visits: [],
                    invoices: [],
                    visitsCount: 0,
                    totalBilled: 0
                };
                patients.push(target);
            } else {
                const srcIsNewer = Boolean(src.latestVisit && (!target.latestVisit || src.latestVisit >= target.latestVisit));
                if (opNo && !target.opNumber) target.opNumber = opNo;
                if ((src.address || src.email) && (!target.address || srcIsNewer)) target.address = src.address || src.email;
                if ((src.email || src.address) && (!target.email || srcIsNewer)) target.email = src.email || src.address;
                if (src.dob && (!target.dob || srcIsNewer)) target.dob = src.dob;
                const srcAge = extractAgeFromDob(src.dob, src.age);
                if (srcAge && (!target.age || srcIsNewer)) target.age = srcAge;
                if (src.gender && (!target.gender || target.gender === 'Not Specified' || srcIsNewer)) target.gender = src.gender;
                if (src.medicalHistory && (!target.medicalHistory || srcIsNewer)) target.medicalHistory = src.medicalHistory;
                if (src.diseaseHistory && (!target.diseaseHistory || srcIsNewer)) target.diseaseHistory = src.diseaseHistory;
                const srcDoc = cleanDoctor(src.doctorConsulted || src.doctor);
                if (srcDoc && (!target.doctorConsulted || srcIsNewer)) target.doctorConsulted = srcDoc;
                if (src.latestVisit && (!target.latestVisit || src.latestVisit > target.latestVisit)) target.latestVisit = src.latestVisit;
            }

            const srcVisits = Array.isArray(src.visits) ? src.visits : [];
            srcVisits.forEach(v => {
                const vInvKey = cleanInvKey(v.invoiceNo || v.invoiceId);
                const vTot = parseNum(v.totalAmount || v.amount);
                const vDate = normalizeYmd(v.timestamp || v.date) || String(v.timestamp || v.date || '').split(' ')[0];
                const existingV = target.visits.find(ev => {
                    const evKey = cleanInvKey(ev.invoiceNo || ev.invoiceId);
                    if (vInvKey && evKey && vInvKey !== 'sheet' && evKey !== 'sheet') return vInvKey === evKey;
                    const evDate = normalizeYmd(ev.timestamp || ev.date) || '';
                    return vDate && evDate && vDate === evDate && Math.abs(parseNum(ev.totalAmount) - vTot) < 0.5;
                });

                const cleanVisit = {
                    timestamp: v.timestamp || v.date || target.latestVisit || '',
                    date: vDate,
                    fullName: target.fullName,
                    phone: target.phone,
                    address: v.address || target.address || '',
                    email: v.email || target.email || '',
                    dob: v.dob || target.dob || '',
                    opNumber: v.opNumber || target.opNumber || '',
                    doctorConsulted: cleanDoctor(v.doctorConsulted || v.doctor || target.doctorConsulted) || 'Dr. Jeswin Jose BDS',
                    medicalHistory: v.medicalHistory || '',
                    diseaseHistory: v.diseaseHistory || v.notes || '',
                    treatment: v.treatment || v.diseaseHistory || v.notes || target.diseaseHistory || '',
                    treatmentCharge: parseNum(v.treatmentCharge),
                    treatmentNos: parseInt(v.treatmentNos || v.nos || 1, 10) || 1,
                    treatmentRate: parseNum(v.treatmentRate || v.rate),
                    consultationCharge: parseNum(v.consultationCharge),
                    xrayCharge: parseNum(v.xrayCharge),
                    pharmacyCharge: parseNum(v.pharmacyCharge),
                    customCharges: parseCustomCharges(v.customCharges),
                    totalAmount: vTot,
                    advancePayment: roundMoney(Math.max(0, parseNum(v.advancePayment ?? v.advancePaid ?? v.advance))),
                    balanceRemaining: roundMoney(Math.max(0, parseNum(v.balanceRemaining ?? v.balanceDue ?? v.balance))),
                    paymentMode: v.paymentMode || 'Cash',
                    invoiceNo: v.invoiceNo || v.invoiceId || '',
                    driveFileUrl: v.driveFileUrl || '',
                    lastVisitDate: v.lastVisitDate || ''
                };

                if (existingV) {
                    if (!existingV.consultationCharge && cleanVisit.consultationCharge) existingV.consultationCharge = cleanVisit.consultationCharge;
                    if (!existingV.xrayCharge && cleanVisit.xrayCharge) existingV.xrayCharge = cleanVisit.xrayCharge;
                    if (!existingV.pharmacyCharge && cleanVisit.pharmacyCharge) existingV.pharmacyCharge = cleanVisit.pharmacyCharge;
                    if (!existingV.treatment && cleanVisit.treatment) existingV.treatment = cleanVisit.treatment;
                    if (!existingV.treatmentCharge && cleanVisit.treatmentCharge) existingV.treatmentCharge = cleanVisit.treatmentCharge;
                    if ((!existingV.customCharges || !existingV.customCharges.length) && cleanVisit.customCharges.length) existingV.customCharges = cleanVisit.customCharges;
                    if (!existingV.driveFileUrl && cleanVisit.driveFileUrl) existingV.driveFileUrl = cleanVisit.driveFileUrl;
                    if (!existingV.opNumber && cleanVisit.opNumber) existingV.opNumber = cleanVisit.opNumber;
                    if (cleanVisit.totalAmount > 0 && !existingV.totalAmount) existingV.totalAmount = cleanVisit.totalAmount;
                    if (cleanVisit.advancePayment > 0 && !existingV.advancePayment) existingV.advancePayment = cleanVisit.advancePayment;
                    if (cleanVisit.balanceRemaining > 0 && !existingV.balanceRemaining) existingV.balanceRemaining = cleanVisit.balanceRemaining;
                } else {
                    target.visits.push(cleanVisit);
                }
            });

            const srcInvs = Array.isArray(src.invoices) ? src.invoices : [];
            srcInvs.forEach(inv => {
                const nInv = normalizeInvoiceRecord(inv, { ...target, diseaseHistory: '' });
                if (nInv && !isDummyInvoice(nInv.invoiceNo, nInv.fullName, nInv.phone)) {
                    rawInvoices.push(nInv);
                }
            });

            if (!target.opNumber) {
                const vWithOp = target.visits.find(v => v.opNumber && String(v.opNumber).trim());
                if (vWithOp) target.opNumber = String(vWithOp.opNumber).trim();
            }
            if (target.opNumber) {
                target.visits.forEach(v => { if (!v.opNumber) v.opNumber = target.opNumber; });
            }
            if (!target.address) {
                const vWithAddr = target.visits.find(v => (v.address || v.email) && String(v.address || v.email).trim());
                if (vWithAddr) target.address = String(vWithAddr.address || vWithAddr.email).trim();
            }
            if (!target.age) {
                const vWithAge = target.visits.find(v => extractAgeFromDob(v.dob, v.age));
                if (vWithAge) {
                    target.age = extractAgeFromDob(vWithAge.dob, vWithAge.age);
                    if (!target.dob && vWithAge.dob) target.dob = vWithAge.dob;
                }
            }
        });

        // 2. Merge & deduplicate all invoices (preferring richer charge breakdown)
        (rawInvoices || []).forEach(srcInv => {
            const norm = normalizeInvoiceRecord(srcInv);
            if (!norm || isDummyInvoice(norm.invoiceNo, norm.fullName, norm.phone)) return;

            const key = cleanInvKey(norm.invoiceNo);
            const existing = invoices.find(i => {
                const ik = cleanInvKey(i.invoiceNo);
                if (!isPlaceholderInvKey(key) && !isPlaceholderInvKey(ik)) {
                    return ik === key;
                }
                return samePatientIdentity(i, norm) &&
                    i.date && norm.date && i.date === norm.date &&
                    Math.abs(parseNum(i.totalAmount) - parseNum(norm.totalAmount)) < 0.5;
            });

            if (existing) {
                if (norm.consultationCharge > 0 && existing.consultationCharge <= 0) existing.consultationCharge = norm.consultationCharge;
                if (norm.xrayCharge > 0 && existing.xrayCharge <= 0) existing.xrayCharge = norm.xrayCharge;
                if (norm.pharmacyCharge > 0 && existing.pharmacyCharge <= 0) existing.pharmacyCharge = norm.pharmacyCharge;
                if (norm.customCharges.length > 0 && existing.customCharges.length === 0) existing.customCharges = norm.customCharges;
                if (norm.treatment && (!existing.treatment || existing.treatment === 'Dental Treatment & Procedure')) existing.treatment = norm.treatment;
                if (norm.opNumber && !existing.opNumber) existing.opNumber = norm.opNumber;
                if (norm.address && !existing.address) existing.address = norm.address;
                if (norm.phone && !existing.phone) existing.phone = norm.phone;
                if (norm.fullName && !existing.fullName) { existing.fullName = norm.fullName; existing.patientName = norm.fullName; }
                if (norm.driveFileUrl && !existing.driveFileUrl) existing.driveFileUrl = norm.driveFileUrl;
                if (norm.totalAmount > 0 && existing.totalAmount <= 0) existing.totalAmount = norm.totalAmount;
                if (norm.advancePayment > 0 && existing.advancePayment <= 0) existing.advancePayment = norm.advancePayment;
                if (norm.balanceRemaining > 0 && existing.balanceRemaining <= 0) existing.balanceRemaining = norm.balanceRemaining;
                if (norm.paymentMode && existing.paymentMode === 'Cash' && norm.paymentMode !== 'Cash') existing.paymentMode = norm.paymentMode;
                if (norm.doctorConsulted && existing.doctorConsulted.includes('Attending')) existing.doctorConsulted = norm.doctorConsulted;
                // Re-reconcile treatmentCharge
                const other = existing.consultationCharge + existing.xrayCharge + existing.pharmacyCharge +
                    existing.customCharges.reduce((s, c) => s + parseNum(c.amount), 0);
                existing.treatmentCharge = existing.totalAmount > other ? (existing.totalAmount - other) : 0;
                existing.treatmentRate = existing.treatmentNos > 0 && existing.treatmentCharge > 0 ? (existing.treatmentCharge / existing.treatmentNos) : existing.treatmentCharge;
            } else {
                invoices.push(norm);
            }
        });

        // 3a. Backfill missing patient OP / address from Invoices sheet before enriching invoices
        patients.forEach(p => {
            if (p.opNumber && p.address) return;
            const visitKeys = new Set(p.visits.map(v => cleanInvKey(v.invoiceNo)).filter(k => !isPlaceholderInvKey(k)));
            const matchingInv = invoices.find(inv => {
                const ik = cleanInvKey(inv.invoiceNo);
                if (!isPlaceholderInvKey(ik) && visitKeys.has(ik)) return true;
                return samePatientIdentity(p, { fullName: inv.fullName || inv.patientName, phone: inv.phone, opNumber: inv.opNumber });
            });
            if (matchingInv) {
                if (!p.opNumber && matchingInv.opNumber) p.opNumber = matchingInv.opNumber;
                if (!p.address && matchingInv.address) p.address = matchingInv.address;
            }
        });

        // 3b. Cross-enrich invoices from patients & visits, and harvest missing visit invoices
        patients.forEach(p => {
            p.visits.forEach(v => {
                const vKey = cleanInvKey(v.invoiceNo);
                const vTot = parseNum(v.totalAmount);
                let matchedInv = invoices.find(inv => {
                    const ik = cleanInvKey(inv.invoiceNo);
                    if (!isPlaceholderInvKey(vKey) && !isPlaceholderInvKey(ik)) {
                        return ik === vKey;
                    }
                    return v.date && inv.date && v.date === inv.date && Math.abs(inv.totalAmount - vTot) < 0.5 && samePatientIdentity(p, inv);
                });

                if (matchedInv) {
                    if (v.consultationCharge > 0 && matchedInv.consultationCharge <= 0) matchedInv.consultationCharge = v.consultationCharge;
                    if (v.xrayCharge > 0 && matchedInv.xrayCharge <= 0) matchedInv.xrayCharge = v.xrayCharge;
                    if (v.pharmacyCharge > 0 && matchedInv.pharmacyCharge <= 0) matchedInv.pharmacyCharge = v.pharmacyCharge;
                    if (v.customCharges && v.customCharges.length > 0 && matchedInv.customCharges.length === 0) matchedInv.customCharges = v.customCharges;
                    if (v.treatment && v.treatment !== 'Dental Treatment & Procedure') matchedInv.treatment = v.treatment;
                    if (v.advancePayment > 0 && matchedInv.advancePayment <= 0) matchedInv.advancePayment = v.advancePayment;
                    if (v.balanceRemaining > 0 && matchedInv.balanceRemaining <= 0) matchedInv.balanceRemaining = v.balanceRemaining;
                    if (p.opNumber && !matchedInv.opNumber) matchedInv.opNumber = p.opNumber;
                    if (p.address && !matchedInv.address) matchedInv.address = p.address;
                    if (v.driveFileUrl && !matchedInv.driveFileUrl) matchedInv.driveFileUrl = v.driveFileUrl;

                    const other = matchedInv.consultationCharge + matchedInv.xrayCharge + matchedInv.pharmacyCharge +
                        matchedInv.customCharges.reduce((s, c) => s + parseNum(c.amount), 0);
                    matchedInv.treatmentCharge = matchedInv.totalAmount > other ? (matchedInv.totalAmount - other) : 0;
                    matchedInv.treatmentRate = matchedInv.treatmentNos > 0 && matchedInv.treatmentCharge > 0
                        ? (matchedInv.treatmentCharge / matchedInv.treatmentNos) : matchedInv.treatmentCharge;
                } else if (vTot > 0 || !isPlaceholderInvKey(vKey)) {
                    const synthNo = !isPlaceholderInvKey(vKey)
                        ? v.invoiceNo
                        : ('INV-' + (v.timestamp ? digitsOnly(v.timestamp).slice(0, 8) : (v.date ? v.date.replace(/-/g, '') : 'RECORD')) + '-' + String(_autoInvSeq++).padStart(3, '0'));
                    const newInv = normalizeInvoiceRecord({
                        ...v,
                        invoiceNo: synthNo,
                        patientName: p.fullName,
                        fullName: p.fullName,
                        phone: p.phone,
                        address: v.address || p.address || p.email || '',
                        opNumber: v.opNumber || p.opNumber || ''
                    }, p);
                    if (newInv && !isDummyInvoice(newInv.invoiceNo, newInv.fullName, newInv.phone)) {
                        invoices.push(newInv);
                    }
                }
            });
        });

        // 4. Attach patient invoices back to each patient & sort everything newest first
        patients.forEach(p => {
            const pOpKey = normalizeOpKey(p.opNumber);
            const visitKeys = new Set(p.visits.map(v => cleanInvKey(v.invoiceNo)).filter(k => !isPlaceholderInvKey(k)));
            p.invoices = invoices.filter(inv => {
                const invOpKey = normalizeOpKey(inv.opNumber);
                if (pOpKey.length >= 2 && invOpKey.length >= 2 && pOpKey !== invOpKey) return false;
                const ik = cleanInvKey(inv.invoiceNo);
                if (!isPlaceholderInvKey(ik) && visitKeys.has(ik)) return true;
                return samePatientIdentity(p, inv);
            });
            p.invoices.sort((a, b) => {
                const dA = a.date || '';
                const dB = b.date || '';
                if (dB !== dA) return dB.localeCompare(dA);
                const tA = a.timestamp || '';
                const tB = b.timestamp || '';
                if (tB !== tA) return tB.localeCompare(tA);
                return (b.invoiceNo || '').localeCompare(a.invoiceNo || '');
            });
            p.visits.sort((a, b) => {
                const tA = a.timestamp || a.date || '';
                const tB = b.timestamp || b.date || '';
                if (tB !== tA) return tB.localeCompare(tA);
                return (b.invoiceNo || '').localeCompare(a.invoiceNo || '');
            });
            p.visitsCount = p.visits.length || 1;
            const visitTotal = roundMoney(p.visits.reduce((s, v) => s + parseNum(v.totalAmount), 0));
            const invTotal = roundMoney(p.invoices.reduce((s, i) => s + parseNum(i.totalAmount), 0));
            p.totalBilled = Math.max(visitTotal, invTotal);
        });

        patients.sort((a, b) => (b.latestVisit || '').localeCompare(a.latestVisit || ''));
        invoices.sort((a, b) => (b.date || b.timestamp || b.invoiceNo || '').localeCompare(a.date || a.timestamp || a.invoiceNo || ''));

        return { patients, invoices };
    }

    function queuePendingRegistration(payload) {
        if (!payload) return;
        const list = readJsonStorage(STORAGE_KEYS.pendingSync, []);
        const key = cleanInvKey(payload.invoiceNo || '') || `${payload.fullName || ''}_${payload.phone || ''}_${payload.timestamp || ''}`;
        const idx = list.findIndex(item => {
            const k = cleanInvKey(item.invoiceNo || '') || `${item.fullName || ''}_${item.phone || ''}_${item.timestamp || ''}`;
            return k === key;
        });
        if (idx >= 0) list[idx] = payload;
        else list.push(payload);
        writeJsonStorage(STORAGE_KEYS.pendingSync, list.slice(-50));
    }

    async function flushPendingRegistrations() {
        const list = readJsonStorage(STORAGE_KEYS.pendingSync, []);
        if (!Array.isArray(list) || list.length === 0) return;
        const remaining = [];
        for (const item of list) {
            try {
                const res = await fetchWithTimeout(SCRIPT_URL, {
                    method: 'POST',
                    headers: { 'Content-Type': 'text/plain;charset=utf-8' },
                    body: JSON.stringify(item)
                }, 12000);
                const txt = await res.text();
                let json = null;
                try { json = JSON.parse(txt); } catch (_) {}
                if (json && json.status === 'success') {
                    const retInv = json.invoice || {};
                    if (retInv.opNumber) {
                        upsertLocalPatient({ ...item, opNumber: retInv.opNumber }, { ...retInv, opNumber: retInv.opNumber });
                    }
                    continue;
                }
            } catch (_) {}
            remaining.push(item);
        }
        writeJsonStorage(STORAGE_KEYS.pendingSync, remaining);
    }

    async function syncAllFromCloud(options = {}) {
        const force = Boolean(options.force);
        const now = Date.now();
        if (!force && _lastSyncData && (now - _lastSyncAt) < 15000) {
            return _lastSyncData;
        }
        if (!force && _lastSyncPromise) {
            return _lastSyncPromise;
        }

        _lastSyncPromise = (async () => {
            try { await flushPendingRegistrations(); } catch (_) {}
            const localPatients = readJsonStorage(STORAGE_KEYS.patients, []);
            const localInvoices = readJsonStorage(STORAGE_KEYS.invoices, []);
            const localAppointments = readJsonStorage(STORAGE_KEYS.appointments, []);
            const pendingList = readJsonStorage(STORAGE_KEYS.pendingSync, []);

            let cloudPatients = [];
            let cloudInvoices = [];
            let cloudAppointments = [];
            let fromCloud = false;
            let patientsCloudOk = false;
            let invoicesCloudOk = false;
            let appointmentsCloudOk = false;

            const ts = Date.now();
            const [patRes, aptRes, invCsv, patCsv, aptCsv] = await Promise.allSettled([
                fetchWithTimeout(`${SCRIPT_URL}?action=getPatients&_ts=${ts}`, { cache: 'no-store' }, 12000).then(r => r.json()),
                fetchWithTimeout(`${SCRIPT_URL}?action=getAppointments&type=all&_ts=${ts}`, { cache: 'no-store' }, 10000).then(r => r.json()),
                fetchInvoicesCsv(),
                fetchPatientsCsv(),
                fetchAppointmentsCsv()
            ]);

            let liveSheetEmpty = false;
            if (patRes.status === 'fulfilled' && patRes.value && patRes.value.status === 'success' && Array.isArray(patRes.value.data)) {
                cloudPatients = patRes.value.data;
                patientsCloudOk = true;
                fromCloud = true;
                const repTotalInv = typeof patRes.value.totalInvoices === 'number' ? patRes.value.totalInvoices : null;
                if (patRes.value.data.length === 0 && (repTotalInv === 0 || repTotalInv === null)) {
                    liveSheetEmpty = true;
                }
            }
            if (!liveSheetEmpty && patCsv.status === 'fulfilled' && patCsv.value && patCsv.value.ok) {
                if (Array.isArray(patCsv.value.items) && patCsv.value.items.length > 0) {
                    cloudPatients = [...cloudPatients, ...patCsv.value.items];
                }
                patientsCloudOk = true;
                fromCloud = true;
            }
            if (liveSheetEmpty) {
                cloudInvoices = [];
                invoicesCloudOk = true;
            } else if (invCsv.status === 'fulfilled' && invCsv.value && invCsv.value.ok) {
                cloudInvoices = Array.isArray(invCsv.value.items) ? invCsv.value.items : [];
                invoicesCloudOk = true;
                fromCloud = true;
            }
            if (aptRes.status === 'fulfilled' && aptRes.value && aptRes.value.status === 'success' && Array.isArray(aptRes.value.data)) {
                cloudAppointments = aptRes.value.data;
                appointmentsCloudOk = true;
                fromCloud = true;
            }
            if (aptCsv.status === 'fulfilled' && aptCsv.value && aptCsv.value.ok) {
                const csvApts = Array.isArray(aptCsv.value.items) ? aptCsv.value.items : [];
                const map = new Map();
                [...csvApts, ...cloudAppointments].forEach(a => {
                    if (!a || isDummyAppointment(a.appointmentId, a.patientName, a.phone)) return;
                    const k = a.appointmentId || `${a.patientName}_${a.date}_${a.time}`;
                    map.set(k, { ...(map.get(k) || {}), ...a });
                });
                cloudAppointments = Array.from(map.values());
                appointmentsCloudOk = true;
                fromCloud = true;
            }

            // Include only unsynced pending offline registrations when cloud is reachable;
            // otherwise fall back to full local cache so sheet edits/deletions reflect cleanly.
            const pendingPatients = Array.isArray(pendingList) ? pendingList : [];
            const pendingInvoices = pendingPatients
                .map(p => normalizeInvoiceRecord(p))
                .filter(Boolean);

            const basePatients = patientsCloudOk ? [...cloudPatients, ...pendingPatients] : [...localPatients];
            const baseInvoices = invoicesCloudOk ? [...cloudInvoices, ...pendingInvoices] : [...localInvoices];
            const merged = enrichPatientsAndInvoices(basePatients, baseInvoices);

            let mergedAppointments;
            if (appointmentsCloudOk) {
                const aptMap = new Map();
                cloudAppointments.forEach(a => {
                    if (!a || isDummyAppointment(a.appointmentId, a.patientName, a.phone)) return;
                    const k = a.appointmentId || `${a.patientName}_${a.date}_${a.time}`;
                    if (!aptMap.has(k)) aptMap.set(k, a);
                });
                mergedAppointments = Array.from(aptMap.values()).sort((a, b) =>
                    (`${b.date || ''} ${b.time || ''}`).localeCompare(`${a.date || ''} ${a.time || ''}`)
                );
            } else {
                mergedAppointments = [...localAppointments].sort((a, b) =>
                    (`${b.date || ''} ${b.time || ''}`).localeCompare(`${a.date || ''} ${a.time || ''}`)
                );
            }

            writeJsonStorage(STORAGE_KEYS.patients, merged.patients.slice(0, 300));
            writeJsonStorage(STORAGE_KEYS.invoices, merged.invoices.slice(0, 300));
            writeJsonStorage(STORAGE_KEYS.appointments, mergedAppointments.slice(0, 300));

            _lastSyncData = {
                patients: merged.patients,
                invoices: merged.invoices,
                appointments: mergedAppointments,
                fromCloud
            };
            _lastSyncAt = Date.now();
            _lastSyncPromise = null;
            return _lastSyncData;
        })();

        return _lastSyncPromise;
    }

    function getCachedSnapshot() {
        const localPatients = readJsonStorage(STORAGE_KEYS.patients, []);
        const localInvoices = readJsonStorage(STORAGE_KEYS.invoices, []);
        const localAppointments = readJsonStorage(STORAGE_KEYS.appointments, []);
        const merged = enrichPatientsAndInvoices([...localPatients], [...localInvoices]);
        return {
            patients: merged.patients,
            invoices: merged.invoices,
            appointments: localAppointments
        };
    }

    // --- Invoice Line Item Builder (Exact match to Flutter InvoiceReceiptDialog.getInvoiceItemRows) ---
    function getInvoiceItemRows(inv) {
        const cAmt = roundMoney(Math.max(0, parseNum(inv.consultationCharge)));
        const tAmtInput = roundMoney(Math.max(0, parseNum(inv.treatmentCharge)));
        const xAmt = roundMoney(Math.max(0, parseNum(inv.xrayCharge)));
        const pAmt = roundMoney(Math.max(0, parseNum(inv.pharmacyCharge)));
        const customs = parseCustomCharges(inv.customCharges);
        const customsSum = roundMoney(customs.reduce((s, c) => s + Math.max(0, c.amount), 0));
        const otherChargesSum = roundMoney(cAmt + xAmt + pAmt + customsSum);
        const rawTotal = roundMoney(Math.max(0, parseNum(inv.totalAmount)));
        const total = rawTotal > 0 ? rawTotal : roundMoney(otherChargesSum + tAmtInput);

        const treatDesc = (inv.treatment && String(inv.treatment).trim())
            ? String(inv.treatment).trim()
            : ((inv.notes && String(inv.notes).trim()) ? String(inv.notes).trim() : 'Dental Treatment & Procedure');
        const nos = Math.max(1, parseInt(inv.treatmentNos || inv.nos, 10) || 1);

        let tAmt = 0;
        if (total > otherChargesSum + 0.01) {
            tAmt = roundMoney(total - otherChargesSum);
        } else if (tAmtInput > 0 && otherChargesSum === 0) {
            tAmt = total;
        } else if (tAmtInput > 0 && Math.abs(otherChargesSum + tAmtInput - total) < 0.01) {
            tAmt = tAmtInput;
        }

        const rows = [];
        if (tAmt > 0) {
            const rate = nos > 0 ? roundMoney(tAmt / nos) : tAmt;
            rows.push({ treatment: treatDesc, nos, rate, amount: tAmt });
        }
        if (cAmt > 0) {
            rows.push({ treatment: 'Doctor Consultation Charge', nos: 1, rate: cAmt, amount: cAmt });
        }
        if (xAmt > 0) {
            rows.push({ treatment: 'X-Ray Examination Charge', nos: 1, rate: xAmt, amount: xAmt });
        }
        if (pAmt > 0) {
            rows.push({ treatment: 'Pharmacy / Medicines Charge', nos: 1, rate: pAmt, amount: pAmt });
        }
        customs.forEach(c => {
            if (c.amount > 0 || c.title) {
                const amt = roundMoney(Math.max(0, c.amount));
                rows.push({ treatment: c.title || 'Extra Charge', nos: 1, rate: amt, amount: amt });
            }
        });

        if (rows.length === 0 && total > 0) {
            rows.push({ treatment: treatDesc, nos: 1, rate: total, amount: total });
        }

        // Exact sum guarantee
        const currentSum = roundMoney(rows.reduce((s, r) => s + r.amount, 0));
        const diff = roundMoney(total - currentSum);
        if (Math.abs(diff) > 0.01) {
            const treatRow = rows.find(r =>
                !r.treatment.includes('Examination') &&
                !r.treatment.includes('Pharmacy') &&
                !r.treatment.includes('Consultation') &&
                !customs.some(c => c.title === r.treatment)
            );
            if (treatRow) {
                treatRow.amount = roundMoney(treatRow.amount + diff);
                if (treatRow.amount > 0) {
                    treatRow.rate = treatRow.nos > 0 ? roundMoney(treatRow.amount / treatRow.nos) : treatRow.amount;
                } else {
                    rows.splice(rows.indexOf(treatRow), 1);
                }
            } else if (diff > 0) {
                rows.unshift({ treatment: treatDesc, nos: 1, rate: diff, amount: diff });
            } else if (diff < 0) {
                rows.push({ treatment: 'Discount / Adjustment', nos: 1, rate: diff, amount: diff });
            }
        }

        if (rows.length === 0) {
            rows.push({ treatment: 'Dental Consultation & Treatment', nos: 1, rate: total, amount: total });
        }

        return rows.map((r, i) => ({ index: i + 1, ...r }));
    }

    function formatMoney(n) {
        return (parseNum(n)).toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
    }

    function generatePrintableHtml(rawInv, options = {}) {
        const inv = normalizeInvoiceRecord(rawInv) || rawInv;
        const items = getInvoiceItemRows(inv);
        const billNo = cleanBillNo(inv.invoiceNo || inv.id);
        const dateStr = formatDisplayDate(inv.date || inv.timestamp);
        const displayAddress = inv.address || (inv.email && !inv.email.includes('@') ? inv.email : '') || '-';
        const total = parseNum(inv.totalAmount) || items.reduce((s, r) => s + r.amount, 0);

        const logoSrc = (global.INVOICE_LOGO_BASE64) ? global.INVOICE_LOGO_BASE64 : 'assets/img/logo.png';
        const signSrc = (global.INVOICE_SIGN_BASE64) ? global.INVOICE_SIGN_BASE64 : 'assets/img/sign.jpg';
        const drSealSrc = (global.INVOICE_DR_SEAL_BASE64) ? global.INVOICE_DR_SEAL_BASE64 : 'assets/img/drseal.jpg';
        const hospSealSrc = (global.INVOICE_HOSPITAL_SEAL_BASE64) ? global.INVOICE_HOSPITAL_SEAL_BASE64 : 'assets/img/Hospital Seal.jpg';

        const rowsHtml = items.map(it => `<tr>
            <td style="text-align: center; border-left: 1px solid #000; border-right: 1px solid #000; padding: 6px 8px;">${it.index}</td>
            <td style="text-align: left; border-right: 1px solid #000; padding: 6px 8px;">${escapeHtml(it.treatment)}</td>
            <td style="text-align: center; border-right: 1px solid #000; padding: 6px 8px;">${it.nos}</td>
            <td style="text-align: right; border-right: 1px solid #000; padding: 6px 8px;">${formatMoney(it.rate)}</td>
            <td style="text-align: right; border-right: 1px solid #000; padding: 6px 8px;">${formatMoney(it.amount)}</td>
        </tr>`).join('') + `<tr class="spacer-row"><td style="height: 150px; border-left: 1px solid #000; border-right: 1px solid #000;"></td><td style="border-right: 1px solid #000;"></td><td style="border-right: 1px solid #000;"></td><td style="border-right: 1px solid #000;"></td><td style="border-right: 1px solid #000;"></td></tr>`;

        const bwCss = options.bwMode ? 'filter: grayscale(100%); -webkit-filter: grayscale(100%);' : '';
        const autoPrintAttr = options.autoPrint ? ' onload="window.print()"' : '';

        return `<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>Bill No : ${escapeHtml(billNo)} - Manjaly Dental Care</title>
    <style>
        @page { size: A4; margin: 18mm 14mm; }
        body { font-family: Arial, Helvetica, sans-serif; color: #000; background: #fff; margin: 0; padding: 24px; -webkit-print-color-adjust: exact; print-color-adjust: exact; ${bwCss} }
        .invoice-box { max-width: 720px; margin: 0 auto; background: #fff; }
        .inv-header { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 22px; }
        .clinic-name { font-size: 19px; font-weight: 800; letter-spacing: 0.4px; text-transform: uppercase; margin: 0 0 6px 0; color: #000; }
        .clinic-address { font-size: 12.5px; color: #111; margin-bottom: 4px; }
        .clinic-mobile { font-size: 12.5px; font-weight: 600; color: #111; }
        .clinic-logo { width: 88px; height: 88px; object-fit: contain; }
        .inv-meta-row { display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 18px; font-size: 13px; gap: 16px; }
        .meta-left { display: flex; flex-direction: column; gap: 4px; }
        .meta-field { display: flex; align-items: baseline; }
        .meta-label { width: 68px; font-weight: 700; }
        .meta-sep { margin-right: 10px; font-weight: 700; }
        .meta-val { font-weight: 500; }
        .meta-right { text-align: right; display: flex; flex-direction: column; gap: 4px; font-weight: 700; }
        table.inv-table { width: 100%; border-collapse: collapse; border: 1px solid #000; margin-bottom: 26px; font-size: 12.5px; }
        table.inv-table th { border: 1px solid #000; padding: 7px 8px; font-weight: 700; background: #fff; color: #000; }
        table.inv-table tr.total-row td { border: 1px solid #000; padding: 7px 10px; font-weight: 700; font-size: 13.5px; }
        .inv-footer { display: flex; justify-content: space-between; align-items: center; margin-top: 24px; padding: 0 8px; }
        .hosp-seal-img { width: 105px; height: 105px; object-fit: contain; }
        .center-text-col { flex: 1; text-align: center; font-size: 12px; font-weight: 700; color: #000; padding: 0 12px; text-transform: uppercase; }
        .doctor-col { width: 170px; text-align: center; display: flex; flex-direction: column; align-items: center; }
        .sign-img { max-height: 52px; max-width: 115px; object-fit: contain; }
        .drseal-img { max-height: 55px; max-width: 140px; object-fit: contain; margin-top: 4px; }
        .action-bar { text-align: right; margin-bottom: 14px; }
        .action-bar button { background: #0f766e; color: #fff; border: none; padding: 8px 16px; border-radius: 6px; font-weight: 700; cursor: pointer; font-size: 13px; }
        @media print { body { padding: 0; } .action-bar { display: none; } }
    </style>
</head>
<body${autoPrintAttr}>
    <div class="invoice-box">
        <div class="action-bar"><button onclick="window.print()">🖨️ Print / Save as PDF</button></div>
        <div class="inv-header">
            <div>
                <div class="clinic-name">MANJALY MULTI SPECIALITY DENTAL CARE</div>
                <div class="clinic-address">Near MJ Supermarket ,Valakkavu Mulayam p.o,Thrissur,Kerala-680751</div>
                <div class="clinic-mobile">Mobile: 6238497517,9072467117</div>
            </div>
            <img src="${logoSrc}" alt="Manjaly Dental Care Logo" class="clinic-logo">
        </div>
        <div class="inv-meta-row">
            <div class="meta-left">
                <div class="meta-field"><span class="meta-label">Bill No</span><span class="meta-sep">:</span><span class="meta-val" style="font-weight:700;">${escapeHtml(billNo)}</span></div>
                <div class="meta-field"><span class="meta-label">Name</span><span class="meta-sep">:</span><span class="meta-val">${escapeHtml(inv.fullName || inv.patientName || 'Valued Patient')}</span></div>
                ${inv.phone ? `<div class="meta-field"><span class="meta-label">Phone</span><span class="meta-sep">:</span><span class="meta-val">${escapeHtml(inv.phone)}</span></div>` : ''}
                <div class="meta-field"><span class="meta-label">Address</span><span class="meta-sep">:</span><span class="meta-val">${escapeHtml(displayAddress)}</span></div>
            </div>
            <div class="meta-right">
                <div>Date : ${escapeHtml(dateStr)}</div>
                <div>OP No : ${escapeHtml(inv.opNumber || '-')}</div>
                ${inv.doctorConsulted ? `<div>Doctor : ${escapeHtml(inv.doctorConsulted)}</div>` : ''}
            </div>
        </div>
        <table class="inv-table">
            <thead>
                <tr>
                    <th style="width: 6%; text-align: center;">#</th>
                    <th style="width: 52%; text-align: left;">Treatment</th>
                    <th style="width: 10%; text-align: center;">Nos</th>
                    <th style="width: 16%; text-align: right;">Rate</th>
                    <th style="width: 16%; text-align: right;">Amount</th>
                </tr>
            </thead>
            <tbody>
                ${rowsHtml}
            </tbody>
            <tfoot>
                <tr class="total-row">
                    <td colspan="4" style="text-align: right;">Net Amount Rs:</td>
                    <td style="text-align: right;">${formatMoney(total)}</td>
                </tr>
                ${(parseNum(inv.advancePayment) > 0 || parseNum(inv.balanceRemaining) > 0) ? `
                <tr class="total-row">
                    <td colspan="4" style="text-align: right;">Advance Paid Rs:</td>
                    <td style="text-align: right;">${formatMoney(inv.advancePayment)}</td>
                </tr>
                <tr class="total-row">
                    <td colspan="4" style="text-align: right;">Balance Remaining Rs:</td>
                    <td style="text-align: right;">${formatMoney(inv.balanceRemaining)}</td>
                </tr>` : ''}
            </tfoot>
        </table>
        <div class="inv-footer">
            <div><img src="${hospSealSrc}" alt="Hospital Seal" class="hosp-seal-img"></div>
            <div class="center-text-col">FOR MANJALY MULTI SPECIALITY DENTAL CARE</div>
            <div class="doctor-col">
                <img src="${signSrc}" alt="Doctor Signature" class="sign-img">
                <img src="${drSealSrc}" alt="Doctor Seal" class="drseal-img">
            </div>
        </div>
    </div>
</body>
</html>`;
    }

    function printInvoice(rawInv, options = {}) {
        if (!rawInv) return;
        const html = generatePrintableHtml(rawInv, { ...options, autoPrint: false });
        try {
            const oldFrame = document.getElementById('clinicInvoicePrintFrame');
            if (oldFrame) oldFrame.remove();

            const iframe = document.createElement('iframe');
            iframe.id = 'clinicInvoicePrintFrame';
            iframe.style.cssText = 'position:fixed;right:0;bottom:0;width:0;height:0;border:0;visibility:hidden;';
            document.body.appendChild(iframe);

            const doc = iframe.contentWindow.document;
            doc.open();
            doc.write(html);
            doc.close();

            setTimeout(() => {
                try {
                    iframe.contentWindow.focus();
                    iframe.contentWindow.print();
                } catch (_) {
                    document.body.classList.add('printing-invoice');
                    window.print();
                    setTimeout(() => document.body.classList.remove('printing-invoice'), 1000);
                }
            }, 250);
        } catch (_) {
            document.body.classList.add('printing-invoice');
            window.print();
            setTimeout(() => document.body.classList.remove('printing-invoice'), 1000);
        }
    }

    function downloadInvoice(rawInv, options = {}) {
        if (!rawInv) return;
        const inv = normalizeInvoiceRecord(rawInv) || rawInv;
        const html = generatePrintableHtml(inv, { ...options, autoPrint: false });
        const cleanName = (inv.fullName || inv.patientName || 'Patient').replace(/\s+/g, '_').replace(/[^a-zA-Z0-9_]/g, '');
        const billNo = cleanBillNo(inv.invoiceNo || inv.id);
        const filename = `Invoice_INV-${billNo}_${cleanName || 'Patient'}.html`;

        const blob = new Blob([html], { type: 'text/html;charset=utf-8' });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        setTimeout(() => URL.revokeObjectURL(url), 1500);
    }

    function shareInvoiceWhatsApp(rawInv) {
        if (!rawInv) return;
        const inv = normalizeInvoiceRecord(rawInv) || rawInv;
        const items = getInvoiceItemRows(inv);
        const billNo = cleanBillNo(inv.invoiceNo || inv.id);
        const dateStr = formatDisplayDate(inv.date || inv.timestamp);
        const breakdown = items.map(it => `• ${it.treatment} (x${it.nos}): ₹${it.amount.toFixed(2)}`).join('\n');

        const text = `🏥 *MANJALY MULTI SPECIALITY DENTAL CARE*
📍 Near MJ Supermarket, Valakkavu Mulayam p.o, Thrissur, Kerala-680751
📞 Mobile: +91 9072467117, +91 6238497517 | ✉️ manjalymdc@gmail.com
━━━━━━━━━━━━━━━━━━━━━━━━
🧾 *OFFICIAL PATIENT INVOICE & RECEIPT*
━━━━━━━━━━━━━━━━━━━━━━━━
*Bill No:* ${billNo}
${inv.opNumber ? `*OP No:* ${inv.opNumber}\n` : ''}*Date:* ${dateStr}
*Patient Name:* ${inv.fullName || inv.patientName || 'Patient'}
${inv.phone ? `*Phone:* ${inv.phone}\n` : ''}${inv.doctorConsulted ? `*Doctor Consulted:* ${inv.doctorConsulted}\n` : ''}${inv.address ? `*Address:* ${inv.address}\n` : ''}
*CHARGES BREAKDOWN:*
${breakdown}
────────────────────────
*NET AMOUNT:* ₹${parseNum(inv.totalAmount).toFixed(2)}
${(parseNum(inv.advancePayment) > 0 || parseNum(inv.balanceRemaining) > 0) ? `*Advance Paid:* ₹${parseNum(inv.advancePayment).toFixed(2)}\n*Balance Remaining:* ₹${parseNum(inv.balanceRemaining).toFixed(2)}\n` : ''}*Payment Mode:* PAID (${inv.paymentMode || 'Cash'})
────────────────────────
Thank you for choosing Manjaly Dental Care!
━━━━━━━━━━━━━━━━━━━━━━━━`;

        const phoneDigits = digitsOnly(inv.phone);
        const targetPhone = phoneDigits.length === 10 ? ('91' + phoneDigits) : phoneDigits;
        const waUrl = targetPhone.length >= 10
            ? `https://api.whatsapp.com/send?phone=${targetPhone}&text=${encodeURIComponent(text)}`
            : `https://api.whatsapp.com/send?text=${encodeURIComponent(text)}`;
        window.open(waUrl, '_blank');
    }

    // --- Modal Renderer for Invoice Paper (works across index.html, search.html, patients.html, accounts.html) ---
    function renderInvoiceModalContent(rawInv, docRoot = document) {
        const inv = normalizeInvoiceRecord(rawInv) || rawInv;
        const items = getInvoiceItemRows(inv);
        const billNo = cleanBillNo(inv.invoiceNo || inv.id);
        const dateStr = formatDisplayDate(inv.date || inv.timestamp);
        const displayAddress = inv.address || (inv.email && !inv.email.includes('@') ? inv.email : '') || '-';
        const total = parseNum(inv.totalAmount) || items.reduce((s, r) => s + r.amount, 0);

        const setEl = (id, text) => {
            const el = docRoot.getElementById(id);
            if (el) el.textContent = text;
        };

        setEl('invModalNumber', billNo);
        setEl('invModalDate', dateStr);
        setEl('invModalPatientName', inv.fullName || inv.patientName || 'Valued Patient');
        setEl('invModalPhone', inv.phone || 'N/A');
        setEl('invModalAddress', displayAddress);
        setEl('invModalOpNumber', inv.opNumber || '-');
        setEl('invModalDoctor', inv.doctorConsulted || 'Dr. Jeswin Jose BDS');
        setEl('invModalTotal', formatMoney(total));

        const advAmt = parseNum(inv.advancePayment);
        const balAmt = parseNum(inv.balanceRemaining);
        const showAdvBal = advAmt > 0 || balAmt > 0;
        const advRow = docRoot.getElementById('invModalAdvanceRow');
        const balRow = docRoot.getElementById('invModalBalanceRow');
        if (advRow) advRow.style.display = showAdvBal ? 'table-row' : 'none';
        if (balRow) balRow.style.display = showAdvBal ? 'table-row' : 'none';
        setEl('invModalAdvance', formatMoney(advAmt));
        setEl('invModalBalance', formatMoney(balAmt));

        const phoneRow = docRoot.getElementById('invModalPhoneRow');
        if (phoneRow) phoneRow.style.display = inv.phone ? 'flex' : 'none';
        const docRow = docRoot.getElementById('invModalDoctorRow');
        if (docRow) docRow.style.display = inv.doctorConsulted ? 'flex' : 'none';

        const tbody = docRoot.getElementById('invModalTableBody');
        if (tbody) {
            let rowHtml = items.map(it => `<tr>
                <td style="text-align: center;">${it.index}</td>
                <td>${escapeHtml(it.treatment)}</td>
                <td style="text-align: center;">${it.nos}</td>
                <td style="text-align: right;">${formatMoney(it.rate)}</td>
                <td style="text-align: right;">${formatMoney(it.amount)}</td>
            </tr>`).join('');
            rowHtml += `<tr class="spacer-row"><td></td><td></td><td></td><td></td><td></td></tr>`;
            tbody.innerHTML = rowHtml;
        }

        const signEl = docRoot.getElementById('invModalSign');
        if (signEl) signEl.src = global.INVOICE_SIGN_BASE64 || 'assets/img/sign.jpg';
        const drSealEl = docRoot.getElementById('invModalDrSeal');
        if (drSealEl) drSealEl.src = global.INVOICE_DR_SEAL_BASE64 || 'assets/img/drseal.jpg';
        const sealEl = docRoot.getElementById('invModalSeal');
        if (sealEl) sealEl.src = global.INVOICE_HOSPITAL_SEAL_BASE64 || 'assets/img/Hospital Seal.jpg';
        const logoEl = docRoot.getElementById('invModalLogo');
        if (logoEl && global.INVOICE_LOGO_BASE64) logoEl.src = global.INVOICE_LOGO_BASE64;

        const driveNotice = docRoot.getElementById('invDriveNotice');
        const driveLink = docRoot.getElementById('invDriveLink');
        if (driveNotice && driveLink) {
            if (inv.driveFileUrl) {
                driveNotice.style.display = 'flex';
                driveLink.href = inv.driveFileUrl;
            } else {
                driveNotice.style.display = 'none';
            }
        }

        return inv;
    }

    // --- Save / Generate Invoice to Local + Google Apps Script ---
    async function saveInvoiceOnlineAndLocal(payload) {
        const invNo = payload.invoiceNo || ('INV-' + localDateYmd().replace(/-/g, '') + '-' + Math.floor(1000 + Math.random() * 9000));
        const localInv = upsertLocalInvoice({
            ...payload,
            invoiceNo: invNo,
            date: payload.date || normalizeYmd(payload.timestamp) || localDateYmd(),
            timestamp: payload.timestamp || localTimestampStr()
        });

        try {
            const res = await fetchWithTimeout(SCRIPT_URL, {
                method: 'POST',
                headers: { 'Content-Type': 'text/plain;charset=utf-8' },
                body: JSON.stringify({
                    ...payload,
                    action: 'generateInvoice',
                    invoiceNo: invNo
                })
            }, 15000);

            const text = await res.text();
            let result = null;
            try { result = JSON.parse(text); } catch (_) {}

            if (result && result.status === 'success' && result.invoice) {
                const isLegacyRegistrationFallback = result.message === 'Record saved successfully!';
                const merged = upsertLocalInvoice({
                    ...localInv,
                    ...result.invoice,
                    invoiceNo: isLegacyRegistrationFallback ? invNo : (result.invoice.invoiceNo || invNo),
                    treatment: payload.treatment || result.invoice.treatment || localInv.treatment,
                    treatmentCharge: payload.treatmentCharge !== undefined ? payload.treatmentCharge : localInv.treatmentCharge,
                    treatmentNos: payload.treatmentNos || localInv.treatmentNos,
                    treatmentRate: payload.treatmentRate || localInv.treatmentRate,
                    customCharges: Array.isArray(payload.customCharges) ? payload.customCharges : localInv.customCharges,
                    totalAmount: parseNum(payload.totalAmount) || parseNum(result.invoice.totalAmount),
                    advancePayment: payload.advancePayment !== undefined ? parseNum(payload.advancePayment) : localInv.advancePayment,
                    balanceRemaining: payload.balanceRemaining !== undefined ? parseNum(payload.balanceRemaining) : localInv.balanceRemaining
                });
                return { ok: true, synced: true, invoice: merged };
            }
            return { ok: true, synced: false, invoice: localInv, warning: (result && result.message) || 'Saved locally' };
        } catch (err) {
            return { ok: true, synced: false, invoice: localInv, warning: err.message || 'Saved offline locally' };
        }
    }

    function clearAllLocalData() {
        writeJsonStorage(STORAGE_KEYS.patients, []);
        writeJsonStorage(STORAGE_KEYS.invoices, []);
        writeJsonStorage(STORAGE_KEYS.appointments, []);
        writeJsonStorage(STORAGE_KEYS.pendingSync, []);
        try {
            localStorage.removeItem('dental_recent_searches');
            localStorage.removeItem('dental_cached_patients_directory');
            localStorage.removeItem(STORAGE_KEYS.patients);
            localStorage.removeItem(STORAGE_KEYS.invoices);
            localStorage.removeItem(STORAGE_KEYS.appointments);
            localStorage.removeItem(STORAGE_KEYS.pendingSync);
        } catch (_) {}
        _lastSyncData = { patients: [], invoices: [], appointments: [], fromCloud: true };
        _lastSyncAt = Date.now();
        _lastSyncPromise = null;
    }

    async function forceDeleteAllData(adminPassword) {
        const res = await fetchWithTimeout(SCRIPT_URL, {
            method: 'POST',
            headers: { 'Content-Type': 'text/plain;charset=utf-8' },
            body: JSON.stringify({
                action: 'forceDeleteAll',
                password: String(adminPassword || '').trim()
            })
        }, 20000);
        const txt = await res.text();
        let json = null;
        try { json = JSON.parse(txt); } catch (_) {}
        if (!json || json.status !== 'success') {
            throw new Error((json && json.message) || 'Failed to delete sheet data. Ensure Code.gs is deployed.');
        }
        clearAllLocalData();
        return json;
    }

    function parsePatientsImportText(rawText) {
        const text = String(rawText || '').trim();
        if (!text) return [];

        if (text.startsWith('[') || text.startsWith('{')) {
            try {
                const parsed = JSON.parse(text);
                const arr = Array.isArray(parsed) ? parsed : (Array.isArray(parsed.patients) ? parsed.patients : [parsed]);
                return arr.map(it => ({
                    opNumber: String(it.opNumber || it.op || it.opNo || '').trim(),
                    fullName: String(it.fullName || it.name || it.patientName || '').trim(),
                    phone: String(it.phone || it.mobile || '').trim(),
                    address: String(it.address || it.email || '').trim(),
                    age: String(it.age || extractAgeFromDob(it.dob, '') || '').trim(),
                    dob: String(it.dob || '').trim(),
                    gender: String(it.gender || 'Not Specified').trim() || 'Not Specified',
                    doctorConsulted: cleanDoctor(it.doctorConsulted || it.doctor) || 'Dr. Jeswin Jose BDS',
                    medicalHistory: String(it.medicalHistory || '').trim(),
                    diseaseHistory: String(it.diseaseHistory || it.treatment || '').trim()
                })).filter(p => p.fullName || p.phone);
            } catch (_) {}
        }

        const rows = parseCsv(text);
        if (!rows.length) return [];

        const firstRow = rows[0];
        const hasHeader = firstRow.some(h => {
            const l = String(h || '').toLowerCase();
            return l.includes('name') || l.includes('phone') || l.includes('mobile') || l.includes('op') || l.includes('address');
        });

        let colOp = -1, colName = 0, colPhone = 1, colAddr = 2, colAge = 3, colGender = 4, colDoc = 5, colMed = 6, colDis = 7;
        if (hasHeader) {
            colOp = findCol(firstRow, ['op number', 'op no', 'opnum', 'op#', 'patient id', 'op', 'id'], -1, ['option', 'copy', 'hospital', 'operation', 'stop']);
            colName = findCol(firstRow, ['full name', 'patient name', 'name'], 0, ['doctor', 'dentist']);
            colPhone = findCol(firstRow, ['phone', 'mobile', 'contact', 'cell'], 1);
            colAddr = findCol(firstRow, ['address', 'place', 'location', 'city', 'email'], -1);
            colAge = findCol(firstRow, ['age', 'dob', 'birth'], -1);
            colGender = findCol(firstRow, ['gender', 'sex'], -1);
            colDoc = findCol(firstRow, ['doctor', 'consulted', 'dentist'], -1, ['charge', 'fee']);
            colMed = findCol(firstRow, ['medical'], -1);
            colDis = findCol(firstRow, ['disease', 'complaint', 'treatment'], -1, ['charge', 'rate', 'nos']);
        } else if (firstRow.length >= 2 && /^(op|OP|[A-Z]{1,4}-?\d+)/i.test(firstRow[0]) && !/^\d{10}$/.test(firstRow[0])) {
            // Heuristic: OP, Name, Phone, Address, Age, Gender, Doctor
            colOp = 0; colName = 1; colPhone = 2; colAddr = 3; colAge = 4; colGender = 5; colDoc = 6; colMed = 7; colDis = 8;
        }

        const startIdx = hasHeader ? 1 : 0;
        const parsed = [];
        for (let i = startIdx; i < rows.length; i++) {
            const r = rows[i];
            const fullName = safeCell(r, colName);
            const phone = safeCell(r, colPhone);
            if (!fullName && !phone) continue;
            const rawAge = colAge >= 0 ? safeCell(r, colAge) : '';
            const ageNum = extractAgeFromDob(rawAge, rawAge);
            parsed.push({
                opNumber: colOp >= 0 ? safeCell(r, colOp) : '',
                fullName,
                phone,
                address: colAddr >= 0 ? safeCell(r, colAddr) : '',
                age: ageNum,
                dob: ageNum ? `${ageNum} yrs` : rawAge,
                gender: (colGender >= 0 ? safeCell(r, colGender) : '') || 'Not Specified',
                doctorConsulted: cleanDoctor(colDoc >= 0 ? safeCell(r, colDoc) : '') || 'Dr. Jeswin Jose BDS',
                medicalHistory: colMed >= 0 ? safeCell(r, colMed) : '',
                diseaseHistory: colDis >= 0 ? safeCell(r, colDis) : ''
            });
        }
        return parsed;
    }

    async function importPatientsToCloud(patientsList) {
        if (!Array.isArray(patientsList) || patientsList.length === 0) {
            throw new Error('No valid patient records to import.');
        }
        const res = await fetchWithTimeout(SCRIPT_URL, {
            method: 'POST',
            headers: { 'Content-Type': 'text/plain;charset=utf-8' },
            body: JSON.stringify({
                action: 'importPatients',
                patients: patientsList
            })
        }, 25000);
        const txt = await res.text();
        let json = null;
        try { json = JSON.parse(txt); } catch (_) {}
        if (!json || json.status !== 'success') {
            throw new Error((json && json.message) || 'Failed to import patients to Google Sheet.');
        }
        await syncAllFromCloud({ force: true });
        return json;
    }

    global.ClinicCore = {
        SCRIPT_URL,
        SPREADSHEET_ID,
        PATIENTS_CSV_URL,
        APPOINTMENTS_CSV_URL,
        INVOICES_CSV_URL,
        CLINIC_TREATMENTS,
        TREATMENT_SUGGESTED_FEES,
        escapeHtml,
        digitsOnly,
        last10Digits,
        parseNum,
        roundMoney,
        cleanDoctor,
        cleanBillNo,
        cleanInvKey,
        localDateYmd,
        localTimestampStr,
        normalizeYmd,
        formatDisplayDate,
        extractAgeFromDob,
        isDummyPatient,
        isDummyInvoice,
        isDummyAppointment,
        parseCustomCharges,
        samePatientIdentity,
        normalizeOpKey,
        normalizeInvoiceRecord,
        upsertLocalInvoice,
        upsertLocalPatient,
        queuePendingRegistration,
        flushPendingRegistrations,
        readJsonStorage,
        writeJsonStorage,
        STORAGE_KEYS,
        fetchWithTimeout,
        syncAllFromCloud,
        getCachedSnapshot,
        getInvoiceItemRows,
        formatMoney,
        generatePrintableHtml,
        printInvoice,
        downloadInvoice,
        shareInvoiceWhatsApp,
        renderInvoiceModalContent,
        saveInvoiceOnlineAndLocal,
        clearAllLocalData,
        forceDeleteAllData,
        parsePatientsImportText,
        importPatientsToCloud
    };
})(window);

