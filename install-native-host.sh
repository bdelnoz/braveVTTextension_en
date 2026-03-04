#!/bin/bash

################################################################################
# Script name       : install-native-host.sh
# Author            : Bruno DELNOZ
# Email             : bruno.delnoz@protonmail.com
# Full path         : [TO BE DEFINED BY USER]
# Target usage      : Automatic installation of Native Messaging Host
#                     for Whisper STT extension (Brave/Chrome/Chromium)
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
#   [+] Added --exec, --prerequis, --simulate arguments
#   [+] Enhanced help with more examples
#   [+] Full compliance with scripting rules v116
#   [*] Improved error handling and validation
#
# v3.0.0 - 2025-11-01
#   [+] Initial Native Host installer
#   [+] Detects browser type (Brave/Chrome/Chromium)
#   [+] Asks for extension ID
#   [+] Creates manifest with correct paths
#   [+] Installs in appropriate directory
#   [+] Makes whisper-control.sh executable
#   [+] Verifies installation
################################################################################

################################################################################
# CONFIGURATION
################################################################################

# Script info
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "$0")"

# Logs and results
LOGS_DIR="$SCRIPT_DIR/logs"
RESULTS_DIR="$SCRIPT_DIR/results"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$LOGS_DIR/log.${SCRIPT_NAME}.${TIMESTAMP}.v3.1.0.log"

# Files
CONTROL_SCRIPT="$SCRIPT_DIR/whisper-control.sh"
MANIFEST_TEMPLATE="$SCRIPT_DIR/com.whisper.control.json"

# Native Messaging Hosts directories
BRAVE_DIR="$HOME/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts"
CHROME_DIR="$HOME/.config/google-chrome/NativeMessagingHosts"
CHROMIUM_DIR="$HOME/.config/chromium/NativeMessagingHosts"

# Modes
EXEC_MODE=false
SIMULATE=false

# Action tracking
declare -a ACTIONS_PERFORMED=()

################################################################################
# COLORS
################################################################################

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

################################################################################
# LOGGING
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
    # Create directories
    if [ ! -d "$LOGS_DIR" ]; then
        mkdir -p "$LOGS_DIR"
    fi
    
    if [ ! -d "$RESULTS_DIR" ]; then
        mkdir -p "$RESULTS_DIR"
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
        log_info "Created .gitignore file"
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
            log_info "Added '$entry' to .gitignore"
        fi
    done
    
    if [ "$modified" = false ]; then
        log_info "No modification needed in .gitignore"
    fi
}

################################################################################
# HELP
################################################################################

show_help() {
    cat << EOF
${CYAN}================================================================================
         Whisper STT - Native Messaging Host Installer v3.1.0
                      Bruno DELNOZ - 2025-12-18
================================================================================${NC}

${GREEN}DESCRIPTION:${NC}
    Automatic installer for Native Messaging Host
    Enables Whisper STT extension to control whisper server
    Supports Brave, Chrome, and Chromium browsers

${GREEN}USAGE:${NC}
    $0 [OPTIONS]

${GREEN}ARGUMENTS:${NC}
    ${YELLOW}--help, -h${NC}
        Display this help

    ${YELLOW}--exec, -exe${NC}
        Execute installation (interactive mode)

    ${YELLOW}--prerequis, -pr${NC}
        Check prerequisites before installation

    ${YELLOW}--simulate, -s${NC}
        Simulation mode (dry-run)

    ${YELLOW}--changelog, -ch${NC}
        Display version history

${GREEN}EXAMPLES:${NC}
    ${CYAN}# Display help${NC}
    $0 --help

    ${CYAN}# Check prerequisites${NC}
    $0 --prerequis

    ${CYAN}# Install Native Host (interactive)${NC}
    $0 --exec

    ${CYAN}# Simulate installation${NC}
    $0 --simulate --exec

${GREEN}INSTALLATION PROCESS:${NC}
    1. Detect browser (Brave/Chrome/Chromium)
    2. Request extension ID
    3. Create manifest file
    4. Install in browser directory
    5. Make whisper-control.sh executable
    6. Verify installation

${GREEN}LOGS:${NC}
    $LOGS_DIR/log.${SCRIPT_NAME}.<timestamp>.v3.1.0.log

${GREEN}NOTES:${NC}
    - Extension ID is required (found in brave://extensions/)
    - Restart browser after installation
    - Full v116 scripting rules compliance

${GREEN}AUTHOR:${NC}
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
${CYAN}================================================================================
                            CHANGELOG v3.1.0
================================================================================${NC}

${GREEN}Version 3.1.0 - 2025-12-18${NC}
    ${YELLOW}[+]${NC} Added logging system to ./logs/ directory
    ${YELLOW}[+]${NC} Added automatic .gitignore management
    ${YELLOW}[+]${NC} Added execution progress indicators
    ${YELLOW}[+]${NC} Added post-execution summary
    ${YELLOW}[+]${NC} Added --exec, --prerequis, --simulate arguments
    ${YELLOW}[+]${NC} Enhanced help with more examples
    ${YELLOW}[+]${NC} Full compliance with scripting rules v116
    ${YELLOW}[*]${NC} Improved error handling and validation

${GREEN}Version 3.0.0 - 2025-11-01${NC}
    ${YELLOW}[+]${NC} Initial Native Host installer
    ${YELLOW}[+]${NC} Detects browser type (Brave/Chrome/Chromium)
    ${YELLOW}[+]${NC} Asks for extension ID
    ${YELLOW}[+]${NC} Creates manifest with correct paths
    ${YELLOW}[+]${NC} Installs in appropriate directory
    ${YELLOW}[+]${NC} Makes whisper-control.sh executable
    ${YELLOW}[+]${NC} Verifies installation

EOF
}

################################################################################
# CHECK PREREQUISITES
################################################################################

check_prerequisites() {
    log_step 1 3 "Checking prerequisites"
    
    local all_ok=true
    
    # Check control script
    log_step 2 3 "Checking whisper-control.sh"
    if [ ! -f "$CONTROL_SCRIPT" ]; then
        log_error "whisper-control.sh not found in $SCRIPT_DIR"
        all_ok=false
    else
        log_success "whisper-control.sh found"
        track_action "Verified whisper-control.sh"
    fi
    
    # Check for at least one browser
    log_step 3 3 "Detecting browsers"
    local browsers=()
    
    if [ -d "$HOME/.config/BraveSoftware/Brave-Browser" ]; then
        browsers+=("Brave")
        log_success "Found: Brave"
    fi
    
    if [ -d "$HOME/.config/google-chrome" ]; then
        browsers+=("Chrome")
        log_success "Found: Chrome"
    fi
    
    if [ -d "$HOME/.config/chromium" ]; then
        browsers+=("Chromium")
        log_success "Found: Chromium"
    fi
    
    if [ ${#browsers[@]} -eq 0 ]; then
        log_error "No compatible browser found"
        all_ok=false
    else
        log_success "Found ${#browsers[@]} compatible browser(s)"
        track_action "Detected browsers: ${browsers[*]}"
    fi
    
    if [ "$all_ok" = true ]; then
        log_success "All prerequisites satisfied"
        return 0
    else
        log_error "Prerequisites check failed"
        return 1
    fi
}

################################################################################
# BROWSER DETECTION
################################################################################

detect_browser() {
    log_step 1 3 "Detecting browsers"
    
    local browsers=()
    
    if [ -d "$HOME/.config/BraveSoftware/Brave-Browser" ]; then
        browsers+=("Brave")
    fi
    
    if [ -d "$HOME/.config/google-chrome" ]; then
        browsers+=("Chrome")
    fi
    
    if [ -d "$HOME/.config/chromium" ]; then
        browsers+=("Chromium")
    fi
    
    if [ ${#browsers[@]} -eq 0 ]; then
        log_error "No compatible browser found"
        return 1
    fi
    
    log_success "Found browsers: ${browsers[*]}"
    echo ""
    
    # Select browser
    log_step 2 3 "Selecting browser"
    if [ ${#browsers[@]} -eq 1 ]; then
        SELECTED_BROWSER="${browsers[0]}"
        log_info "Using ${SELECTED_BROWSER}"
    else
        log_warning "Multiple browsers found. Which one are you using?"
        select browser in "${browsers[@]}"; do
            if [ -n "$browser" ]; then
                SELECTED_BROWSER="$browser"
                break
            fi
        done
    fi
    
    # Set target directory
    log_step 3 3 "Setting target directory"
    case "$SELECTED_BROWSER" in
        Brave)
            TARGET_DIR="$BRAVE_DIR"
            ;;
        Chrome)
            TARGET_DIR="$CHROME_DIR"
            ;;
        Chromium)
            TARGET_DIR="$CHROMIUM_DIR"
            ;;
    esac
    
    log_success "Target directory: $TARGET_DIR"
    track_action "Selected browser: $SELECTED_BROWSER"
    echo ""
}

################################################################################
# EXTENSION ID
################################################################################

get_extension_id() {
    log_info "Extension ID required"
    echo ""
    echo -e "To find your extension ID:"
    echo -e "  1. Open ${CYAN}brave://extensions/${NC} (or chrome://extensions/)"
    echo -e "  2. Enable 'Developer mode' (top right)"
    echo -e "  3. Find 'Whisper Local STT' extension"
    echo -e "  4. Copy the ID (32 character string)"
    echo ""
    echo -e "Example: ${CYAN}abcdefghijklmnopqrstuvwxyz123456${NC}"
    echo ""
    
    if [ "$SIMULATE" = true ]; then
        EXTENSION_ID="simulated_extension_id_12345"
        log_warning "[SIMULATE] Using fake extension ID"
        return
    fi
    
    read -p "Enter Extension ID: " EXTENSION_ID
    
    if [[ ! "$EXTENSION_ID" =~ ^[a-z]{32}$ ]]; then
        log_warning "Extension ID format looks unusual"
        log_warning "Should be 32 lowercase letters"
    fi
    
    log_success "Extension ID: $EXTENSION_ID"
    track_action "Extension ID configured"
    echo ""
}

################################################################################
# INSTALLATION
################################################################################

install_native_host() {
    log_step 1 5 "Installing Native Messaging Host"
    
    if [ "$SIMULATE" = true ]; then
        log_warning "[SIMULATE] Would create directory: $TARGET_DIR"
        log_warning "[SIMULATE] Would make whisper-control.sh executable"
        log_warning "[SIMULATE] Would create manifest"
        track_action "SIMULATE: Installation skipped"
        return 0
    fi
    
    # Create target directory
    log_step 2 5 "Creating target directory"
    if [ ! -d "$TARGET_DIR" ]; then
        mkdir -p "$TARGET_DIR"
        log_success "Created directory: $TARGET_DIR"
        track_action "Created directory: $TARGET_DIR"
    else
        log_info "Directory already exists"
    fi
    
    # Make whisper-control.sh executable
    log_step 3 5 "Making whisper-control.sh executable"
    chmod +x "$CONTROL_SCRIPT"
    log_success "Made executable"
    track_action "Made whisper-control.sh executable"
    
    # Create manifest
    log_step 4 5 "Creating manifest file"
    
    cat > "$TARGET_DIR/com.whisper.control.json" << EOF
{
  "name": "com.whisper.control",
  "description": "Native Messaging Host for Whisper STT Extension - Model switching and server control",
  "path": "$CONTROL_SCRIPT",
  "type": "stdio",
  "allowed_origins": [
    "chrome-extension://$EXTENSION_ID/"
  ]
}
EOF
    
    log_success "Manifest created"
    track_action "Created manifest: com.whisper.control.json"
    
    # Verify installation
    log_step 5 5 "Verifying installation"
    verify_installation
}

################################################################################
# VERIFICATION
################################################################################

verify_installation() {
    local all_ok=true
    
    # Check manifest exists
    if [ ! -f "$TARGET_DIR/com.whisper.control.json" ]; then
        log_error "Manifest not found!"
        all_ok=false
    else
        log_success "Manifest exists"
    fi
    
    # Check control script executable
    if [ ! -x "$CONTROL_SCRIPT" ]; then
        log_error "Control script not executable!"
        all_ok=false
    else
        log_success "Control script executable"
    fi
    
    # Check manifest content
    local manifest_path=$(cat "$TARGET_DIR/com.whisper.control.json" | grep -oP '"path":\s*"\K[^"]+')
    if [ "$manifest_path" != "$CONTROL_SCRIPT" ]; then
        log_warning "Manifest path mismatch"
    else
        log_success "Manifest path correct"
    fi
    
    # Check extension ID
    local manifest_ext_id=$(cat "$TARGET_DIR/com.whisper.control.json" | grep -oP 'chrome-extension://\K[^/]+')
    if [ "$manifest_ext_id" != "$EXTENSION_ID" ]; then
        log_warning "Extension ID mismatch"
    else
        log_success "Extension ID correct"
    fi
    
    if [ "$all_ok" = true ]; then
        log_success "Installation verified"
        track_action "Verification: PASSED"
    else
        log_error "Verification failed"
        track_action "Verification: FAILED"
    fi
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
    echo ""
    
    if [ "$EXEC_MODE" = true ] && [ "$SIMULATE" = false ]; then
        echo -e "${GREEN}================================================================================
                    Installation Successful!
================================================================================${NC}"
        echo ""
        echo -e "${YELLOW}NEXT STEPS:${NC}"
        echo -e "  1. Restart ${SELECTED_BROWSER} completely"
        echo -e "  2. Reload the Whisper STT extension"
        echo -e "  3. Open any webpage and look for the floating widget"
        echo -e "  4. The widget should show the current Whisper model"
        echo ""
        echo -e "${BLUE}[TIP]${NC} You can now switch Whisper models directly from the widget!"
        echo ""
    fi
}

cleanup() {
    log_message "END" "=== Script execution completed ==="
    show_summary
}

trap cleanup EXIT

################################################################################
# MAIN
################################################################################

init_script "$@"

# No arguments = show help
if [ $# -eq 0 ]; then
    show_help
    exit 0
fi

# Parse arguments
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
        --prerequis|-pr)
            check_prerequisites
            exit $?
            ;;
        --exec|-exe)
            EXEC_MODE=true
            shift
            ;;
        --simulate|-s)
            SIMULATE=true
            log_warning "[SIMULATION MODE ENABLED]"
            track_action "Simulation mode enabled"
            shift
            ;;
        *)
            log_error "Unknown option: $1"
            echo "Use --help for more information"
            exit 1
            ;;
    esac
done

################################################################################
# EXECUTION
################################################################################

if [ "$EXEC_MODE" = true ]; then
    # Check prerequisites
    if ! check_prerequisites; then
        log_error "Prerequisites check failed"
        exit 1
    fi
    
    # Check if already installed
    if [ -f "$TARGET_DIR/com.whisper.control.json" ] && [ "$SIMULATE" = false ]; then
        log_warning "Native Messaging Host already installed"
        echo ""
        read -p "Do you want to reinstall? (y/n): " -n 1 -r
        echo ""
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "Installation cancelled"
            exit 0
        fi
        echo ""
    fi
    
    # Detect browser
    detect_browser
    
    # Get extension ID
    get_extension_id
    
    # Install
    install_native_host
    
    exit 0
fi

log_warning "No action specified"
echo "Use --help for usage information"
exit 0
