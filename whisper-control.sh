#!/bin/bash

################################################################################
# Script name       : whisper-control.sh
# Author            : Bruno DELNOZ
# Email             : bruno.delnoz@protonmail.com
# Full path         : [TO BE DEFINED BY USER]
# Target usage      : Native Messaging Host for Whisper STT extension
#                     Handles model switching, server control, and status
# Version           : 3.1.0
# Date              : 2025-12-18
#
# CHANGELOG:
# ----------
# v3.1.0 - 2025-12-18
#   [+] Added logging system to ./logs/ directory (moved from /tmp/)
#   [+] Added automatic .gitignore management
#   [+] Enhanced error handling with detailed logging
#   [+] Added --help, --test, --changelog arguments
#   [+] Full compliance with scripting rules v116
#   [*] Improved JSON parsing and response generation
#
# v3.0.0 - 2025-11-01
#   [+] Initial Native Messaging Host
#   [+] Support for list_models action
#   [+] Support for switch_model action
#   [+] Support for get_status action
#   [+] JSON input/output via stdin/stdout
#   [+] Automatic whisper server management
################################################################################

################################################################################
# CONFIGURATION
################################################################################

# Whisper paths
WHISPER_DIR="/mnt/data2_78g/Security/scripts/AI_Projects/DeepEcho_whisper/whisper.cpp"
MODELS_DIR="$WHISPER_DIR/models"
START_SCRIPT="$(dirname "$0")/start-whisper.sh"
PORT=8080

# Script info
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "$0")"

# Logs directory (now in ./logs/ instead of /tmp/)
LOGS_DIR="$SCRIPT_DIR/logs"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$LOGS_DIR/log.${SCRIPT_NAME}.${TIMESTAMP}.v3.1.0.log"

################################################################################
# INITIALIZATION
################################################################################

init_script() {
    # Create logs directory if not exists
    if [ ! -d "$LOGS_DIR" ]; then
        mkdir -p "$LOGS_DIR"
    fi
    
    # Start logging
    log "START" "=== Native Messaging Host started ==="
    log "INFO" "Script: $SCRIPT_NAME v3.1.0"
    
    # Manage .gitignore
    manage_gitignore
}

manage_gitignore() {
    local gitignore_file="$SCRIPT_DIR/.gitignore"
    
    if [ ! -f "$gitignore_file" ]; then
        touch "$gitignore_file"
    fi
    
    local entries=("/logs" "/outputs" "/results" "/infos")
    
    for entry in "${entries[@]}"; do
        if ! grep -qxF "$entry" "$gitignore_file"; then
            if ! grep -q "# Section added automatically by" "$gitignore_file"; then
                echo "" >> "$gitignore_file"
                echo "# Section added automatically by $SCRIPT_NAME" >> "$gitignore_file"
            fi
            echo "$entry" >> "$gitignore_file"
        fi
    done
}

################################################################################
# LOGGING
################################################################################

log() {
    local level="$1"
    shift
    local message="$@"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$level] $message" >> "$LOG_FILE"
}

################################################################################
# HELP
################################################################################

show_help() {
    cat << EOF
================================================================================
           Whisper Control - Native Messaging Host v3.1.0
                      Bruno DELNOZ - 2025-12-18
================================================================================

DESCRIPTION:
    Native Messaging Host for Whisper STT browser extension
    Handles model switching, server control, and status monitoring
    
    This script communicates with the browser extension via:
    - JSON messages on stdin (from extension)
    - JSON responses on stdout (to extension)

USAGE:
    $0 [OPTIONS]

ARGUMENTS:
    --help, -h
        Display this help

    --test
        Test script functionality in standalone mode
        (Not for Native Messaging - for debugging only)

    --changelog, -ch
        Display version history

NATIVE MESSAGING ACTIONS:
    This script responds to JSON messages with these actions:
    
    list_models
        Returns array of available models and current model
        
    switch_model
        Switches to specified model (kills and restarts server)
        
    get_status
        Returns server connection status and current model

EXAMPLES:
    # Display help
    $0 --help

    # Test functionality
    $0 --test

LOGS:
    All operations are logged to:
    $LOGS_DIR/log.${SCRIPT_NAME}.<timestamp>.v3.1.0.log

NOTES:
    - This script is called by the browser extension via Native Messaging
    - Do NOT run manually unless testing
    - Logs moved from /tmp/ to ./logs/ in v3.1.0
    - Full v116 scripting rules compliance

AUTHOR:
    Bruno DELNOZ
    Email: bruno.delnoz@protonmail.com
    Version: 3.1.0
    Date: 2025-12-18

EOF
}

################################################################################
# CHANGELOG
################################################################################

show_changelog() {
    cat << EOF
================================================================================
                            CHANGELOG v3.1.0
================================================================================

Version 3.1.0 - 2025-12-18
    [+] Added logging system to ./logs/ directory (moved from /tmp/)
    [+] Added automatic .gitignore management
    [+] Enhanced error handling with detailed logging
    [+] Added --help, --test, --changelog arguments
    [+] Full compliance with scripting rules v116
    [*] Improved JSON parsing and response generation

Version 3.0.0 - 2025-11-01
    [+] Initial Native Messaging Host
    [+] Support for list_models action
    [+] Support for switch_model action
    [+] Support for get_status action
    [+] JSON input/output via stdin/stdout
    [+] Automatic whisper server management

EOF
}

################################################################################
# NATIVE MESSAGING PROTOCOL
################################################################################

read_message_length() {
    local length=0
    for i in {0..3}; do
        IFS= read -r -n1 -d '' byte
        if [ -z "$byte" ]; then
            echo 0
            return
        fi
        local value=$(printf '%d' "'$byte")
        length=$((length + value * (256 ** i)))
    done
    echo $length
}

read_message() {
    local length=$(read_message_length)
    if [ $length -eq 0 ]; then
        echo ""
        return
    fi
    
    local message=""
    for ((i=0; i<length; i++)); do
        IFS= read -r -n1 -d '' char
        message="${message}${char}"
    done
    echo "$message"
}

send_response() {
    local response="$1"
    local length=${#response}
    
    # Send length (4 bytes, little-endian)
    printf "$(printf '\\x%02x' $((length % 256)))"
    printf "$(printf '\\x%02x' $((length / 256 % 256)))"
    printf "$(printf '\\x%02x' $((length / 65536 % 256)))"
    printf "$(printf '\\x%02x' $((length / 16777216 % 256)))"
    
    # Send message
    printf "%s" "$response"
    
    log "RESPONSE" "$response"
}

################################################################################
# WHISPER CONTROL FUNCTIONS
################################################################################

list_models() {
    log "ACTION" "list_models"
    
    if [ ! -d "$MODELS_DIR" ]; then
        log "ERROR" "Models directory not found: $MODELS_DIR"
        send_response '{"error": "Models directory not found"}'
        return
    fi
    
    # Find all ggml-*.bin files
    local models=()
    while IFS= read -r -d '' model_file; do
        local filename=$(basename "$model_file")
        models+=("\"$filename\"")
        log "INFO" "Found model: $filename"
    done < <(find "$MODELS_DIR" -maxdepth 1 -name "ggml-*.bin" -type f -print0 | sort -z)
    
    # Get current model
    local current_model=$(get_current_model)
    log "INFO" "Current model: $current_model"
    
    # Build JSON response
    local models_json=$(IFS=,; echo "${models[*]}")
    local response="{\"models\": [$models_json], \"current\": \"$current_model\"}"
    
    send_response "$response"
}

get_current_model() {
    # Check if whisper-server is running
    local pid=$(pgrep -f "whisper-server.*-m models")
    if [ -z "$pid" ]; then
        echo "unknown"
        return
    fi
    
    # Extract model from command line
    local cmdline=$(ps -p $pid -o args= 2>/dev/null)
    if [[ $cmdline =~ -m[[:space:]]+models/([^[:space:]]+) ]]; then
        echo "${BASH_REMATCH[1]}"
    else
        echo "unknown"
    fi
}

switch_model() {
    local model="$1"
    log "ACTION" "switch_model to $model"
    
    # Validate model exists
    if [ ! -f "$MODELS_DIR/$model" ]; then
        log "ERROR" "Model not found: $MODELS_DIR/$model"
        send_response "{\"error\": \"Model not found: $model\"}"
        return
    fi
    
    # Kill existing whisper server
    log "INFO" "Killing existing whisper server"
    pkill -f whisper-server
    sleep 1
    
    # Start new server with selected model
    log "INFO" "Starting whisper with model: $model"
    if [ -f "$START_SCRIPT" ]; then
        # Use start-whisper.sh script
        nohup "$START_SCRIPT" --exec --model "$model" > "$LOGS_DIR/whisper-server.${TIMESTAMP}.log" 2>&1 &
        log "INFO" "Started via start-whisper.sh"
    else
        # Direct start
        log "INFO" "Starting directly (start-whisper.sh not found)"
        cd "$WHISPER_DIR" || exit 1
        nohup LD_LIBRARY_PATH=./build/src:./build/ggml/src:$LD_LIBRARY_PATH \
              ./build/bin/whisper-server \
              -m "models/$model" \
              --port $PORT \
              --host 127.0.0.1 \
              --convert > "$LOGS_DIR/whisper-server.${TIMESTAMP}.log" 2>&1 &
    fi
    
    # Wait for server to be ready (max 15 seconds)
    log "INFO" "Waiting for server to be ready"
    for i in {1..30}; do
        sleep 0.5
        if curl -s http://127.0.0.1:$PORT/health > /dev/null 2>&1; then
            log "SUCCESS" "Server ready after ${i}x0.5s"
            local model_name=$(echo "$model" | sed 's/ggml-//;s/.bin//')
            send_response "{\"status\": \"success\", \"model\": \"$model_name\"}"
            return
        fi
    done
    
    # Timeout
    log "ERROR" "Server start timeout"
    send_response '{"error": "Server start timeout"}'
}

get_status() {
    log "ACTION" "get_status"
    
    # Check if server is responding
    if curl -s http://127.0.0.1:$PORT/health > /dev/null 2>&1; then
        local current_model=$(get_current_model)
        log "INFO" "Server connected, model: $current_model"
        send_response "{\"connected\": true, \"model\": \"$current_model\"}"
    else
        log "INFO" "Server disconnected"
        send_response '{"connected": false}'
    fi
}

################################################################################
# TEST MODE
################################################################################

test_mode() {
    echo "=== WHISPER CONTROL TEST MODE ==="
    echo ""
    echo "Testing functionality..."
    echo ""
    
    # Test 1: Check models directory
    echo "[TEST 1] Checking models directory..."
    if [ -d "$MODELS_DIR" ]; then
        echo "✓ Models directory exists: $MODELS_DIR"
        local count=$(find "$MODELS_DIR" -maxdepth 1 -name "ggml-*.bin" -type f | wc -l)
        echo "✓ Found $count model(s)"
    else
        echo "✗ Models directory not found: $MODELS_DIR"
    fi
    echo ""
    
    # Test 2: Check current model
    echo "[TEST 2] Checking current model..."
    local current=$(get_current_model)
    if [ "$current" = "unknown" ]; then
        echo "⚠ No whisper server running"
    else
        echo "✓ Current model: $current"
    fi
    echo ""
    
    # Test 3: Check server status
    echo "[TEST 3] Testing server connection..."
    if curl -s http://127.0.0.1:$PORT/health > /dev/null 2>&1; then
        echo "✓ Server responding at http://127.0.0.1:$PORT"
    else
        echo "⚠ Server not responding"
    fi
    echo ""
    
    # Test 4: Check logs directory
    echo "[TEST 4] Checking logs directory..."
    if [ -d "$LOGS_DIR" ]; then
        echo "✓ Logs directory exists: $LOGS_DIR"
    else
        echo "✗ Logs directory missing"
    fi
    echo ""
    
    echo "=== TEST COMPLETE ==="
}

################################################################################
# MAIN LOOP
################################################################################

# Handle command-line arguments
if [ $# -gt 0 ]; then
    case "$1" in
        --help|-h)
            show_help
            exit 0
            ;;
        --changelog|-ch)
            show_changelog
            exit 0
            ;;
        --test)
            init_script
            test_mode
            exit 0
            ;;
        *)
            echo "Unknown argument: $1"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
fi

# Native Messaging mode (default)
init_script

while true; do
    # Read incoming message
    message=$(read_message)
    
    if [ -z "$message" ]; then
        log "INFO" "Empty message, exiting"
        break
    fi
    
    log "RECEIVED" "$message"
    
    # Parse action from JSON
    action=$(echo "$message" | grep -oP '"action":\s*"\K[^"]+')
    
    case "$action" in
        list_models)
            list_models
            ;;
        switch_model)
            model=$(echo "$message" | grep -oP '"model":\s*"\K[^"]+')
            switch_model "$model"
            ;;
        get_status)
            get_status
            ;;
        *)
            log "ERROR" "Unknown action: $action"
            send_response "{\"error\": \"Unknown action: $action\"}"
            ;;
    esac
done

log "END" "=== Native Messaging Host stopped ==="
