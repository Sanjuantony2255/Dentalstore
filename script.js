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
    const opNumberLabel = document.getElementById('opNumberLabel');
    const manualOpRow = document.getElementById('manualOpRow');
    const manualOpToggle = document.getElementById('manualOpToggle');
    const manualOpHint = document.getElementById('manualOpHint');
    const opLockBadge = document.getElementById('opLockBadge');
    const opLockBadgeText = document.getElementById('opLockBadgeText');
    const registrationDateInput = document.getElementById('registrationDate');
    const genderSelect = document.getElementById('gender');
    const alreadyRegisteredAlert = document.getElementById('alreadyRegisteredAlert');
    const suggestedOpBadge = document.getElementById('suggestedOpBadge');
    const checkPatientBtn = document.getElementById('checkPatientBtn');
    const checkPatientLoader = document.getElementById('checkPatientLoader');
    const checkPatientStatus = document.getElementById('checkPatientStatus');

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
    const advancePaymentInput = document.getElementById('advancePayment');
    const balanceRemainingInput = document.getElementById('balanceRemaining');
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
            if ((phoneInput && phoneInput.value.trim()) || (fullNameInput && fullNameInput.value.trim())) {
                checkAndFillExistingOpNumber();
            }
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
    function syncOpLockState() {
        if (!opNumberInput) return;
        if (isRevisitMode) {
            opNumberInput.readOnly = true;
            opNumberInput.style.background = '#f1f5f9';
            opNumberInput.style.cursor = 'not-allowed';
            if (manualOpRow) manualOpRow.style.display = 'none';
            if (opLockBadge) opLockBadge.style.display = 'flex';
            if (opLockBadgeText) {
                opLockBadgeText.textContent = opNumberInput.value.trim()
                    ? 'Fixed OP Number (locked on Revisit page)'
                    : 'Search & select returning patient to auto-fill fixed OP';
            }
            if (opNumberLabel) opNumberLabel.textContent = 'Fixed OP Number (Locked)';
        } else {
            opNumberInput.readOnly = false;
            opNumberInput.style.background = '';
            opNumberInput.style.cursor = '';
            if (manualOpRow) manualOpRow.style.display = 'flex';
            if (opLockBadge) opLockBadge.style.display = 'none';
            if (opNumberLabel) opNumberLabel.textContent = 'OP Number (Optional / Auto)';
            if (manualOpHint && (!manualOpToggle || !manualOpToggle.checked)) {
                manualOpHint.textContent = 'Unlocked — enter OP Number or leave blank to auto-assign';
            }
        }
    }

    function setRegistrationMode(mode) {
        isRevisitMode = (mode === 'revisit');
        if (modeNewPatientBtn) modeNewPatientBtn.classList.toggle('active', !isRevisitMode);
        if (modeRevisitBtn) modeRevisitBtn.classList.toggle('active', isRevisitMode);
        if (revisitPickerBar) revisitPickerBar.style.display = isRevisitMode ? 'flex' : 'none';
        if (!isRevisitMode) {
            if (alreadyRegisteredAlert) alreadyRegisteredAlert.style.display = 'none';
            if (opNumberInput && opNumberInput.dataset.autoFilled === 'true') {
                opNumberInput.value = '';
                delete opNumberInput.dataset.autoFilled;
            }
        }
        syncOpLockState();
    }

    if (modeNewPatientBtn) modeNewPatientBtn.addEventListener('click', () => setRegistrationMode('new'));
    if (modeRevisitBtn) modeRevisitBtn.addEventListener('click', () => setRegistrationMode('revisit'));
    syncOpLockState();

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
        else clearAlreadyRegisteredValidation();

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
        const consultation = Math.max(0, parseFloat(consultationInput ? consultationInput.value : 0) || 0);
        const treatment = Math.max(0, parseFloat(treatmentChargeInput ? treatmentChargeInput.value : 0) || 0);
        const xray = Math.max(0, parseFloat(xrayInput ? xrayInput.value : 0) || 0);
        const pharmacy = Math.max(0, parseFloat(pharmacyInput ? pharmacyInput.value : 0) || 0);

        let customTotal = 0;
        if (customChargesList) {
            customChargesList.querySelectorAll('.custom-charge-row').forEach(row => {
                const amtInput = row.querySelector('.charge-amt-input');
                if (amtInput) customTotal += Math.max(0, parseFloat(amtInput.value) || 0);
            });
        }

        const total = C.roundMoney(consultation + treatment + xray + pharmacy + customTotal);
        if (displayTotal) displayTotal.textContent = total.toFixed(2);
        if (totalAmountInput) totalAmountInput.value = total.toFixed(2);

        const advRaw = advancePaymentInput ? advancePaymentInput.value.trim() : '';
        const isPendingMode = Boolean(paymentModeSelect && String(paymentModeSelect.value).toLowerCase().includes('pending'));
        let advAmt = 0;
        let balAmt = 0;
        if (advRaw !== '' || isPendingMode) {
            advAmt = C.roundMoney(Math.max(0, parseFloat(advRaw) || 0));
            balAmt = C.roundMoney(Math.max(0, total - advAmt));
        }
        if (balanceRemainingInput) balanceRemainingInput.value = balAmt.toFixed(2);
    }

    if (consultationInput) consultationInput.addEventListener('input', calculateTotal);
    if (treatmentChargeInput) treatmentChargeInput.addEventListener('input', calculateTotal);
    if (advancePaymentInput) advancePaymentInput.addEventListener('input', calculateTotal);
    if (paymentModeSelect) paymentModeSelect.addEventListener('change', calculateTotal);
    if (treatmentNosInput) {
        treatmentNosInput.addEventListener('input', () => {
            if (treatmentNosInput.value !== '' && parseInt(treatmentNosInput.value, 10) < 1) {
                treatmentNosInput.value = '1';
            }
            calculateTotal();
        });
    }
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
                if (advancePaymentInput) advancePaymentInput.value = '';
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

    // 5. Auto-Lookup & Explicit Check for Existing Patient (from Google Sheet)
    let isOpLookupInProgress = false;

    function setCheckPatientStatus(msg, type = 'info') {
        if (!checkPatientStatus) return;
        if (!msg) {
            checkPatientStatus.style.display = 'none';
            checkPatientStatus.textContent = '';
            checkPatientStatus.className = 'check-patient-status';
            return;
        }
        checkPatientStatus.textContent = msg;
        checkPatientStatus.className = `check-patient-status ${type}`;
        checkPatientStatus.style.display = 'flex';
    }

    function setAlreadyRegisteredValidation(opNo) {
        if (opNumberInput && opNo) {
            const userTypedOwnOp = !isRevisitMode && opNumberInput.value.trim() && opNumberInput.dataset.autoFilled !== 'true';
            if (!userTypedOwnOp) {
                opNumberInput.value = opNo;
                opNumberInput.dataset.autoFilled = 'true';
            }
        }
        if (suggestedOpBadge && opNo) suggestedOpBadge.textContent = opNo;
        if (alreadyRegisteredAlert && opNo) alreadyRegisteredAlert.style.display = 'flex';
        syncOpLockState();
    }

    function clearAlreadyRegisteredValidation() {
        if (alreadyRegisteredAlert) alreadyRegisteredAlert.style.display = 'none';
        if (opNumberInput && opNumberInput.dataset.autoFilled === 'true') {
            opNumberInput.value = '';
            delete opNumberInput.dataset.autoFilled;
        }
        syncOpLockState();
    }

    function normalizePersonName(val) {
        return String(val || '').trim().toLowerCase().replace(/\s+/g, ' ');
    }

    function findBestMatchingPatient(list, rawName, rawPhone, rawOp, { requireNameAndPhone = false } = {}) {
        if (!Array.isArray(list) || list.length === 0) return null;
        const nameVal = normalizePersonName(rawName);
        const phoneDigits = C.digitsOnly(rawPhone);
        const phone10 = C.last10Digits(rawPhone);
        const opVal = String(rawOp || '').trim().toLowerCase();

        const candidates = [];
        for (const p of list) {
            if (!p) continue;
            const cOp = String(p.opNumber || '').trim();
            const cName = normalizePersonName(p.fullName || p.patientName || p.name);
            const cDigits = C.digitsOnly(p.phone);
            const c10 = C.last10Digits(p.phone);

            const phoneMatches = Boolean(
                (phone10.length >= 10 && c10.length >= 10 && phone10 === c10) ||
                (phoneDigits.length >= 6 && cDigits.length >= 6 && (cDigits === phoneDigits || cDigits.endsWith(phoneDigits) || phoneDigits.endsWith(cDigits)))
            );
            const exactName = Boolean(nameVal && cName && cName === nameVal);
            const partialName = Boolean(nameVal.length >= 2 && cName && (cName.includes(nameVal) || nameVal.includes(cName)));
            const opKey = C.normalizeOpKey(opVal);
            const cOpKey = C.normalizeOpKey(cOp);
            const opMatches = Boolean(opVal && cOp && (cOp.toLowerCase() === opVal || (opKey.length >= 2 && cOpKey === opKey)));

            let score = 0;
            if (requireNameAndPhone) {
                if (!(phoneMatches && (exactName || partialName))) continue;
                score = exactName ? 100 : 50;
            } else {
                if (opMatches) score = 120;
                else if (phoneMatches && exactName) score = 100;
                else if (phoneMatches && partialName) score = 70;
                else if (phoneMatches && nameVal.length < 2) score = 40;
                else continue;
            }

            if (cOp) score += 20;
            if (p.address || p.email) score += 10;
            if (C.extractAgeFromDob(p.dob, p.age)) score += 10;
            candidates.push({ patient: p, score });
        }

        if (candidates.length === 0) return null;
        candidates.sort((a, b) => b.score - a.score);

        // Merge non-empty OP, age, address, gender across matching candidates/visits so older partial rows still fill everything
        const best = { ...candidates[0].patient };
        const pool = [];
        for (const c of candidates) {
            pool.push(c.patient);
            if (Array.isArray(c.patient.visits)) pool.push(...c.patient.visits);
        }

        for (const item of pool) {
            if (!item) continue;
            if (!best.opNumber && item.opNumber) best.opNumber = String(item.opNumber).trim();
            if (!best.address && (item.address || item.email)) best.address = String(item.address || item.email).trim();
            if (!best.email && (item.email || item.address)) best.email = String(item.email || item.address).trim();
            if (!C.extractAgeFromDob(best.dob, best.age)) {
                const altAge = C.extractAgeFromDob(item.dob, item.age);
                if (altAge) {
                    best.age = altAge;
                    best.dob = item.dob || `${altAge} yrs`;
                }
            }
            if ((!best.gender || best.gender === 'Not Specified') && item.gender) best.gender = item.gender;
        }
        return best;
    }

    function applyMatchedPatientFields(match, { overwrite = false } = {}) {
        if (!match) return { hasOp: false, hasAge: false, hasAddr: false };
        if (match.opNumber) {
            setAlreadyRegisteredValidation(match.opNumber);
        } else if (overwrite) {
            clearAlreadyRegisteredValidation();
        }
        if (fullNameInput && (overwrite || !fullNameInput.value.trim()) && (match.fullName || match.patientName || match.name)) {
            fullNameInput.value = match.fullName || match.patientName || match.name;
        }
        const addrVal = String(match.address || match.email || '').trim();
        if (addressInput && addrVal && (overwrite || !addressInput.value.trim())) {
            addressInput.value = addrVal;
        }
        const extractedAge = C.extractAgeFromDob(match.dob, match.age);
        if (ageInput && extractedAge && (overwrite || !ageInput.value.trim())) {
            ageInput.value = extractedAge;
        }
        if (genderSelect && match.gender && (overwrite || !genderSelect.value)) {
            const gLow = String(match.gender).toLowerCase();
            if (gLow.startsWith('m')) genderSelect.value = 'Male';
            else if (gLow.startsWith('f')) genderSelect.value = 'Female';
            else if (gLow === 'other') genderSelect.value = 'Other';
        }
        return {
            hasOp: Boolean(match.opNumber),
            hasAge: Boolean(extractedAge),
            hasAddr: Boolean(addrVal)
        };
    }

    async function lookupPatientFromSheet(rawName, rawPhone, rawOp, { requireNameAndPhone = false, forceCloud = false } = {}) {
        const phoneDigits = C.digitsOnly(rawPhone);
        const queryStr = phoneDigits || rawName.trim() || rawOp.trim();

        let cloudPool = [];
        if (forceCloud) {
            const [syncRes, searchRes] = await Promise.allSettled([
                C.syncAllFromCloud({ force: true }),
                queryStr
                    ? C.fetchWithTimeout(`${SCRIPT_URL}?action=search&query=${encodeURIComponent(queryStr)}`, {}, 10000).then(r => r.json())
                    : Promise.resolve(null)
            ]);
            if (syncRes.status === 'fulfilled' && syncRes.value && Array.isArray(syncRes.value.patients)) {
                cachedDirectoryPatients = syncRes.value.patients;
                cloudPool.push(...syncRes.value.patients);
            }
            if (searchRes.status === 'fulfilled' && searchRes.value && searchRes.value.status === 'success' && Array.isArray(searchRes.value.data)) {
                cloudPool.push(...searchRes.value.data);
            }
        } else {
            const cachedList = C.readJsonStorage(C.STORAGE_KEYS.patients, []);
            const localMatch = findBestMatchingPatient([...cachedList, ...(cachedDirectoryPatients || [])], rawName, rawPhone, rawOp, { requireNameAndPhone });
            if (localMatch && localMatch.opNumber && localMatch.address && C.extractAgeFromDob(localMatch.dob, localMatch.age)) {
                return localMatch;
            }
            if (localMatch) cloudPool.push(localMatch);

            if (C.last10Digits(rawPhone).length >= 10) {
                const res = await C.fetchWithTimeout(`${SCRIPT_URL}?action=search&query=${encodeURIComponent(phoneDigits)}`, {}, 8000);
                const json = await res.json();
                if (json && json.status === 'success' && Array.isArray(json.data)) {
                    cloudPool.push(...json.data);
                }
            }
        }

        const cachedFallback = C.readJsonStorage(C.STORAGE_KEYS.patients, []);
        const combined = [...cloudPool, ...(cachedDirectoryPatients || []), ...cachedFallback];
        return findBestMatchingPatient(combined, rawName, rawPhone, rawOp, { requireNameAndPhone });
    }

    async function handleCheckPatientClick() {
        const rawName = fullNameInput ? fullNameInput.value.trim() : '';
        const rawPhone = phoneInput ? phoneInput.value.trim() : '';
        const rawOp = opNumberInput ? opNumberInput.value.trim() : '';
        const phoneDigits = C.digitsOnly(rawPhone);
        const opOnlyLookup = Boolean(rawOp.length >= 3 && rawName.length === 0 && phoneDigits.length === 0);

        if (!opOnlyLookup && (rawName.length < 2 || phoneDigits.length < 6)) {
            setCheckPatientStatus('Please enter both Full Name and Phone Number (or OP Number) first to check the patient.', 'warning');
            showToast('Enter Name & Phone', 'Please type Full Name and Phone Number (or OP Number) before checking.', 'error');
            if (rawName.length < 2 && fullNameInput) fullNameInput.focus();
            else if (phoneInput) phoneInput.focus();
            return;
        }

        if (checkPatientBtn) checkPatientBtn.disabled = true;
        if (checkPatientLoader) checkPatientLoader.style.display = 'inline-block';
        setCheckPatientStatus('Checking Google Sheet for matching patient record...', 'loading');

        try {
            const match = await lookupPatientFromSheet(rawName, rawPhone, rawOp, {
                requireNameAndPhone: !opOnlyLookup,
                forceCloud: true
            });

            if (match) {
                setRegistrationMode('revisit');
                if (phoneInput && !phoneInput.value.trim() && match.phone) {
                    phoneInput.value = match.phone;
                }
                const filled = applyMatchedPatientFields(match, { overwrite: true });
                const filledParts = [];
                if (filled.hasOp) filledParts.push(`OP No: ${match.opNumber}`);
                if (filled.hasAge) filledParts.push(`Age: ${ageInput.value}`);
                if (filled.hasAddr) filledParts.push('Address');
                const detailMsg = filledParts.length > 0
                    ? `Auto-filled ${filledParts.join(' • ')}.`
                    : 'No OP Number, Age, or Address recorded in sheet yet.';
                const opNote = filled.hasOp ? '' : ' (No OP Number in sheet yet)';
                setCheckPatientStatus(`✓ Existing Patient Found: ${match.fullName || rawName}${opNote}. ${detailMsg}`, 'found');
                showToast('Existing Patient Found ✓', `${match.fullName || rawName} • ${detailMsg}`, 'success');
            } else {
                clearAlreadyRegisteredValidation();
                setCheckPatientStatus('ℹ️ Not an existing patient — no matching record found in Google Sheet for this Name & Phone Number.', 'not-found');
                showToast('New Patient', 'No existing patient found in sheet matching this Name & Phone Number.', 'info');
            }
        } catch (err) {
            setCheckPatientStatus('⚠️ Could not reach Google Sheet right now. Checked cached records instead.', 'warning');
            showToast('Sheet Check Notice', 'Could not connect to Google Sheet. Please check internet connection.', 'error');
        } finally {
            if (checkPatientBtn) checkPatientBtn.disabled = false;
            if (checkPatientLoader) checkPatientLoader.style.display = 'none';
        }
    }

    if (checkPatientBtn) {
        checkPatientBtn.addEventListener('click', handleCheckPatientClick);
    }

    async function checkAndFillExistingOpNumber() {
        if (!phoneInput || !opNumberInput) return;
        const nameVal = normalizePersonName(fullNameInput ? fullNameInput.value : '');
        const phoneVal = phoneInput.value.trim();
        const phone10 = C.last10Digits(phoneVal);

        if (!isRevisitMode && (nameVal.length < 2 || phone10.length < 10)) {
            clearAlreadyRegisteredValidation();
            return;
        }
        if (isRevisitMode && phone10.length < 10 && nameVal.length < 2 && !opNumberInput.value) {
            clearAlreadyRegisteredValidation();
            return;
        }
        if (isOpLookupInProgress) return;
        isOpLookupInProgress = true;
        try {
            const match = await lookupPatientFromSheet(fullNameInput ? fullNameInput.value : '', phoneVal, opNumberInput.value, {
                requireNameAndPhone: !isRevisitMode,
                forceCloud: false
            });
            if (match) {
                // On Registration page, only match exact full name + phone so family members sharing a phone are not confused.
                if (!isRevisitMode) {
                    const mName = normalizePersonName(match.fullName || match.patientName || match.name);
                    if (mName !== nameVal) {
                        clearAlreadyRegisteredValidation();
                        return;
                    }
                }
                const hadOp = Boolean(opNumberInput.value);
                applyMatchedPatientFields(match, { overwrite: isRevisitMode });
                if (match.opNumber && !hadOp) {
                    showToast('Already Registered Patient', `Recognized patient! Preserving OP: ${match.opNumber}`, 'info');
                }
                return;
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
    if (opNumberInput) {
        opNumberInput.addEventListener('input', () => {
            if (isRevisitMode) return;
            delete opNumberInput.dataset.autoFilled;
            if (manualOpToggle && opNumberInput.value.trim()) {
                manualOpToggle.checked = true;
                if (manualOpHint) manualOpHint.textContent = 'Manual OP will be saved & fixed for this patient';
            }
        });
        opNumberInput.addEventListener('blur', () => {
            if (isRevisitMode) return;
            if (manualOpToggle && manualOpToggle.checked && !isRevisitMode) return;
            if (opNumberInput.value.trim().length >= 3 && (!phoneInput || C.digitsOnly(phoneInput.value).length < 10)) {
                checkAndFillExistingOpNumber();
            }
        });
    }
    if (manualOpToggle && opNumberInput) {
        manualOpToggle.addEventListener('change', () => {
            if (isRevisitMode) {
                manualOpToggle.checked = false;
                syncOpLockState();
                return;
            }
            if (manualOpToggle.checked) {
                delete opNumberInput.dataset.autoFilled;
                opNumberInput.readOnly = false;
                if (manualOpHint) manualOpHint.textContent = 'Type custom OP (e.g. OP-101)';
                opNumberInput.focus();
            } else {
                if (manualOpHint) manualOpHint.textContent = 'Unlocked — enter OP Number or leave blank to auto-assign';
            }
        });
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
                ${(parseFloat(patientData.advancePayment || 0) > 0 || parseFloat(patientData.balanceRemaining || 0) > 0) ? `
                <div class="success-chip"><strong>Advance Paid:</strong> ₹${parseFloat(patientData.advancePayment || 0).toFixed(2)}</div>
                <div class="success-chip"><strong>Balance Remaining:</strong> ₹${parseFloat(patientData.balanceRemaining || 0).toFixed(2)}</div>` : ''}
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
        if (advancePaymentInput) advancePaymentInput.value = '';
        if (balanceRemainingInput) balanceRemainingInput.value = '0.00';
        if (registrationDateInput) registrationDateInput.value = C.localDateYmd();
        clearAlreadyRegisteredValidation();
        if (manualOpToggle) manualOpToggle.checked = false;
        if (manualOpHint) manualOpHint.textContent = 'Unlocked — enter OP Number or leave blank to auto-assign';
        setCheckPatientStatus('');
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

        // Resolve OP Number enforcing uniqueness per customer and preserving fixed OP for existing customers
        const rawName = (data.fullName || '').trim().toLowerCase().replace(/\s+/g, ' ');
        const rawPhone10 = C.last10Digits(data.phone);
        const enteredOp = opNumberInput ? opNumberInput.value.trim() : '';
        const wasAutoFilledOp = Boolean(opNumberInput && opNumberInput.dataset.autoFilled === 'true');
        const allKnown = [...C.readJsonStorage(C.STORAGE_KEYS.patients, []), ...(cachedDirectoryPatients || [])];

        let matchedPatient = null;
        if (rawPhone10.length >= 10 || rawName.length >= 2) {
            matchedPatient = allKnown.find(p => {
                if (!isRevisitMode && enteredOp && !wasAutoFilledOp && p.opNumber) {
                    const pOpKey = C.normalizeOpKey(p.opNumber);
                    const eOpKey = C.normalizeOpKey(enteredOp);
                    if (pOpKey && eOpKey && pOpKey !== eOpKey && normalizePersonName(p.fullName || p.name) !== rawName) {
                        return false;
                    }
                }
                return C.samePatientIdentity(p, { fullName: data.fullName, phone: data.phone });
            });
        }

        if (enteredOp) {
            const normEnteredOp = enteredOp.toLowerCase().replace(/[^a-z0-9]/g, '');
            const opOwner = allKnown.find(p => {
                const pOp = String(p.opNumber || '').trim();
                if (!pOp) return false;
                return pOp.toLowerCase() === enteredOp.toLowerCase() ||
                    (normEnteredOp.length >= 2 && pOp.toLowerCase().replace(/[^a-z0-9]/g, '') === normEnteredOp);
            });
            if (opOwner && !C.samePatientIdentity(opOwner, { fullName: data.fullName, phone: data.phone })) {
                const ownerName = opOwner.fullName || opOwner.name || 'another patient';
                showToast('Duplicate OP Number', `OP "${enteredOp}" is already assigned to ${ownerName}. OP Number must be unique per customer.`, 'error');
                showMessage(`OP Number "${enteredOp}" already belongs to ${ownerName}. Please enter a unique OP Number.`, 'error');
                submitBtn.disabled = false;
                btnText.style.display = 'block';
                btnLoader.style.display = 'none';
                return;
            }
            if (!matchedPatient && opOwner) matchedPatient = opOwner;
        }

        if (matchedPatient && matchedPatient.opNumber) {
            data.opNumber = String(matchedPatient.opNumber).trim();
        } else if (enteredOp) {
            data.opNumber = enteredOp;
        } else {
            const usedOps = new Set(allKnown.map(p => String(p.opNumber || '').trim().toLowerCase()).filter(Boolean));
            const prefix = `${now.getFullYear().toString().slice(-2)}${pad(now.getMonth() + 1)}`;
            const baseCode = Math.floor(1000 + Math.random() * 9000);
            let chosenOp = '';
            for (let attempt = 0; attempt < 50; attempt++) {
                const cand = `OP-${prefix}-${baseCode + attempt}`;
                if (!usedOps.has(cand.toLowerCase())) {
                    chosenOp = cand;
                    break;
                }
            }
            data.opNumber = chosenOp || `OP-${prefix}-${Date.now().toString().slice(-5)}`;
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
        data.consultationCharge = C.roundMoney(Math.max(0, parseFloat(data.consultationCharge) || 0));
        data.treatmentCharge = C.roundMoney(Math.max(0, parseFloat(treatmentChargeInput ? treatmentChargeInput.value : data.treatmentCharge) || 0));
        data.treatmentNos = Math.max(1, parseInt(treatmentNosInput ? treatmentNosInput.value : 1, 10) || 1);
        data.treatmentRate = data.treatmentNos > 0 && data.treatmentCharge > 0
            ? C.roundMoney(data.treatmentCharge / data.treatmentNos)
            : data.treatmentCharge;
        data.xrayCharge = C.roundMoney(Math.max(0, parseFloat(data.xrayCharge) || 0));
        data.pharmacyCharge = C.roundMoney(Math.max(0, parseFloat(data.pharmacyCharge) || 0));
        data.customCharges = getCustomChargesData();
        const customTotal = C.roundMoney(data.customCharges.reduce((sum, item) => sum + Math.max(0, parseFloat(item.amount) || 0), 0));
        const calcTotal = C.roundMoney(data.consultationCharge + data.treatmentCharge + data.xrayCharge + data.pharmacyCharge + customTotal);
        data.totalAmount = calcTotal;

        const advRawSubmit = advancePaymentInput ? advancePaymentInput.value.trim() : '';
        const isPendingSubmit = String(data.paymentMode || '').toLowerCase().includes('pending');
        if (advRawSubmit !== '' || isPendingSubmit) {
            data.advancePayment = C.roundMoney(Math.max(0, parseFloat(advRawSubmit) || 0));
            data.balanceRemaining = C.roundMoney(Math.max(0, calcTotal - data.advancePayment));
        } else {
            data.advancePayment = 0;
            data.balanceRemaining = 0;
        }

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
            advancePayment: data.advancePayment,
            balanceRemaining: data.balanceRemaining,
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
                const finalOp = (matchedPatient && matchedPatient.opNumber)
                    ? String(matchedPatient.opNumber).trim()
                    : ((!wasAutoFilledOp && enteredOp)
                        ? enteredOp
                        : ((returnedInv.opNumber && String(returnedInv.opNumber).trim()) || data.opNumber));
                data.opNumber = finalOp;
                localInvoice = C.normalizeInvoiceRecord({
                    ...localInvoice,
                    invoiceNo: returnedInv.invoiceNo || localInvoice.invoiceNo,
                    opNumber: finalOp,
                    driveFileUrl: returnedInv.driveFileUrl || '',
                    driveDownloadUrl: returnedInv.driveDownloadUrl || ''
                });
                C.upsertLocalPatient(data, localInvoice);
                cachedDirectoryPatients = C.getCachedSnapshot().patients || cachedDirectoryPatients;
            }
        } catch (err) {
            console.warn('Cloud sync fallback to local:', err);
        }

        if (!syncedOnline) {
            C.queuePendingRegistration(data);
            cachedDirectoryPatients = C.getCachedSnapshot().patients || cachedDirectoryPatients;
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
