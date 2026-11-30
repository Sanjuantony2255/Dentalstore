/**
 * Manjaly Multi Speciality Dental Care
 * Patient Registration & Revisit Controller (Mirrors Flutter App)
 */
document.addEventListener('DOMContentLoaded', () => {
    const C = window.ClinicCore;
    const SCRIPT_URL = C.SCRIPT_URL;

    const form = document.getElementById('patientForm');
    const submitBtn = document.getElementById('submitBtn');
    const btnText = submitBtn.querySelector('.btn-text');
    const btnLoader = document.getElementById('btnLoader');
    const formMessage = document.getElementById('formMessage');
    const toastContainer = document.getElementById('toastContainer');

    // Mode Toggle & Revisit Picker
    const modeNewPatientBtn = document.getElementById('modeNewPatientBtn');
    const modeRevisitBtn = document.getElementById('modeRevisitBtn');
    const revisitPickerBar = document.getElementById('revisitPickerBar');
    const openRevisitPickerBtn = document.getElementById('openRevisitPickerBtn');
    const revisitPickerModalOverlay = document.getElementById('revisitPickerModalOverlay');
    const closeRevisitPickerBtn = document.getElementById('closeRevisitPickerBtn');
    const revisitPickerSearchInput = document.getElementById('revisitPickerSearchInput');
    const revisitPickerList = document.getElementById('revisitPickerList');

    // Celebratory Success Banner
    const formSuccessBanner = document.getElementById('formSuccessBanner');
    const successBannerTitle = document.getElementById('successBannerTitle');
    const successBannerSubtitle = document.getElementById('successBannerSubtitle');
    const successDetailsChips = document.getElementById('successDetailsChips');
    const bannerViewInvoiceBtn = document.getElementById('bannerViewInvoiceBtn');
    const bannerNewPatientBtn = document.getElementById('bannerNewPatientBtn');

    // Personal & Clinical Elements
    const fullNameInput = document.getElementById('fullName');
    const phoneInput = document.getElementById('phone');
    const addressInput = document.getElementById('address');
    const ageInput = document.getElementById('age');
    const opNumberInput = document.getElementById('opNumber');
    const registrationDateInput = document.getElementById('registrationDate');
    const genderSelect = document.getElementById('gender');
    const alreadyRegisteredAlert = document.getElementById('alreadyRegisteredAlert');
    const suggestedOpBadge = document.getElementById('suggestedOpBadge');

    const medicalHistorySelect = document.getElementById('medicalHistorySelect');
    const medicalHistoryInput = document.getElementById('medicalHistory');
    const drugAllergiesInput = document.getElementById('drugAllergies');
    const chiefComplaintInput = document.getElementById('chiefComplaint');
    const treatmentInput = document.getElementById('treatmentInput');
    const regQuickTreatments = document.getElementById('regQuickTreatments');
    const regTreatmentDropdown = document.getElementById('regTreatmentDropdown');
    const treatmentSelect = document.getElementById('treatmentSelect');
    const customTreatmentInput = document.getElementById('customTreatment');
    const doctorSelect = document.getElementById('doctorSelect');
    const doctorConsultedInput = document.getElementById('doctorConsulted');
    const doctorConsultedGroup = document.getElementById('doctorConsultedGroup');

    // Billing Inputs
    const consultationInput = document.getElementById('consultationCharge');
    const treatmentChargeInput = document.getElementById('treatmentCharge');
    const treatmentNosInput = document.getElementById('treatmentNos');
    const xrayInput = document.getElementById('xrayCharge');
    const pharmacyInput = document.getElementById('pharmacyCharge');
    const displayTotal = document.getElementById('displayTotal');
    const totalAmountInput = document.getElementById('totalAmount');
    const paymentModeSelect = document.getElementById('paymentMode');
    const chargeOptionSelect = document.getElementById('chargeOptionSelect');
    const applyChargeOptionBtn = document.getElementById('applyChargeOptionBtn');
    const addCustomChargeBtn = document.getElementById('addCustomChargeBtn');
    const customChargesList = document.getElementById('customChargesList');

    // Default registration date to local today
    if (registrationDateInput && !registrationDateInput.value) {
        registrationDateInput.value = C.localDateYmd();
    }

    // Invoice Modal Elements
    const invoiceModalOverlay = document.getElementById('invoiceModalOverlay');
    const closeInvoiceModalBtn = document.getElementById('closeInvoiceModalBtn');
    const doneInvoiceBtn = document.getElementById('doneInvoiceBtn');
    const printInvoiceBtn = document.getElementById('printInvoiceBtn');
    const downloadInvoiceBtn = document.getElementById('downloadInvoiceBtn');
    const shareWhatsappBtn = document.getElementById('shareWhatsappBtn');
    const invoicePaper = document.getElementById('invoicePaper');
    const toggleBwModeBtn = document.getElementById('toggleBwModeBtn');

    let currentInvoiceData = null;
    let isRevisitMode = false;
    let cachedDirectoryPatients = C.getCachedSnapshot().patients || [];

    // Preload cloud directory in background so revisit picker & OP lookup are instant
    C.syncAllFromCloud().then(snap => {
        if (snap && Array.isArray(snap.patients)) {
            cachedDirectoryPatients = snap.patients;
        }
    }).catch(() => {});

    // 1. Toast Notification System
    function showToast(title, message, type = 'success') {
        if (!toastContainer) return;
        const toast = document.createElement('div');
        toast.className = `toast-item ${type}`;
        const iconSymbol = type === 'success' ? '✓' : (type === 'info' ? 'ℹ️' : '⚠️');
        toast.innerHTML = `
            <div class="toast-icon">${iconSymbol}</div>
            <div class="toast-body">
                <div class="toast-title">${C.escapeHtml(title)}</div>
                <div class="toast-msg">${C.escapeHtml(message)}</div>
            </div>
            <button type="button" class="toast-close-btn" aria-label="Close notification">&times;</button>
            <div class="toast-progress"></div>
        `;
        toastContainer.appendChild(toast);
        const closeBtn = toast.querySelector('.toast-close-btn');
        const dismiss = () => {
            toast.classList.add('closing');
            setTimeout(() => toast.remove(), 250);
        };
        if (closeBtn) closeBtn.addEventListener('click', dismiss);
        setTimeout(dismiss, 4000);
    }

    // 2. Mode Switcher (New Patient vs Revisit Consultation - like the app)
    function setRegistrationMode(mode) {
        isRevisitMode = (mode === 'revisit');
        if (modeNewPatientBtn) modeNewPatientBtn.classList.toggle('active', !isRevisitMode);
        if (modeRevisitBtn) modeRevisitBtn.classList.toggle('active', isRevisitMode);
        if (revisitPickerBar) revisitPickerBar.style.display = isRevisitMode ? 'flex' : 'none';
    }

    if (modeNewPatientBtn) modeNewPatientBtn.addEventListener('click', () => setRegistrationMode('new'));
    if (modeRevisitBtn) modeRevisitBtn.addEventListener('click', () => setRegistrationMode('revisit'));

    function populatePatientFields(p) {
        if (!p) return;
        if (fullNameInput) fullNameInput.value = p.fullName || p.patientName || p.name || '';
        if (phoneInput) phoneInput.value = p.phone || '';
        if (addressInput) addressInput.value = p.address || (p.email && !p.email.includes('@') ? p.email : '') || '';
        const ageVal = C.extractAgeFromDob(p.dob, p.age);
        if (ageInput && ageVal) ageInput.value = ageVal;
        if (genderSelect && p.gender) {
            const gLower = String(p.gender).toLowerCase();
            if (gLower.startsWith('m')) genderSelect.value = 'Male';
            else if (gLower.startsWith('f')) genderSelect.value = 'Female';
            else if (gLower === 'other') genderSelect.value = 'Other';
        }
        if (p.opNumber) setAlreadyRegisteredValidation(p.opNumber);

        const doc = C.cleanDoctor(p.doctorConsulted || p.doctor);
        if (doc && doctorSelect) {
            let matched = false;
            for (const opt of doctorSelect.options) {
                if (opt.value && opt.value !== 'Other' && (opt.value.toLowerCase() === doc.toLowerCase() || opt.value.toLowerCase().includes(doc.toLowerCase()))) {
                    doctorSelect.value = opt.value;
                    if (doctorConsultedInput) doctorConsultedInput.value = opt.value;
                    if (doctorConsultedGroup) doctorConsultedGroup.style.display = 'none';
                    matched = true;
                    break;
                }
            }
            if (!matched && doctorConsultedInput) {
                doctorSelect.value = 'Other';
                if (doctorConsultedGroup) doctorConsultedGroup.style.display = 'flex';
                doctorConsultedInput.value = doc;
            }
        }
        if (p.medicalHistory && medicalHistoryInput) medicalHistoryInput.value = p.medicalHistory;
        if (p.drugAllergies && drugAllergiesInput) drugAllergiesInput.value = p.drugAllergies;
    }

    function renderRevisitPickerList(queryText = '') {
        if (!revisitPickerList) return;
        const q = (queryText || '').trim().toLowerCase();
        const qDigits = C.digitsOnly(queryText);

        const matches = (cachedDirectoryPatients || []).filter(p => {
            if (!q) return true;
            const name = (p.fullName || p.name || '').toLowerCase();
            const phone = C.digitsOnly(p.phone);
            const op = (p.opNumber || '').toLowerCase();
            return name.includes(q) || op.includes(q) || (qDigits.length >= 2 && phone.includes(qDigits));
        }).slice(0, 40);

        if (matches.length === 0) {
            revisitPickerList.innerHTML = `<div style="text-align:center; padding:1.5rem; color:#64748b;">No matching registered patients found.</div>`;
            return;
        }

        revisitPickerList.innerHTML = matches.map((p, idx) => `
            <div class="revisit-patient-item" data-idx="${idx}">
                <div>
                    <div style="font-weight: 700; color: #0f172a;">${C.escapeHtml(p.fullName || 'Patient')}</div>
                    <div style="font-size: 0.8rem; color: #64748b;">
                        ${C.escapeHtml(p.phone || 'N/A')} • ${C.escapeHtml(C.cleanDoctor(p.doctorConsulted) || 'Attending Doctor')}
                    </div>
                </div>
                <div style="display:flex; align-items:center; gap:0.5rem;">
                    ${p.opNumber ? `<span style="background:#ccfbf1; color:#0f766e; font-family:monospace; font-weight:700; font-size:0.75rem; padding:2px 8px; border-radius:6px;">${C.escapeHtml(p.opNumber)}</span>` : ''}
                    <span style="color:#0d9488; font-weight:700; font-size:0.8rem;">Select →</span>
                </div>
            </div>
        `).join('');

        revisitPickerList.querySelectorAll('.revisit-patient-item').forEach(row => {
            row.addEventListener('click', () => {
                const idx = parseInt(row.getAttribute('data-idx'), 10);
                const selected = matches[idx];
                if (selected) {
                    setRegistrationMode('revisit');
                    populatePatientFields(selected);
                    closeRevisitPicker();
                    showToast('Patient Selected', `Loaded ${selected.fullName} (${selected.opNumber || 'Revisit'})`, 'info');
                }
            });
        });
    }

    function openRevisitPicker() {
        if (!revisitPickerModalOverlay) return;
        if (revisitPickerSearchInput) revisitPickerSearchInput.value = '';
        renderRevisitPickerList('');
        revisitPickerModalOverlay.classList.add('active');
        setTimeout(() => revisitPickerSearchInput && revisitPickerSearchInput.focus(), 60);
        C.syncAllFromCloud().then(snap => {
            if (snap && Array.isArray(snap.patients)) {
                cachedDirectoryPatients = snap.patients;
                renderRevisitPickerList(revisitPickerSearchInput ? revisitPickerSearchInput.value : '');
            }
        }).catch(() => {});
    }

    function closeRevisitPicker() {
        if (revisitPickerModalOverlay) revisitPickerModalOverlay.classList.remove('active');
    }

    if (openRevisitPickerBtn) openRevisitPickerBtn.addEventListener('click', openRevisitPicker);
    if (closeRevisitPickerBtn) closeRevisitPickerBtn.addEventListener('click', closeRevisitPicker);
    if (revisitPickerModalOverlay) {
        revisitPickerModalOverlay.addEventListener('click', (e) => {
            if (e.target === revisitPickerModalOverlay) closeRevisitPicker();
        });
    }
    if (revisitPickerSearchInput) {
        revisitPickerSearchInput.addEventListener('input', () => renderRevisitPickerList(revisitPickerSearchInput.value));
    }

    // 3. Custom Charges & Billing Total Calculation
    function getCustomChargesData() {
        const list = [];
        if (!customChargesList) return list;
        customChargesList.querySelectorAll('.custom-charge-row').forEach(row => {
            const titleInput = row.querySelector('.charge-title-input');
            const amtInput = row.querySelector('.charge-amt-input');
            const title = (titleInput ? titleInput.value : '').trim();
            const amount = parseFloat(amtInput ? amtInput.value : 0) || 0;
            if (title || amount > 0) {
                list.push({ title: title || 'Custom Charge', amount });
            }
        });
        return list;
    }

    function addCustomChargeRow(initialTitle = '', initialAmount = '') {
        if (!customChargesList) return;
        const row = document.createElement('div');
        row.className = 'custom-charge-row';
        row.innerHTML = `
            <input type="text" class="charge-title-input" placeholder="Charge Name / Description (e.g. Scaling, Lab Fee)" list="customChargePresetsList" value="${C.escapeHtml(initialTitle)}">
            <input type="number" class="charge-amt-input" min="0" step="any" placeholder="Amount (₹)" value="${initialAmount}">
            <button type="button" class="btn-remove-charge" title="Remove Charge">&times;</button>
        `;
        row.querySelector('.charge-title-input').addEventListener('input', calculateTotal);
        row.querySelector('.charge-amt-input').addEventListener('input', calculateTotal);
        row.querySelector('.btn-remove-charge').addEventListener('click', () => {
            row.remove();
            calculateTotal();
        });
        customChargesList.appendChild(row);
        const titleInput = row.querySelector('.charge-title-input');
        if (!initialTitle && titleInput) titleInput.focus();
        calculateTotal();
    }

    function calculateTotal() {
        const consultation = parseFloat(consultationInput ? consultationInput.value : 0) || 0;
        const treatment = parseFloat(treatmentChargeInput ? treatmentChargeInput.value : 0) || 0;
        const xray = parseFloat(xrayInput ? xrayInput.value : 0) || 0;
        const pharmacy = parseFloat(pharmacyInput ? pharmacyInput.value : 0) || 0;

        let customTotal = 0;
        if (customChargesList) {
            customChargesList.querySelectorAll('.custom-charge-row').forEach(row => {
                const amtInput = row.querySelector('.charge-amt-input');
                if (amtInput) customTotal += (parseFloat(amtInput.value) || 0);
            });
        }

        const total = consultation + treatment + xray + pharmacy + customTotal;
        if (displayTotal) displayTotal.textContent = total.toFixed(2);
        if (totalAmountInput) totalAmountInput.value = total.toFixed(2);
    }

    if (consultationInput) consultationInput.addEventListener('input', calculateTotal);
    if (treatmentChargeInput) treatmentChargeInput.addEventListener('input', calculateTotal);
    if (xrayInput) xrayInput.addEventListener('input', calculateTotal);
    if (pharmacyInput) pharmacyInput.addEventListener('input', calculateTotal);
    if (addCustomChargeBtn) addCustomChargeBtn.addEventListener('click', () => addCustomChargeRow('', ''));

    // Charge dropdown handler
    if (chargeOptionSelect) {
        function applyTreatmentChargeOption(treatName) {
            if (!treatName) return;
            if (treatmentInput) treatmentInput.value = treatName;
            if (treatmentSelect) treatmentSelect.value = treatName;
            if (customTreatmentInput) customTreatmentInput.value = treatName;

            const suggestedFee = C.TREATMENT_SUGGESTED_FEES[treatName];
            if (suggestedFee !== undefined && treatmentChargeInput) {
                treatmentChargeInput.value = suggestedFee;
            }
            if (treatmentChargeInput) treatmentChargeInput.focus();
            calculateTotal();
            showToast('Treatment Selected', `${treatName} - review charge in Treatment Charge`, 'info');
        }

        chargeOptionSelect.addEventListener('change', () => {
            if (chargeOptionSelect.value) applyTreatmentChargeOption(chargeOptionSelect.value);
        });

        if (applyChargeOptionBtn) {
            applyChargeOptionBtn.addEventListener('click', () => {
                if (chargeOptionSelect.value) applyTreatmentChargeOption(chargeOptionSelect.value);
                else showToast('Select Treatment', 'Please choose a treatment name from the dropdown', 'error');
            });
        }
    }

    // Quick Preset Charge Chips
    document.querySelectorAll('.preset-chip').forEach(btn => {
        btn.addEventListener('click', () => {
            const type = btn.getAttribute('data-type');
            const amt = parseFloat(btn.getAttribute('data-amt')) || 0;
            const action = btn.getAttribute('data-action');

            if (action === 'clear') {
                if (consultationInput) consultationInput.value = '';
                if (treatmentChargeInput) treatmentChargeInput.value = '';
                if (treatmentNosInput) treatmentNosInput.value = '1';
                if (xrayInput) xrayInput.value = '';
                if (pharmacyInput) pharmacyInput.value = '';
                if (customChargesList) customChargesList.innerHTML = '';
            } else if (type === 'consultation' && consultationInput) {
                consultationInput.value = amt;
            } else if (type === 'xray' && xrayInput) {
                xrayInput.value = amt;
            } else if (type === 'pharmacy' && pharmacyInput) {
                pharmacyInput.value = amt;
            }
            calculateTotal();
        });
    });

    // Medical History & Doctor Select Handlers
    if (medicalHistorySelect && medicalHistoryInput) {
        medicalHistorySelect.addEventListener('change', () => {
            const sel = medicalHistorySelect.value;
            if (sel === 'Other') {
                medicalHistoryInput.value = '';
                medicalHistoryInput.placeholder = 'Please specify medical condition...';
                medicalHistoryInput.focus();
            } else {
                medicalHistoryInput.value = sel;
            }
        });
    }

    if (doctorSelect && doctorConsultedInput) {
        doctorSelect.addEventListener('change', () => {
            const val = doctorSelect.value;
            if (val === 'Other') {
                if (doctorConsultedGroup) doctorConsultedGroup.style.display = 'flex';
                doctorConsultedInput.value = '';
                doctorConsultedInput.placeholder = 'Type doctor name manually...';
                doctorConsultedInput.focus();
            } else {
                if (doctorConsultedGroup) doctorConsultedGroup.style.display = 'none';
                doctorConsultedInput.value = val;
            }
        });
    }

    // 4. Treatment Picker & Chips (62 treatments)
    if (treatmentInput) {
        function setTreatmentValue(val) {
            if (!val) return;
            treatmentInput.value = val;
            if (treatmentSelect) treatmentSelect.value = val;
            if (customTreatmentInput) customTreatmentInput.value = val;
            if (chargeOptionSelect) chargeOptionSelect.value = val;

            const suggestedFee = C.TREATMENT_SUGGESTED_FEES[val];
            if (suggestedFee !== undefined && treatmentChargeInput) {
                treatmentChargeInput.value = suggestedFee;
                calculateTotal();
            }

            if (regQuickTreatments) {
                regQuickTreatments.querySelectorAll('.treatment-chip').forEach(c => {
                    c.classList.toggle('active', c.getAttribute('data-treatment') === val);
                });
            }
            if (regTreatmentDropdown) regTreatmentDropdown.style.display = 'none';
        }

        if (regQuickTreatments) {
            regQuickTreatments.querySelectorAll('.treatment-chip').forEach(chip => {
                chip.addEventListener('click', (e) => {
                    e.preventDefault();
                    setTreatmentValue(chip.getAttribute('data-treatment'));
                    treatmentInput.focus();
                });
            });
        }

        function filterTreatments(query) {
            if (!regTreatmentDropdown) return;
            const q = (query || '').trim().toLowerCase();
            const matches = C.CLINIC_TREATMENTS.filter(t => !q || t.toLowerCase().includes(q));
            let html = '';

            if (q.length > 0) {
                html += `<div class="treatment-suggest-item custom-option" data-value="${C.escapeHtml(query.trim())}">
                    <span>✨ Use "<strong>${C.escapeHtml(query.trim())}</strong>" (Select Any Option)</span>
                    <span style="font-size:0.75rem;color:#0d9488;font-weight:700;">Select</span>
                </div>`;
            }

            if (matches.length > 0) {
                html += matches.map(t => {
                    let display = C.escapeHtml(t);
                    if (q) {
                        const regex = new RegExp(`(${q.replace(/[-[\]{}()*+?.,\\^$|#\s]/g, '\\$&')})`, 'gi');
                        display = display.replace(regex, '<mark>$1</mark>');
                    }
                    return `<div class="treatment-suggest-item" data-value="${C.escapeHtml(t)}"><span>${display}</span><span style="font-size:0.7rem;color:#0d9488;opacity:0.8;">Select</span></div>`;
                }).join('');
            }

            html += `<div class="treatment-suggest-item" data-value="SELECT ANY OPTION / OTHER">
                <span>➕ Select Any Option / Other Treatment...</span>
                <span style="font-size:0.72rem;color:#0d9488;font-weight:700;">Select</span>
            </div>`;

            regTreatmentDropdown.innerHTML = html;
            regTreatmentDropdown.style.display = 'block';

            regTreatmentDropdown.querySelectorAll('.treatment-suggest-item').forEach(item => {
                item.addEventListener('click', (e) => {
                    e.stopPropagation();
                    setTreatmentValue(item.getAttribute('data-value'));
                });
            });
        }

        treatmentInput.addEventListener('focus', () => filterTreatments(treatmentInput.value));
        treatmentInput.addEventListener('input', () => {
            filterTreatments(treatmentInput.value);
            if (treatmentSelect) treatmentSelect.value = treatmentInput.value;
            if (customTreatmentInput) customTreatmentInput.value = treatmentInput.value;
            if (regQuickTreatments) {
                regQuickTreatments.querySelectorAll('.treatment-chip').forEach(c => {
                    c.classList.toggle('active', c.getAttribute('data-treatment') === treatmentInput.value.trim());
                });
            }
        });

        document.addEventListener('click', (e) => {
            if (regTreatmentDropdown && !treatmentInput.contains(e.target) && !regTreatmentDropdown.contains(e.target)) {
                regTreatmentDropdown.style.display = 'none';
            }
        });
    }

    // 5. Auto-Lookup for Returning Patient OP Number
    let isOpLookupInProgress = false;

    function setAlreadyRegisteredValidation(opNo) {
        if (opNumberInput && opNo) {
            opNumberInput.value = opNo;
            opNumberInput.dataset.autoFilled = 'true';
        }
        if (suggestedOpBadge && opNo) suggestedOpBadge.textContent = opNo;
        if (alreadyRegisteredAlert && opNo) alreadyRegisteredAlert.style.display = 'flex';
    }

    function clearAlreadyRegisteredValidation() {
        if (alreadyRegisteredAlert) alreadyRegisteredAlert.style.display = 'none';
        if (opNumberInput && opNumberInput.dataset.autoFilled === 'true') {
            opNumberInput.value = '';
            delete opNumberInput.dataset.autoFilled;
        }
    }

    async function checkAndFillExistingOpNumber() {
        if (!phoneInput || !opNumberInput) return;
        const nameVal = fullNameInput ? fullNameInput.value.trim().toLowerCase().replace(/\s+/g, ' ') : '';
        const phoneVal = phoneInput.value.trim();
        const phoneDigits = C.digitsOnly(phoneVal);
        const phone10 = C.last10Digits(phoneVal);

        if (phone10.length < 10 && nameVal.length < 2 && !opNumberInput.value) {
            clearAlreadyRegisteredValidation();
            return;
        }

        const matchPatient = (list) => {
            if (!Array.isArray(list)) return null;
            return list.find(p => {
                const c10 = C.last10Digits(p.phone);
                const cName = (p.fullName || p.patientName || p.name || '').toString().trim().toLowerCase().replace(/\s+/g, ' ');
                const cOp = (p.opNumber || '').toString().trim();

                if (phone10.length >= 10 && c10.length >= 10 && phone10 === c10) {
                    if (nameVal.length >= 2) {
                        return cName === nameVal || cName.includes(nameVal) || nameVal.includes(cName);
                    }
                    return true;
                }
                if (opNumberInput.value && cOp && cOp.toLowerCase() === opNumberInput.value.trim().toLowerCase()) {
                    return true;
                }
                if (nameVal.length >= 3 && cName === nameVal && phoneDigits.length >= 6 && C.digitsOnly(p.phone).includes(phoneDigits)) {
                    return true;
                }
                return false;
            });
        };

        const cachedList = C.readJsonStorage(C.STORAGE_KEYS.patients, []);
        const localMatch = matchPatient(cachedList) || matchPatient(cachedDirectoryPatients);
        if (localMatch && localMatch.opNumber) {
            setAlreadyRegisteredValidation(localMatch.opNumber);
            if (fullNameInput && !fullNameInput.value) fullNameInput.value = localMatch.fullName || localMatch.patientName || localMatch.name || '';
            if (addressInput && !addressInput.value && (localMatch.address || localMatch.email)) addressInput.value = localMatch.address || localMatch.email;
            const extractedAge = C.extractAgeFromDob(localMatch.dob, localMatch.age);
            if (ageInput && !ageInput.value && extractedAge) ageInput.value = extractedAge;
            if (genderSelect && !genderSelect.value && localMatch.gender) genderSelect.value = localMatch.gender;
            return;
        }

        if (isOpLookupInProgress || phone10.length < 10) return;
        isOpLookupInProgress = true;
        try {
            const res = await C.fetchWithTimeout(`${SCRIPT_URL}?action=search&query=${encodeURIComponent(phoneDigits)}`, {}, 8000);
            const json = await res.json();
            if (json && json.status === 'success' && Array.isArray(json.data) && json.data.length > 0) {
                const match = matchPatient(json.data);
                if (match) {
                    if (match.opNumber) setAlreadyRegisteredValidation(match.opNumber);
                    if (fullNameInput && !fullNameInput.value) fullNameInput.value = match.fullName || match.patientName || match.name || '';
                    if (addressInput && !addressInput.value && (match.address || match.email)) addressInput.value = match.address || match.email;
                    const extractedAge = C.extractAgeFromDob(match.dob, match.age);
                    if (ageInput && !ageInput.value && extractedAge) ageInput.value = extractedAge;
                    if (genderSelect && !genderSelect.value && match.gender) genderSelect.value = match.gender;
                    C.upsertLocalPatient(match);
                    if (match.opNumber) {
                        showToast('Already Registered Patient', `Recognized patient! Preserving OP: ${match.opNumber}`, 'info');
                    }
                    return;
                }
            }
        } catch (_) {} finally {
            isOpLookupInProgress = false;
        }

        if (!opNumberInput.value) clearAlreadyRegisteredValidation();
    }

    if (fullNameInput) {
        fullNameInput.addEventListener('input', () => {
            if (phoneInput && C.digitsOnly(phoneInput.value).length >= 10) checkAndFillExistingOpNumber();
        });
        fullNameInput.addEventListener('blur', checkAndFillExistingOpNumber);
    }
    if (phoneInput) {
        phoneInput.addEventListener('input', () => {
            if (C.digitsOnly(phoneInput.value).length >= 10) checkAndFillExistingOpNumber();
        });
        phoneInput.addEventListener('blur', checkAndFillExistingOpNumber);
    }

    // Auto-fill from URL query parameters (from Search/Patients Revisit button)
    try {
        const urlParams = new URLSearchParams(window.location.search);
        const urlPhone = urlParams.get('phone') || '';
        const urlOp = urlParams.get('op') || urlParams.get('opNumber') || '';
        const urlName = urlParams.get('name') || '';
        if (urlPhone || urlOp || urlName) {
            setRegistrationMode('revisit');
            if (urlPhone && phoneInput) phoneInput.value = urlPhone;
            if (urlName && fullNameInput) fullNameInput.value = urlName;
            if (urlOp) setAlreadyRegisteredValidation(urlOp);
            setTimeout(checkAndFillExistingOpNumber, 120);
        }
    } catch (_) {}

    // 6. Success Banner
    function showSuccessBanner(patientData, invData, synced) {
        if (!formSuccessBanner) return;
        if (successBannerTitle) {
            successBannerTitle.textContent = `Patient ${patientData.fullName} Registered Successfully!`;
        }
        if (successBannerSubtitle) {
            successBannerSubtitle.textContent = synced
                ? `Official clinical record & invoice saved locally and synced to Google Sheets & Google Drive.`
                : `Saved locally & Invoice generated! Cloud sync will complete automatically when connected.`;
        }
        if (successDetailsChips) {
            successDetailsChips.innerHTML = `
                <div class="success-chip"><strong>Patient:</strong> ${C.escapeHtml(patientData.fullName)}</div>
                <div class="success-chip"><strong>OP No:</strong> ${C.escapeHtml(patientData.opNumber || invData.opNumber || 'N/A')}</div>
                <div class="success-chip"><strong>Phone:</strong> ${C.escapeHtml(patientData.phone)}</div>
                <div class="success-chip"><strong>Invoice No:</strong> ${C.escapeHtml(invData.invoiceNo)}</div>
                <div class="success-chip"><strong>Doctor:</strong> ${C.escapeHtml(patientData.doctorConsulted || 'Attending Doctor')}</div>
                <div class="success-chip"><strong>Total Amount:</strong> ₹${parseFloat(patientData.totalAmount || 0).toFixed(2)} (${C.escapeHtml(patientData.paymentMode || 'Cash')})</div>
            `;
        }
        formSuccessBanner.classList.add('active');
        formSuccessBanner.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    }

    if (bannerViewInvoiceBtn) {
        bannerViewInvoiceBtn.addEventListener('click', () => {
            if (currentInvoiceData) openInvoiceModal(currentInvoiceData);
        });
    }

    function resetRegistrationForm() {
        form.reset();
        calculateTotal();
        if (medicalHistorySelect) medicalHistorySelect.value = '';
        if (medicalHistoryInput) medicalHistoryInput.value = '';
        if (drugAllergiesInput) drugAllergiesInput.value = '';
        if (chiefComplaintInput) chiefComplaintInput.value = '';
        if (treatmentInput) treatmentInput.value = '';
        if (treatmentNosInput) treatmentNosInput.value = '1';
        if (customChargesList) customChargesList.innerHTML = '';
        if (regQuickTreatments) regQuickTreatments.querySelectorAll('.treatment-chip').forEach(c => c.classList.remove('active'));
        if (treatmentSelect) treatmentSelect.value = '';
        if (customTreatmentInput) customTreatmentInput.value = '';
        if (chargeOptionSelect) chargeOptionSelect.value = '';
        if (registrationDateInput) registrationDateInput.value = C.localDateYmd();
        clearAlreadyRegisteredValidation();
        setRegistrationMode('new');
    }

    if (bannerNewPatientBtn) {
        bannerNewPatientBtn.addEventListener('click', () => {
            resetRegistrationForm();
            formSuccessBanner.classList.remove('active');
            if (fullNameInput) fullNameInput.focus();
        });
    }

    // 7. Form Submission (Saves Locally First like Flutter App + Syncs Online)
    form.addEventListener('submit', async (e) => {
        e.preventDefault();
        calculateTotal();

        submitBtn.disabled = true;
        btnText.style.display = 'none';
        btnLoader.style.display = 'block';
        if (formMessage) formMessage.style.display = 'none';

        const formData = new FormData(form);
        const data = Object.fromEntries(formData.entries());
        data.action = 'patientRegistration';

        const now = new Date();
        const pad = (n) => String(n).padStart(2, '0');
        const timePart = `${pad(now.getHours())}:${pad(now.getMinutes())}:${pad(now.getSeconds())}`;
        const selectedDate = (data.registrationDate || (registrationDateInput ? registrationDateInput.value : '')).trim() || C.localDateYmd(now);
        data.timestamp = `${selectedDate} ${timePart}`;
        data.date = selectedDate;
        data.registrationDate = selectedDate;

        data.address = (data.address || '').trim();
        data.email = data.address || data.email || '';
        data.age = (data.age || '').toString().trim();
        if (data.age) data.dob = `${data.age} yrs`;

        // Resolve OP Number across cached directory
        const rawName = (data.fullName || '').trim().toLowerCase().replace(/\s+/g, ' ');
        const rawPhone10 = C.last10Digits(data.phone);
        let existingMatchOp = null;

        if (rawPhone10.length >= 10 || rawName.length >= 2) {
            const allKnown = [...C.readJsonStorage(C.STORAGE_KEYS.patients, []), ...(cachedDirectoryPatients || [])];
            const found = allKnown.find(p => C.samePatientIdentity(p, { fullName: data.fullName, phone: data.phone, opNumber: data.opNumber }));
            if (found && found.opNumber) existingMatchOp = found.opNumber;
        }

        if (!existingMatchOp && opNumberInput && opNumberInput.value.trim()) {
            existingMatchOp = opNumberInput.value.trim();
        }
        if (existingMatchOp) {
            data.opNumber = existingMatchOp;
        } else {
            const randomCode = Math.floor(1000 + Math.random() * 9000);
            const prefix = `${now.getFullYear().toString().slice(-2)}${pad(now.getMonth() + 1)}`;
            data.opNumber = `OP-${prefix}-${randomCode}`;
        }
        if (opNumberInput) opNumberInput.value = data.opNumber;

        // Medical History & Drug Allergies
        const medSelected = medicalHistorySelect ? medicalHistorySelect.value : '';
        const medInputVal = (data.medicalHistory || '').trim();
        data.medicalHistory = medInputVal && medInputVal !== 'None' ? medInputVal : (medSelected && medSelected !== 'None' ? medSelected : '');
        data.drugAllergies = (data.drugAllergies || '').trim();
        if (data.drugAllergies === 'None') data.drugAllergies = '';

        // Chief Complaint & Treatment
        const complaintVal = (data.chiefComplaint || (chiefComplaintInput ? chiefComplaintInput.value : '') || '').trim();
        const selectedTreatment = (treatmentInput && treatmentInput.value.trim())
            ? treatmentInput.value.trim()
            : ((treatmentSelect && treatmentSelect.value) ? treatmentSelect.value.trim() : '');
        data.chiefComplaint = complaintVal;
        data.treatment = selectedTreatment;
        data.diseaseHistory = (complaintVal && selectedTreatment)
            ? `${complaintVal} - ${selectedTreatment}`
            : (complaintVal || selectedTreatment || '');

        // Billing fields
        data.consultationCharge = parseFloat(data.consultationCharge) || 0;
        data.treatmentCharge = parseFloat(treatmentChargeInput ? treatmentChargeInput.value : data.treatmentCharge) || 0;
        data.treatmentNos = parseInt(treatmentNosInput ? treatmentNosInput.value : 1, 10) || 1;
        data.treatmentRate = data.treatmentNos > 0 && data.treatmentCharge > 0
            ? (data.treatmentCharge / data.treatmentNos)
            : data.treatmentCharge;
        data.xrayCharge = parseFloat(data.xrayCharge) || 0;
        data.pharmacyCharge = parseFloat(data.pharmacyCharge) || 0;
        data.customCharges = getCustomChargesData();
        const customTotal = data.customCharges.reduce((sum, item) => sum + (parseFloat(item.amount) || 0), 0);
        const calcTotal = data.consultationCharge + data.treatmentCharge + data.xrayCharge + data.pharmacyCharge + customTotal;
        data.totalAmount = parseFloat(data.totalAmount) || calcTotal;

        let doc = C.cleanDoctor(data.doctorConsulted || '');
        if (!doc && doctorSelect && doctorSelect.value && doctorSelect.value !== 'Other') {
            doc = doctorSelect.value;
        }
        data.doctorConsulted = doc || 'Dr. Jeswin Jose BDS';

        // Generate invoiceNo upfront so local + cloud share the exact same ID
        const datePrefix = selectedDate.replace(/-/g, '');
        const randomSuffix = Math.floor(1000 + Math.random() * 9000);
        data.invoiceNo = `INV-${datePrefix}-${randomSuffix}`;

        let localInvoice = C.normalizeInvoiceRecord({
            invoiceNo: data.invoiceNo,
            timestamp: data.timestamp,
            date: data.date,
            fullName: data.fullName || 'Patient',
            patientName: data.fullName || 'Patient',
            phone: data.phone || '',
            address: data.address || '',
            email: data.email || '',
            age: data.age || '',
            dob: data.dob || '',
            opNumber: data.opNumber || '',
            doctorConsulted: data.doctorConsulted,
            treatment: data.treatment || data.diseaseHistory || '',
            treatmentCharge: data.treatmentCharge,
            treatmentNos: data.treatmentNos,
            treatmentRate: data.treatmentRate,
            consultationCharge: data.consultationCharge,
            xrayCharge: data.xrayCharge,
            pharmacyCharge: data.pharmacyCharge,
            customCharges: data.customCharges,
            totalAmount: data.totalAmount,
            paymentMode: data.paymentMode || 'Cash'
        });

        // Save locally immediately (never lose data or fail to generate invoice!)
        C.upsertLocalPatient(data, localInvoice);

        let syncedOnline = false;
        try {
            const response = await C.fetchWithTimeout(SCRIPT_URL, {
                method: 'POST',
                headers: { 'Content-Type': 'text/plain;charset=utf-8' },
                body: JSON.stringify(data)
            }, 15000);

            const textResponse = await response.text();
            let result = null;
            try { result = JSON.parse(textResponse); } catch (_) {}

            if (result && result.status === 'success') {
                syncedOnline = true;
                const returnedInv = result.invoice || {};
                if (returnedInv.opNumber) data.opNumber = String(returnedInv.opNumber).trim();
                localInvoice = C.normalizeInvoiceRecord({
                    ...localInvoice,
                    invoiceNo: returnedInv.invoiceNo || localInvoice.invoiceNo,
                    opNumber: returnedInv.opNumber || data.opNumber,
                    driveFileUrl: returnedInv.driveFileUrl || '',
                    driveDownloadUrl: returnedInv.driveDownloadUrl || ''
                });
                C.upsertLocalPatient(data, localInvoice);
            }
        } catch (err) {
            console.warn('Cloud sync fallback to local:', err);
        }

        currentInvoiceData = localInvoice;
        showSuccessBanner(data, currentInvoiceData, syncedOnline);

        if (syncedOnline) {
            showToast('Patient Registered & Synced! 🎉', `${data.fullName} • Invoice ${currentInvoiceData.invoiceNo}`, 'success');
            showMessage('Registration / Revisit saved and synced to Google Sheets & Google Drive!', 'success');
        } else {
            showToast('Saved & Invoice Generated ✓', `Saved locally (${currentInvoiceData.invoiceNo}). Cloud sync pending.`, 'info');
            showMessage('Saved locally & Invoice generated! (Google Sheet sync could not complete right now.)', 'success');
        }

        openInvoiceModal(currentInvoiceData);
        resetRegistrationForm();

        submitBtn.disabled = false;
        btnText.style.display = 'block';
        btnLoader.style.display = 'none';
    });

    // 8. Invoice Modal Presentation
    function openInvoiceModal(inv) {
        currentInvoiceData = C.renderInvoiceModalContent(inv, document);
        C.upsertLocalInvoice(currentInvoiceData);
        if (invoiceModalOverlay) invoiceModalOverlay.classList.add('active');
    }

    function closeInvoiceModal() {
        if (invoiceModalOverlay) invoiceModalOverlay.classList.remove('active');
    }

    if (closeInvoiceModalBtn) closeInvoiceModalBtn.addEventListener('click', closeInvoiceModal);
    if (doneInvoiceBtn) doneInvoiceBtn.addEventListener('click', closeInvoiceModal);
    if (invoiceModalOverlay) {
        invoiceModalOverlay.addEventListener('click', (e) => {
            if (e.target === invoiceModalOverlay) closeInvoiceModal();
        });
    }

    if (toggleBwModeBtn && invoicePaper) {
        toggleBwModeBtn.addEventListener('click', () => {
            invoicePaper.classList.toggle('bw-mode');
            toggleBwModeBtn.classList.toggle('active');
            toggleBwModeBtn.innerHTML = invoicePaper.classList.contains('bw-mode')
                ? '<span>🌈</span> Color Mode'
                : '<span>🌓</span> B&amp;W Mode';
        });
    }

    if (printInvoiceBtn) {
        printInvoiceBtn.addEventListener('click', () => {
            if (!currentInvoiceData) return;
            const bwMode = invoicePaper && invoicePaper.classList.contains('bw-mode');
            C.printInvoice(currentInvoiceData, { bwMode });
        });
    }

    if (downloadInvoiceBtn) {
        downloadInvoiceBtn.addEventListener('click', () => {
            if (!currentInvoiceData) return;
            const bwMode = invoicePaper && invoicePaper.classList.contains('bw-mode');
            C.downloadInvoice(currentInvoiceData, { bwMode });
            showToast('Invoice Downloaded', `Saved Invoice ${C.cleanBillNo(currentInvoiceData.invoiceNo)}`, 'success');
        });
    }

    if (shareWhatsappBtn) {
        shareWhatsappBtn.addEventListener('click', () => {
            if (!currentInvoiceData) return;
            C.shareInvoiceWhatsApp(currentInvoiceData);
        });
    }

    let _formMsgTimer = null;
    function showMessage(msg, type) {
        if (!formMessage) return;
        formMessage.textContent = msg;
        formMessage.className = `form-message ${type}`;
        formMessage.style.display = 'block';
        if (_formMsgTimer) clearTimeout(_formMsgTimer);
        _formMsgTimer = setTimeout(() => {
            if (formMessage) formMessage.style.display = 'none';
        }, 5000);
    }
});
