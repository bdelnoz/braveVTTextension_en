/**
 * ============================================================================
 * Filename       : content-widget.js
 * Author         : Bruno DELNOZ
 * Email          : bruno.delnoz@protonmail.com
 * Full path      : /mnt/data2_78g/Security/scripts/Projects_web/braveVTTextension_en/content-widget.js
 * Target usage   : Floating widget for Whisper STT with audio recording and transcription
 * Version        : v3.1.0
 * Date           : 2025-12-18
 *
 * CHANGELOG:
 * -----------
 * v3.1.0 - 2025-12-18
 *   [+] FIXED: All UTF-8 emoji encoding issues resolved
 *   [+] Version alignment across entire project
 *   [*] No functional changes - pure maintenance release
 *
 * v3.0.4 - 2025-11-07
 *   [+] FIXED: Double audio processing eliminated
 *   [+] FIXED: Prevent multiple simultaneous transcriptions
 *   [+] Added: Debounce mechanism for silence detection
 *   [+] Added: Recording state lock to prevent overlaps
 *   [+] Added: Better status management during processing
 *   [+] Optimized: Silence detection threshold increased
 *   [+] Optimized: Reduced CHECK_INTERVAL for better responsiveness
 *
 * v3.0.3 - 2025-11-02
 *   - FIXED: Minimized micro now draggable pico bello! 🎤 🎤
 *   - FIXED: Click on minimized micro to expand works!
 *   - Widget even more compact (see CSS)
 *   - Everything works perfectly now!
 *
 * v3.0.2 - 2025-11-02
 *   - FIXED: Widget drag working
 *
 * v3.0.1 - 2025-11-02
 *   - FIXED: Text insertion with focus tracking
 *
 * v3.0.0 - 2025-11-01
 *   - Initial floating widget version
 * ============================================================================
 */

// ============================================================================
// CONFIGURATION & CONSTANTS
// ============================================================================

console.log('[Whisper Widget v3.1.0] Loading with UTF-8 fix...');

const WHISPER_URL = 'http://127.0.0.1:8080';
const SILENCE_THRESHOLD = 0.02; // Increased from 0.01 for better detection
const CHECK_INTERVAL = 150; // Increased from 100ms for less aggressive checking
const MIN_RECORDING_DURATION = 1000; // Minimum 1 second recording
const DEBOUNCE_DELAY = 500; // Debounce for silence detection

// ============================================================================
// WIDGET STATE MANAGEMENT
// ============================================================================

let isRecording = false;
let isProcessing = false; // NEW: Prevent double processing
let mediaRecorder = null;
let audioChunks = [];
let audioContext = null;
let analyser = null;
let silenceCheckInterval = null;
let lastSoundTime = Date.now();
let isMinimized = false;
let isDragging = false;
let dragOffsetX = 0;
let dragOffsetY = 0;
let recordingStartTime = 0; // NEW: Track recording start
let silenceDebounceTimer = null; // NEW: Debounce timer

// Focus tracking for text insertion
let lastFocusedElement = null;

// ============================================================================
// FOCUS TRACKING LISTENERS
// ============================================================================

document.addEventListener('focusin', (e) => {
    if (e.target && (
        e.target.tagName === 'INPUT' ||
        e.target.tagName === 'TEXTAREA' ||
        e.target.isContentEditable
    )) {
        lastFocusedElement = e.target;
        console.log('[Whisper Widget] Focus tracked:', e.target.tagName);
    }
}, true);

document.addEventListener('click', (e) => {
    if (e.target && (
        e.target.tagName === 'INPUT' ||
        e.target.tagName === 'TEXTAREA' ||
        e.target.isContentEditable
    )) {
        lastFocusedElement = e.target;
        console.log('[Whisper Widget] Click tracked:', e.target.tagName);
    }
}, true);

// ============================================================================
// CREATE WIDGET UI
// ============================================================================

function createWidget() {
    // Check if widget already exists
    if (document.getElementById('whisper-widget')) {
        console.log('[Whisper Widget] Widget already exists, skipping creation');
        return;
    }

    const widget = document.createElement('div');
    widget.id = 'whisper-widget';
    widget.innerHTML = `
    <div id="whisper-widget-header">
        <span id="whisper-widget-title">🎤 Whisper STT</span>
        <div id="whisper-widget-controls">
            <button id="whisper-widget-minimize" title="Minimize">−</button>
        </div>
    </div>
    <div id="whisper-widget-content">
        <div id="whisper-widget-status">🔍 Checking connection...</div>
        
        <div id="whisper-widget-model-section">
            <label>🤖 Model:</label>
            <select id="whisper-widget-model">
                <option value="">Loading...</option>
            </select>
        </div>
        
        <div id="whisper-widget-language-section">
            <label>🗣 Language:</label>
            <select id="whisper-widget-language">
                <option value="auto">Auto-detection</option>
                <option value="fr" selected>French</option>
                <option value="en">English</option>
                <option value="es">Spanish</option>
                <option value="de">German</option>
                <option value="it">Italian</option>
                <option value="pt">Portuguese</option>
                <option value="nl">Dutch</option>
                <option value="ar">Arabic</option>
            </select>
        </div>
        
        <div id="whisper-widget-delay-section">
            <label>⏱️ Silence auto-stop:</label>
            <select id="whisper-widget-delay">
                <option value="3000">3 seconds</option>
                <option value="5000" selected>5 seconds</option>
                <option value="7000">7 seconds</option>
                <option value="10000">10 seconds</option>
                <option value="15000">15 seconds</option>
                <option value="20000">20 seconds</option>
                <option value="30000">30 seconds</option>
            </select>
        </div>
        
        <button id="whisper-widget-record" disabled>🎤 START RECORDING</button>
        
        <div id="whisper-widget-recording-indicator">
            <span class="dot"></span>
            <span>RECORDING IN PROGRESS</span>
        </div>
    </div>
    `;

    document.body.appendChild(widget);

    loadPreferences();
    setupEventListeners();
    checkServerStatus();
    
    // Check server status periodically
    setInterval(checkServerStatus, 5000); // Increased interval
    
    loadAvailableModels();

    console.log('[Whisper Widget v3.1.0] Widget created successfully');
}

// ============================================================================
// EVENT LISTENERS SETUP
// ============================================================================

function setupEventListeners() {
    const widget = document.getElementById('whisper-widget');
    const header = document.getElementById('whisper-widget-header');

    // Minimize button
    document.getElementById('whisper-widget-minimize').addEventListener('click', (e) => {
        e.stopPropagation();
        toggleMinimize();
    });

    // Record button with processing check
    document.getElementById('whisper-widget-record').addEventListener('click', (e) => {
        if (!isProcessing) { // NEW: Check if not processing
            toggleRecording();
        } else {
            console.log('[Whisper Widget] Already processing, ignoring click');
        }
    });

    // Model selector
    document.getElementById('whisper-widget-model').addEventListener('change', handleModelChange);

    // Language selector
    document.getElementById('whisper-widget-language').addEventListener('change', savePreferences);

    // Delay selector
    document.getElementById('whisper-widget-delay').addEventListener('change', savePreferences);

    // Drag functionality
    setupDragFunctionality(widget, header);
    
    restorePosition();
}

// ============================================================================
// DRAG FUNCTIONALITY
// ============================================================================

function setupDragFunctionality(widget, header) {
    header.style.cursor = 'grab';

    // Click on minimized widget to expand
    widget.addEventListener('click', (e) => {
        if (isMinimized && !isDragging) {
            toggleMinimize();
        }
    });

    // Mouse down (start drag)
    const startDrag = (e) => {
        if (e.target.id === 'whisper-widget-minimize' ||
            e.target.closest('#whisper-widget-minimize')) {
            return;
        }

        isDragging = true;

        if (isMinimized) {
            widget.style.cursor = 'grabbing';
        } else {
            header.style.cursor = 'grabbing';
        }

        const rect = widget.getBoundingClientRect();
        dragOffsetX = e.clientX - rect.left;
        dragOffsetY = e.clientY - rect.top;

        console.log('[Whisper Widget] Drag started');
        e.preventDefault();
        e.stopPropagation();
    };

    // Mouse down listeners
    header.addEventListener('mousedown', startDrag);
    widget.addEventListener('mousedown', (e) => {
        if (isMinimized) {
            startDrag(e);
        }
    });

    // Mouse move (dragging)
    document.addEventListener('mousemove', (e) => {
        if (!isDragging) return;

        e.preventDefault();

        const newX = e.clientX - dragOffsetX;
        const newY = e.clientY - dragOffsetY;

        widget.style.left = newX + 'px';
        widget.style.top = newY + 'px';
        widget.style.right = 'auto';
        widget.style.bottom = 'auto';
    });

    // Mouse up (stop drag)
    document.addEventListener('mouseup', () => {
        if (isDragging) {
            setTimeout(() => {
                isDragging = false;
            }, 100);

            if (isMinimized) {
                widget.style.cursor = 'grab';
            } else {
                header.style.cursor = 'grab';
            }
            savePosition();
            console.log('[Whisper Widget] Drag stopped');
        }
    });
}

// ============================================================================
// SERVER STATUS CHECK
// ============================================================================

async function checkServerStatus() {
    if (isProcessing) {
        console.log('[Whisper Widget] Processing in progress, skipping status check');
        return;
    }

    try {
        const response = await fetch(`${WHISPER_URL}/health`, { 
            method: 'GET',
            signal: AbortSignal.timeout(2000) // 2 second timeout
        });
        
        if (response.ok) {
            updateServerStatus(true);
        } else {
            updateServerStatus(false);
        }
    } catch (error) {
        console.error('[Whisper Widget] Server check failed:', error);
        updateServerStatus(false);
    }
}

function updateServerStatus(connected) {
    const statusElement = document.getElementById('whisper-widget-status');
    const recordButton = document.getElementById('whisper-widget-record');
    
    if (!isProcessing) { // Don't update if processing
        if (connected) {
            statusElement.textContent = '✅ Connected';
            statusElement.className = 'connected';
            recordButton.disabled = false;
        } else {
            statusElement.textContent = '❌ Disconnected';
            statusElement.className = 'disconnected';
            recordButton.disabled = true;
        }
    }
}

// ============================================================================
// MODEL MANAGEMENT WITH NATIVE HOST
// ============================================================================

async function loadAvailableModels() {
    try {
        console.log('[Whisper Widget] Loading available models...');
        
        // Try to communicate with Native Host
        chrome.runtime.sendMessage(
            { type: 'NATIVE_MESSAGE', data: { action: 'list_models' } },
            (response) => {
                if (chrome.runtime.lastError) {
                    console.error('[Whisper Widget] Native Host error:', chrome.runtime.lastError);
                    loadDefaultModels();
                    return;
                }
                
                if (response && response.models) {
                    updateModelList(response.models, response.current);
                } else {
                    loadDefaultModels();
                }
            }
        );
    } catch (error) {
        console.error('[Whisper Widget] Model loading error:', error);
        loadDefaultModels();
    }
}

function loadDefaultModels() {
    const defaultModels = [
        'ggml-tiny.bin',
        'ggml-base.bin',
        'ggml-small.bin',
        'ggml-medium.bin',
        'ggml-large-v3.bin'
    ];
    updateModelList(defaultModels, 'ggml-medium.bin');
}

function updateModelList(models, currentModel) {
    const select = document.getElementById('whisper-widget-model');
    select.innerHTML = '';
    
    models.forEach(model => {
        const option = document.createElement('option');
        option.value = model;
        option.textContent = model.replace('ggml-', '').replace('.bin', '').toUpperCase();
        if (model === currentModel) {
            option.selected = true;
        }
        select.appendChild(option);
    });
    
    console.log('[Whisper Widget] Models loaded:', models);
}

async function handleModelChange(e) {
    const newModel = e.target.value;
    console.log('[Whisper Widget] Switching to model:', newModel);
    
    document.getElementById('whisper-widget-status').textContent = '🔄 Restarting...';
    document.getElementById('whisper-widget-status').className = 'restarting';
    document.getElementById('whisper-widget-model').disabled = true;
    
    chrome.runtime.sendMessage(
        { 
            type: 'NATIVE_MESSAGE', 
            data: { action: 'switch_model', model: newModel } 
        },
        (response) => {
            setTimeout(() => {
                document.getElementById('whisper-widget-model').disabled = false;
                checkServerStatus();
            }, 3000);
        }
    );
}

// ============================================================================
// RECORDING MANAGEMENT (OPTIMIZED)
// ============================================================================

async function toggleRecording() {
    if (isRecording) {
        stopRecording();
    } else {
        startRecording();
    }
}

async function startRecording() {
    if (isProcessing) {
        console.log('[Whisper Widget] Already processing, cannot start new recording');
        return;
    }

    try {
        console.log('[Whisper Widget] Starting recording...');
        
        const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
        
        mediaRecorder = new MediaRecorder(stream, {
            mimeType: 'audio/webm;codecs=opus',
            audioBitsPerSecond: 16000
        });
        
        audioChunks = [];
        recordingStartTime = Date.now(); // Track start time
        
        mediaRecorder.ondataavailable = (event) => {
            if (event.data.size > 0) {
                audioChunks.push(event.data);
            }
        };
        
        mediaRecorder.onstop = handleRecordingStop;
        
        mediaRecorder.start(1000); // Collect data every second
        
        isRecording = true;
        updateRecordingUI(true);
        
        setupSilenceDetection(stream);
        
        console.log('[Whisper Widget] Recording started successfully');
    } catch (error) {
        console.error('[Whisper Widget] Recording start failed:', error);
        alert('Error: Unable to access microphone');
    }
}

function stopRecording() {
    if (!isRecording || !mediaRecorder) {
        return;
    }
    
    console.log('[Whisper Widget] Stopping recording...');
    
    // Clear debounce timer if exists
    if (silenceDebounceTimer) {
        clearTimeout(silenceDebounceTimer);
        silenceDebounceTimer = null;
    }
    
    // Clear silence check interval
    if (silenceCheckInterval) {
        clearInterval(silenceCheckInterval);
        silenceCheckInterval = null;
    }
    
    // Stop all tracks
    mediaRecorder.stream.getTracks().forEach(track => track.stop());
    
    // Stop recorder
    if (mediaRecorder.state !== 'inactive') {
        mediaRecorder.stop();
    }
    
    // Close audio context
    if (audioContext && audioContext.state !== 'closed') {
        audioContext.close();
    }
    
    isRecording = false;
    updateRecordingUI(false);
}

// ============================================================================
// RECORDING HANDLER (FIXED DOUBLE PROCESSING)
// ============================================================================

async function handleRecordingStop() {
    if (isProcessing) {
        console.log('[Whisper Widget] Already processing, skipping this stop event');
        audioChunks = []; // Clear chunks to prevent reprocessing
        return;
    }
    
    if (audioChunks.length === 0) {
        console.log('[Whisper Widget] No audio data recorded');
        return;
    }
    
    // Set processing flag immediately
    isProcessing = true;
    
    try {
        console.log('[Whisper Widget] Processing recording...');
        
        const audioBlob = new Blob(audioChunks, { type: 'audio/webm' });
        audioChunks = []; // Clear immediately after creating blob
        
        // Check minimum duration
        const recordingDuration = Date.now() - recordingStartTime;
        if (recordingDuration < MIN_RECORDING_DURATION) {
            console.log('[Whisper Widget] Recording too short, discarding');
            isProcessing = false;
            return;
        }
        
        await transcribeAudio(audioBlob);
        
    } catch (error) {
        console.error('[Whisper Widget] Processing failed:', error);
        document.getElementById('whisper-widget-status').textContent = '❌ Processing error';
    } finally {
        // Always reset processing flag
        setTimeout(() => {
            isProcessing = false;
            checkServerStatus();
        }, 1000);
    }
}

// ============================================================================
// SILENCE DETECTION (OPTIMIZED WITH DEBOUNCE)
// ============================================================================

function setupSilenceDetection(stream) {
    audioContext = new AudioContext();
    analyser = audioContext.createAnalyser();
    const microphone = audioContext.createMediaStreamSource(stream);
    microphone.connect(analyser);
    
    analyser.fftSize = 2048;
    const bufferLength = analyser.frequencyBinCount;
    const dataArray = new Uint8Array(bufferLength);
    
    lastSoundTime = Date.now();
    
    silenceCheckInterval = setInterval(() => {
        if (!isRecording) {
            clearInterval(silenceCheckInterval);
            return;
        }
        
        analyser.getByteFrequencyData(dataArray);
        
        // Calculate average amplitude
        let sum = 0;
        for (let i = 0; i < bufferLength; i++) {
            sum += dataArray[i];
        }
        const average = sum / bufferLength / 255;
        
        // Check if sound detected
        if (average > SILENCE_THRESHOLD) {
            lastSoundTime = Date.now();
            
            // Clear existing debounce timer
            if (silenceDebounceTimer) {
                clearTimeout(silenceDebounceTimer);
                silenceDebounceTimer = null;
            }
        } else {
            // Check silence duration with debounce
            const silenceDuration = Date.now() - lastSoundTime;
            const maxSilence = parseInt(document.getElementById('whisper-widget-delay').value);
            
            if (silenceDuration > maxSilence && !silenceDebounceTimer) {
                // Start debounce timer
                silenceDebounceTimer = setTimeout(() => {
                    console.log('[Whisper Widget] Auto-stopping after silence');
                    stopRecording();
                }, DEBOUNCE_DELAY);
            }
        }
    }, CHECK_INTERVAL);
}

// ============================================================================
// TRANSCRIPTION
// ============================================================================

async function transcribeAudio(audioBlob) {
    if (!audioBlob || audioBlob.size === 0) {
        console.error('[Whisper Widget] Empty audio blob');
        isProcessing = false;
        return;
    }
    
    console.log('[Whisper Widget] Sending audio for transcription...');
    document.getElementById('whisper-widget-status').textContent = '⏳ Transcribing...';
    
    const formData = new FormData();
    formData.append('file', audioBlob, 'audio.webm');
    
    const language = document.getElementById('whisper-widget-language').value;
    if (language !== 'auto') {
        formData.append('language', language);
    }
    
    try {
        const response = await fetch(`${WHISPER_URL}/inference`, {
            method: 'POST',
            body: formData,
            signal: AbortSignal.timeout(30000) // 30 second timeout for transcription
        });
        
        if (!response.ok) {
            throw new Error(`Server error: ${response.status}`);
        }
        
        const result = await response.json();
        console.log('[Whisper Widget] Transcription successful');
        
        if (result.text) {
            const cleanText = result.text.trim().replace(/\n/g, ' ');
            await insertTextIntoPage(cleanText);
            document.getElementById('whisper-widget-status').textContent = '✅ Transcribed!';
        } else {
            throw new Error('No text in response');
        }
    } catch (error) {
        console.error('[Whisper Widget] Transcription error:', error);
        document.getElementById('whisper-widget-status').textContent = '❌ Transcription failed';
    }
}

// ============================================================================
// TEXT INSERTION
// ============================================================================

async function insertTextIntoPage(text) {
    console.log('[Whisper Widget] Inserting text:', text);
    
    // Try last focused element first
    if (lastFocusedElement && document.contains(lastFocusedElement)) {
        console.log('[Whisper Widget] Using lastFocusedElement:', lastFocusedElement.tagName);
        
        if (lastFocusedElement.tagName === 'INPUT' || lastFocusedElement.tagName === 'TEXTAREA') {
            insertIntoInputOrTextarea(lastFocusedElement, text);
            simulateEnterKey(lastFocusedElement);
            return;
        } else if (lastFocusedElement.isContentEditable) {
            insertIntoContentEditable(lastFocusedElement, text);
            simulateEnterKey(lastFocusedElement);
            return;
        }
    }
    
    // Try active element
    const activeElement = document.activeElement;
    if (activeElement && activeElement !== document.body) {
        console.log('[Whisper Widget] Using activeElement:', activeElement.tagName);
        
        if (activeElement.tagName === 'INPUT' || activeElement.tagName === 'TEXTAREA') {
            insertIntoInputOrTextarea(activeElement, text);
            simulateEnterKey(activeElement);
            return;
        } else if (activeElement.isContentEditable) {
            insertIntoContentEditable(activeElement, text);
            simulateEnterKey(activeElement);
            return;
        }
    }
    
    // Fallback to clipboard
    console.log('[Whisper Widget] No suitable field, copying to clipboard');
    await copyToClipboard(text);
}

function insertIntoInputOrTextarea(element, text) {
    const start = element.selectionStart || 0;
    const end = element.selectionEnd || 0;
    const currentValue = element.value || '';
    
    element.value = currentValue.substring(0, start) + text + currentValue.substring(end);
    
    const newCursorPos = start + text.length;
    element.selectionStart = newCursorPos;
    element.selectionEnd = newCursorPos;
    
    triggerInputEvents(element);
    console.log('[Whisper Widget] Text inserted into input/textarea');
}

function insertIntoContentEditable(element, text) {
    element.focus();
    
    const selection = window.getSelection();
    if (selection.rangeCount === 0) {
        const range = document.createRange();
        range.selectNodeContents(element);
        range.collapse(false);
        selection.removeAllRanges();
        selection.addRange(range);
    }
    
    try {
        // Try execCommand first
        const success = document.execCommand('insertText', false, text);
        if (success) {
            console.log('[Whisper Widget] execCommand successful');
            triggerInputEvents(element);
            return;
        }
    } catch (e) {
        console.log('[Whisper Widget] execCommand failed:', e);
    }
    
    // Fallback to manual insertion
    try {
        const range = selection.getRangeAt(0);
        range.deleteContents();
        const textNode = document.createTextNode(text);
        range.insertNode(textNode);
        range.setStartAfter(textNode);
        range.setEndAfter(textNode);
        selection.removeAllRanges();
        selection.addRange(range);
        console.log('[Whisper Widget] Manual insertion successful');
        triggerInputEvents(element);
    } catch (e) {
        console.error('[Whisper Widget] All insertion methods failed:', e);
    }
}

function simulateEnterKey(element) {
    setTimeout(() => {
        const eventInit = {
            key: 'Enter',
            code: 'Enter',
            keyCode: 13,
            which: 13,
            bubbles: true,
            cancelable: true,
            composed: true
        };
        
        element.dispatchEvent(new KeyboardEvent('keydown', eventInit));
        element.dispatchEvent(new KeyboardEvent('keypress', eventInit));
        element.dispatchEvent(new KeyboardEvent('keyup', eventInit));
        
        console.log('[Whisper Widget] ENTER key simulated');
    }, 100);
}

function triggerInputEvents(element) {
    const events = [
        new Event('input', { bubbles: true }),
        new Event('change', { bubbles: true }),
        new InputEvent('beforeinput', { bubbles: true }),
        new InputEvent('input', { bubbles: true, inputType: 'insertText' })
    ];
    
    events.forEach(event => {
        try {
            element.dispatchEvent(event);
        } catch (e) {
            // Silent fail for unsupported events
        }
    });
}

async function copyToClipboard(text) {
    try {
        await navigator.clipboard.writeText(text);
        console.log('[Whisper Widget] Text copied to clipboard');
        document.getElementById('whisper-widget-status').textContent = '📋 Copied to clipboard';
    } catch (error) {
        console.error('[Whisper Widget] Clipboard error:', error);
        document.getElementById('whisper-widget-status').textContent = '❌ Clipboard failed';
    }
}

// ============================================================================
// UI UPDATE FUNCTIONS
// ============================================================================

function updateRecordingUI(recording) {
    const recordButton = document.getElementById('whisper-widget-record');
    const indicator = document.getElementById('whisper-widget-recording-indicator');
    
    if (recording) {
        recordButton.textContent = '⏹️ STOP';
        recordButton.classList.add('recording');
        indicator.classList.add('active');
    } else {
        recordButton.textContent = '🎤 START RECORDING';
        recordButton.classList.remove('recording');
        indicator.classList.remove('active');
    }
}

function toggleMinimize() {
    const widget = document.getElementById('whisper-widget');
    const content = document.getElementById('whisper-widget-content');
    
    isMinimized = !isMinimized;
    
    if (isMinimized) {
        widget.classList.add('minimized');
        content.style.display = 'none';
        widget.style.cursor = 'grab';
    } else {
        widget.classList.remove('minimized');
        content.style.display = 'block';
        widget.style.cursor = 'default';
    }
    
    savePreferences();
}

// ============================================================================
// PREFERENCES MANAGEMENT
// ============================================================================

function savePreferences() {
    const prefs = {
        language: document.getElementById('whisper-widget-language').value,
        delay: document.getElementById('whisper-widget-delay').value,
        minimized: isMinimized
    };
    
    localStorage.setItem('whisper-widget-prefs', JSON.stringify(prefs));
    console.log('[Whisper Widget] Preferences saved');
}

function loadPreferences() {
    const prefs = JSON.parse(localStorage.getItem('whisper-widget-prefs') || '{}');
    
    if (prefs.language) {
        document.getElementById('whisper-widget-language').value = prefs.language;
    }
    
    if (prefs.delay) {
        document.getElementById('whisper-widget-delay').value = prefs.delay;
    } else {
        document.getElementById('whisper-widget-delay').value = '5000';
    }
    
    if (prefs.minimized) {
        toggleMinimize();
    }
}

function savePosition() {
    const widget = document.getElementById('whisper-widget');
    const position = {
        left: widget.style.left,
        top: widget.style.top
    };
    
    localStorage.setItem('whisper-widget-position', JSON.stringify(position));
    console.log('[Whisper Widget] Position saved');
}

function restorePosition() {
    const position = JSON.parse(localStorage.getItem('whisper-widget-position') || '{}');
    
    if (position.left && position.top) {
        const widget = document.getElementById('whisper-widget');
        widget.style.left = position.left;
        widget.style.top = position.top;
        widget.style.right = 'auto';
        widget.style.bottom = 'auto';
        console.log('[Whisper Widget] Position restored');
    }
}

// ============================================================================
// INITIALIZATION
// ============================================================================

if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', createWidget);
} else {
    createWidget();
}

console.log('[Whisper Widget v3.1.0] Initialization complete - UTF-8 fixed version loaded');
