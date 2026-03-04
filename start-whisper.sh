#!/bin/bash

################################################################################
# Script name       : start-whisper.sh
# Author            : Bruno DELNOZ  
# Email             : bruno.delnoz@protonmail.com
# Full path         : /mnt/data2_78g/Security/scripts/Projects_web/braveVTTextension/start-whisper.sh
# Target usage      : Starting whisper.cpp server for STT extension
# Version           : 3.1.0
# Date              : 2025-12-18
#
# CHANGELOG:
# ----------
# v3.1.0 - 2025-12-18
#   [+] Added logging system to ./logs/ directory
#   [+] Added automatic .gitignore management
#   [+] Added execution progress indicators
#   [+] Added post-execution summary
#   [+] Enhanced help with more examples
#   [+] Full compliance with scripting rules v116
#   [*] Improved error handling
#
# v3.0.0 - 2025-11-01
#   [*] Version bump for v3.0.0 release (floating widget)
#   [*] No functional changes
# 
# v2.3.0 - 2025-10-31
#   [*] Full English translation of script
#   [*] Updated all help messages and output
#   [*] Maintained all functionality
# 
# v2.2.0 - 2025-10-31
#   [*] Changed default model: medium instead of large-v3
#   [*] Faster and still good quality
# 
# v2.1.0 - 2025-10-31
#   [+] Added --whisper-path option to specify whisper.cpp path
#   [+] Default path kept if not specified
# 
# v2.0.0 - 2025-10-31
#   [+] Added --listmodel option to list available models
#   [+] Added --model option to select specific model
#   [+] Added --test option to test connection
#   [*] Improved information display
#   [+] Support for standard arguments (--help, --exec, etc.)
# 
# v1.0.0 - 2025-10-31
#   [+] Initial startup script
#   [+] LD_LIBRARY_PATH configuration
#   [+] Default model support
################################################################################

################################################################################
# CONFIGURATION
################################################################################

# Default paths
DEFAULT_WHISPER_DIR="/mnt/data2_78g/Security/scripts/AI_Projects/DeepEcho_whisper/whisper.cpp"
WHISPER_DIR="$DEFAULT_WHISPER_DIR"
MODELS_DIR="$WHISPER_DIR/models"

# Script info
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "$0")"

# Logs directory
LOGS_DIR="$SCRIPT_DIR/logs"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$LOGS_DIR/log.${SCRIPT_NAME}.${TIMESTAMP}.v3.1.0.log"

# Default configuration
DEFAULT_MODEL="ggml-medium.bin"
MODEL="$DEFAULT_MODEL"
PORT=8080
HOST="127.0.0.1"

# Mode
EXEC_MODE=false
LIST_MODELS=false
TEST_CONNECTION=false

# Action tracking
declare -a ACTIONS_PERFORMED=()

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

################################################################################
# LOGGING FUNCTIONS
################################################################################

log_message() {
    local level="$1"
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
}

log_info() {
    log_message "INFO" "$@"
    echo -e "${BLUE}[INFO]${NC} $@"
}

log_success() {
    log_message "SUCCESS" "$@"
    echo -e "${GREEN}[OK]${NC} $@"
}

log_warning() {
    log_message "WARNING" "$@"
    echo -e "${YELLOW}[WARNING]${NC} $@"
}

log_error() {
    log_message "ERROR" "$@"
    echo -e "${RED}[ERROR]${NC} $@"
}

log_step() {
    local step="$1"
    local total="$2"
    local description="$3"
    log_message "STEP" "($step/$total) $description"
    echo -e "${CYAN}[STEP $step/$total]${NC} $description"
}

track_action() {
    ACTIONS_PERFORMED+=("$1")
    log_message "ACTION" "$1"
}

################################################################################
# INITIALIZATION
################################################################################

init_script() {
    # Create logs directory if not exists
    if [ ! -d "$LOGS_DIR" ]; then
        mkdir -p "$LOGS_DIR"
    fi
    
    # Start logging
    log_message "START" "=== Script execution started ==="
    log_message "INFO" "Script: $SCRIPT_NAME v3.1.0"
    log_message "INFO" "Arguments: $@"
    
    # Manage .gitignore
    manage_gitignore
}

manage_gitignore() {
    local gitignore_file="$SCRIPT_DIR/.gitignore"
    local modified=false
    
    if [ ! -f "$gitignore_file" ]; then
        touch "$gitignore_file"
        modified=true
    fi
    
    local entries=("/logs" "/outputs" "/results" "/infos")
    
    for entry in "${entries[@]}"; do
        if ! grep -qxF "$entry" "$gitignore_file"; then
            if [ "$modified" = false ]; then
                echo "" >> "$gitignore_file"
                echo "# Section added automatically by $SCRIPT_NAME" >> "$gitignore_file"
                modified=true
            fi
            echo "$entry" >> "$gitignore_file"
        fi
    done
}

################################################################################
# HELP
################################################################################

show_help() {
    cat << EOF
${CYAN}================================================================================
              Whisper Server Launcher v3.1.0                              
                   Bruno DELNOZ - 2025-12-18                              
================================================================================${NC}

${GREEN}DESCRIPTION:${NC}
    Starts whisper.cpp server for Whisper Local STT extension
    Manages server lifecycle, model selection, and connection testing

${GREEN}USAGE:${NC}
    $0 [OPTIONS]

${GREEN}ARGUMENTS:${NC}
    ${YELLOW}--help, -h${NC}
        Display this help

    ${YELLOW}--exec, -exe${NC}
        Start whisper server

    ${YELLOW}--model MODEL${NC}
        Select a specific model
        Default: ${DEFAULT_MODEL}
        Examples: ggml-base.bin, ggml-medium.bin, ggml-large-v3.bin

    ${YELLOW}--whisper-path PATH${NC}
        Specify path to whisper.cpp
        Default: ${DEFAULT_WHISPER_DIR}

    ${YELLOW}--listmodel${NC}
        List all available models in $MODELS_DIR

    ${YELLOW}--test${NC}
        Test connection to server (if already started)

    ${YELLOW}--prerequis, -pr${NC}
        Check prerequisites before starting

    ${YELLOW}--changelog, -ch${NC}
        Display version history

${GREEN}EXAMPLES:${NC}
    ${CYAN}# List available models${NC}
    $0 --listmodel

    ${CYAN}# Start with default model (medium)${NC}
    $0 --exec

    ${CYAN}# Start with specific model${NC}
    $0 --exec --model ggml-large-v3.bin

    ${CYAN}# Start with custom whisper path${NC}
    $0 --exec --whisper-path /home/user/whisper.cpp

    ${CYAN}# Test connection${NC}
    $0 --test

    ${CYAN}# Check prerequisites${NC}
    $0 --prerequis

${GREEN}WHISPER MODELS:${NC}
    tiny        (75 MB)    - Very fast, less accurate
    base        (147 MB)   - Good balance
    small       (487 MB)   - More accurate
    medium      (1.5 GB)   - High quality (default)
    large-v3    (3 GB)     - Best quality (recommended)

${GREEN}LOGS:${NC}
    $LOGS_DIR/log.${SCRIPT_NAME}.<timestamp>.v3.1.0.log

${GREEN}AUTHOR:${NC}
    Bruno DELNOZ - bruno.delnoz@protonmail.com

EOF
}

################################################################################
# CHANGELOG
################################################################################

show_changelog() {
    cat << EOF
${CYAN}================================================================================
                            CHANGELOG v3.1.0                              
================================================================================${NC}

${GREEN}Version 3.1.0 - 2025-12-18${NC}
    ${YELLOW}[+]${NC} Added logging system to ./logs/ directory
    ${YELLOW}[+]${NC} Added automatic .gitignore management
    ${YELLOW}[+]${NC} Added execution progress indicators
    ${YELLOW}[+]${NC} Added post-execution summary
    ${YELLOW}[+]${NC} Enhanced help with more examples
    ${YELLOW}[+]${NC} Full compliance with scripting rules v116

${GREEN}Version 3.0.0 - 2025-11-01${NC}
    ${YELLOW}[*]${NC} Version bump for v3.0.0 release (floating widget)

${GREEN}Version 2.3.0 - 2025-10-31${NC}
    ${YELLOW}[*]${NC} Full English translation of script

${GREEN}Version 2.2.0 - 2025-10-31${NC}
    ${YELLOW}[*]${NC} Changed default model: medium instead of large-v3

${GREEN}Version 2.1.0 - 2025-10-31${NC}
    ${YELLOW}[+]${NC} Added --whisper-path option

${GREEN}Version 2.0.0 - 2025-10-31${NC}
    ${YELLOW}[+]${NC} Added --listmodel, --model, --test options

${GREEN}Version 1.0.0 - 2025-10-31${NC}
    ${YELLOW}[+]${NC} Initial startup script

EOF
}

################################################################################
# LIST MODELS
################################################################################

list_models() {
    log_step 1 2 "Listing available models"
    
    if [ ! -d "$MODELS_DIR" ]; then
        log_error "Models directory not found: $MODELS_DIR"
        return 1
    fi
    
    log_step 2 2 "Scanning models directory"
    
    echo ""
    log_success "Models found in: $MODELS_DIR"
    echo ""
    
    local count=0
    while IFS= read -r -d '' model_file; do
        local filename=$(basename "$model_file")
        local size=$(du -h "$model_file" | cut -f1)
        
        local type=""
        if [[ $filename == *"tiny"* ]]; then
            type="${YELLOW}[TINY]${NC}     - Very fast"
        elif [[ $filename == *"base"* ]]; then
            type="${GREEN}[BASE]${NC}     - Balanced"
        elif [[ $filename == *"small"* ]]; then
            type="${BLUE}[SMALL]${NC}    - Good compromise"
        elif [[ $filename == *"medium"* ]]; then
            type="${CYAN}[MEDIUM]${NC}   - High quality"
        elif [[ $filename == *"large"* ]]; then
            type="${GREEN}[LARGE]${NC}    - Best quality"
        fi
        
        echo -e "  ${type}"
        echo -e "    File: ${YELLOW}$filename${NC}"
        echo -e "    Size: $size"
        echo ""
        
        ((count++))
        track_action "Found model: $filename ($size)"
    done < <(find "$MODELS_DIR" -maxdepth 1 -name "ggml-*.bin" -type f -print0 | sort -z)
    
    log_success "Total: $count model(s) available"
}

################################################################################
# TEST CONNECTION
################################################################################

test_connection() {
    log_info "Testing connection to whisper server..."
    
    local response=$(curl -s -o /dev/null -w "%{http_code}" http://$HOST:$PORT/health 2>/dev/null)
    
    if [ "$response" = "200" ]; then
        log_success "Whisper server accessible at http://$HOST:$PORT"
        track_action "Connection test: SUCCESS"
        return 0
    else
        log_error "Whisper server not accessible"
        log_info "Check that server is started with: $0 --exec"
        track_action "Connection test: FAILED"
        return 1
    fi
}

################################################################################
# CHECKS
################################################################################

check_prerequisites() {
    log_step 1 4 "Checking prerequisites"
    
    local all_ok=true
    
    # Check whisper directory
    log_step 2 4 "Checking whisper directory"
    if [ ! -d "$WHISPER_DIR" ]; then
        log_error "whisper.cpp directory not found: $WHISPER_DIR"
        all_ok=false
    else
        log_success "Whisper directory found"
        track_action "Verified whisper directory"
    fi
    
    # Check server binary
    log_step 3 4 "Checking server binary"
    if [ ! -f "$WHISPER_DIR/build/bin/whisper-server" ]; then
        log_error "whisper-server not found in build/bin/"
        all_ok=false
    else
        log_success "Server binary found"
        track_action "Verified server binary"
    fi
    
    # Check model
    log_step 4 4 "Checking model"
    if [ ! -f "$MODELS_DIR/$MODEL" ]; then
        log_error "Model not found: $MODELS_DIR/$MODEL"
        log_info "Use --listmodel to see available models"
        all_ok=false
    else
        log_success "Model found: $MODEL"
        track_action "Verified model: $MODEL"
    fi
    
    if [ "$all_ok" = false ]; then
        return 1
    fi
    
    log_success "All prerequisites satisfied"
    return 0
}

################################################################################
# SERVER STARTUP
################################################################################

start_server() {
    log_step 1 5 "Starting Whisper Server"
    
    # Checks
    log_step 2 5 "Running prerequisite checks"
    if ! check_prerequisites; then
        log_error "Prerequisites check failed"
        return 1
    fi
    
    # Check if port is already in use
    log_step 3 5 "Checking port availability"
    if lsof -Pi :$PORT -sTCP:LISTEN -t >/dev/null 2>&1; then
        log_warning "Port $PORT is already in use"
        echo ""
        read -p "Stop existing process? (y/n): " -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            log_info "Stopping process..."
            lsof -ti:$PORT | xargs kill -9 2>/dev/null
            sleep 1
            track_action "Killed existing process on port $PORT"
        else
            log_error "Cannot start - port in use"
            return 1
        fi
    fi
    
    # Display info
    log_step 4 5 "Configuration"
    echo ""
    log_success "Configuration:"
    echo "   Model:      $MODEL"
    echo "   URL:        http://$HOST:$PORT"
    echo "   Directory:  $WHISPER_DIR"
    echo ""
    log_warning "Press Ctrl+C to stop"
    echo ""
    track_action "Starting server with model: $MODEL"
    
    # Start server
    log_step 5 5 "Launching whisper-server"
    cd "$WHISPER_DIR" || exit 1
    
    LD_LIBRARY_PATH=./build/src:./build/ggml/src:$LD_LIBRARY_PATH \
    ./build/bin/whisper-server \
        -m "models/$MODEL" \
        --port $PORT \
        --host $HOST \
        --convert
}

################################################################################
# SUMMARY
################################################################################

show_summary() {
    echo ""
    log_info "=== EXECUTION SUMMARY ==="
    echo ""
    
    if [ ${#ACTIONS_PERFORMED[@]} -eq 0 ]; then
        log_info "No actions performed"
    else
        log_success "Actions performed:"
        local i=1
        for action in "${ACTIONS_PERFORMED[@]}"; do
            echo "  $i. $action"
            ((i++))
        done
    fi
    
    echo ""
    log_info "Log file: $LOG_FILE"
}

cleanup() {
    log_message "END" "=== Script execution completed ==="
    show_summary
}

trap cleanup EXIT

################################################################################
# ARGUMENT PARSING
################################################################################

init_script "$@"

if [ $# -eq 0 ]; then
    show_help
    exit 0
fi

while [[ $# -gt 0 ]]; do
    case $1 in
        --help|-h)
            show_help
            exit 0
            ;;
        --changelog|-ch)
            show_changelog
            exit 0
            ;;
        --exec|-exe)
            EXEC_MODE=true
            shift
            ;;
        --model)
            MODEL="$2"
            shift 2
            ;;
        --whisper-path)
            WHISPER_DIR="$2"
            MODELS_DIR="$WHISPER_DIR/models"
            shift 2
            ;;
        --listmodel)
            LIST_MODELS=true
            shift
            ;;
        --test)
            TEST_CONNECTION=true
            shift
            ;;
        --prerequis|-pr)
            check_prerequisites
            exit $?
            ;;
        *)
            log_error "Unknown option: $1"
            echo "Use --help to see available options"
            exit 1
            ;;
    esac
done

################################################################################
# EXECUTION
################################################################################

if [ "$LIST_MODELS" = true ]; then
    list_models
    exit 0
fi

if [ "$TEST_CONNECTION" = true ]; then
    test_connection
    exit $?
fi

if [ "$EXEC_MODE" = true ]; then
    start_server
else
    log_error "Use --exec to start server"
    echo "Use --help for more information"
    exit 1
fi
