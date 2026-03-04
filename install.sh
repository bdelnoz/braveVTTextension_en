#!/bin/bash

################################################################################
# Script name       : install.sh
# Author            : Bruno DELNOZ
# Email             : bruno.delnoz@protonmail.com
# Full path         : [TO BE DEFINED BY USER]
# Target usage      : Installation and configuration of Whisper Local STT extension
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
#   [+] Added --exec argument for main execution
#   [+] Added --install argument for prerequisites installation
#   [+] Enhanced help with more examples
#   [+] Full compliance with scripting rules v116
#   [*] Improved error handling and validation
#
# v3.0.0 - 2025-11-01
#   [+] Added Native Messaging Host installation support
#   [+] Auto-detection of Brave/Chrome/Chromium
#   [+] Native Host installation with --install-native
#   [+] Verification of Native Host installation
#   [+] Skip if already installed
#   [+] Full v3.0.0 floating widget support
# 
# v1.2.0 - 2025-10-31
#   [*] Full English translation of script
#   [*] Updated all help messages and output
#   [*] Maintained all functionality
# 
# v1.1.0 - 2025-10-31
#   [+] Added --whisper-path option to specify whisper.cpp path
#   [+] Default path kept if not specified
# 
# v1.0.0 - 2025-10-31
#   [+] Script creation
#   [+] Support --delay to configure auto-stop delay
#   [+] Support --silence to configure silence threshold
#   [+] Support --auto-enter to enable/disable automatic ENTER
#   [+] Support --language to define default language
#   [+] Automatic generation of popup.js and content.js files
#   [+] Parameter validation
#   [+] Complete --help mode with examples
#   [+] --simulate mode for dry-run
#   [+] Preferences saving
################################################################################

################################################################################
# DEFAULT CONFIGURATION
################################################################################

# Working directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "$0")"

# Logs and outputs directories
LOGS_DIR="$SCRIPT_DIR/logs"
RESULTS_DIR="$SCRIPT_DIR/results"

# Log file with timestamp
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="$LOGS_DIR/log.${SCRIPT_NAME}.${TIMESTAMP}.v3.1.0.log"

# Configuration variables
INSTALL_NATIVE=false
EXEC_MODE=false
INSTALL_PREREQ=false
SIMULATE=false

# Action tracking
declare -a ACTIONS_PERFORMED=()

################################################################################
# COLORS FOR DISPLAY
################################################################################

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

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
        echo "Created logs directory: $LOGS_DIR"
    fi
    
    # Create results directory if not exists
    if [ ! -d "$RESULTS_DIR" ]; then
        mkdir -p "$RESULTS_DIR"
        echo "Created results directory: $RESULTS_DIR"
    fi
    
    # Start logging
    log_message "START" "=== Script execution started ==="
    log_message "INFO" "Script: $SCRIPT_NAME v3.1.0"
    log_message "INFO" "Working directory: $SCRIPT_DIR"
    log_message "INFO" "Arguments: $@"
    
    # Manage .gitignore
    manage_gitignore
}

################################################################################
# GITIGNORE MANAGEMENT (Rule 14.24)
################################################################################

manage_gitignore() {
    local gitignore_file="$SCRIPT_DIR/.gitignore"
    local modified=false
    
    # Create .gitignore if not exists
    if [ ! -f "$gitignore_file" ]; then
        touch "$gitignore_file"
        log_info "Created .gitignore file"
        modified=true
    fi
    
    # Check and add required entries
    local entries_to_add=(
        "/logs"
        "/outputs"
        "/results"
        "/infos"
    )
    
    for entry in "${entries_to_add[@]}"; do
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
        log_info "No modification needed in .gitignore (verified by $SCRIPT_NAME)"
    fi
}

################################################################################
# FUNCTION: Display help
################################################################################

show_help() {
    cat << EOF
${CYAN}================================================================================
           Whisper Local STT - Installation Script v3.1.0                 
                      Bruno DELNOZ - 2025-12-18                           
================================================================================${NC}

${GREEN}DESCRIPTION:${NC}
    Installation script for Whisper Local STT extension v3.1.0
    Floating widget with model selection and Native Messaging Host
    
    This script manages:
    - Prerequisites checking
    - Native Messaging Host installation
    - Extension files validation
    - Automatic logging to ./logs/
    - .gitignore management

${GREEN}USAGE:${NC}
    $0 [OPTIONS]

${GREEN}REQUIRED ARGUMENTS:${NC}
    ${YELLOW}--help, -h${NC}
        Display this help message

    ${YELLOW}--exec, -exe${NC}
        Execute main installation tasks
        (Currently delegates to --install-native)

    ${YELLOW}--prerequis, -pr${NC}
        Check all prerequisites before installation
        Verifies: files, permissions, dependencies

    ${YELLOW}--install, -i${NC}
        Install missing prerequisites
        (Currently same as --prerequis - checks only)

    ${YELLOW}--simulate, -s${NC}
        Simulation mode (dry-run)
        Shows what would be done without making changes

    ${YELLOW}--changelog, -ch${NC}
        Display complete version history

${GREEN}OPTIONAL ARGUMENTS:${NC}
    ${YELLOW}--install-native${NC}
        Install Native Messaging Host (required for model switching)
        This will:
          - Detect your browser (Brave/Chrome/Chromium)
          - Ask for extension ID
          - Install com.whisper.control native host
          - Make whisper-control.sh executable

${GREEN}EXAMPLES:${NC}
    ${CYAN}# Display help${NC}
    $0 --help

    ${CYAN}# Check prerequisites${NC}
    $0 --prerequis

    ${CYAN}# Install Native Messaging Host (interactive)${NC}
    $0 --install-native

    ${CYAN}# Simulate Native Host installation${NC}
    $0 --simulate --install-native

    ${CYAN}# Execute main installation${NC}
    $0 --exec

    ${CYAN}# Check prerequisites then install if OK${NC}
    $0 --prerequis && $0 --install-native

${GREEN}EXTENSION STRUCTURE v3.1.0:${NC}
    Core files:
      - manifest.json         Extension manifest (v3.0.0)
      - content-widget.js     Floating widget (v3.0.5)
      - widget-style.css      Widget styles (v3.0.5)
      - background.js         Service worker for Native Messaging
      
    Native Messaging:
      - whisper-control.sh    Native Host for model switching
      - install-native-host.sh Native Host installer
      
    Server:
      - start-whisper.sh      Whisper server launcher
      
    Assets:
      - icon48.png / icon96.png

    Generated:
      - logs/                 Script execution logs
      - results/              Script outputs
      - .gitignore            Git exclusions

${GREEN}LOGS:${NC}
    All script executions are logged to:
    $LOGS_DIR/log.${SCRIPT_NAME}.<timestamp>.v3.1.0.log

${GREEN}NOTES:${NC}
    - v3.1.0 adds comprehensive logging and .gitignore management
    - v3.0.5 fixed UTF-8 encoding issues in JS/CSS files
    - v3.0.0 introduced floating widget instead of popup
    - Native Host allows model switching from widget
    - Extension loads automatically on all pages
    - After installation, reload extension in brave://extensions/
    - NO systemd configuration (managed manually)

${GREEN}AUTHOR:${NC}
    Bruno DELNOZ
    Email: bruno.delnoz@protonmail.com
    Version: 3.1.0
    Date: 2025-12-18

EOF
}

################################################################################
# FUNCTION: Display changelog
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
    ${YELLOW}[+]${NC} Added --exec argument for main execution
    ${YELLOW}[+]${NC} Added --install argument for prerequisites installation
    ${YELLOW}[+]${NC} Enhanced help with more examples
    ${YELLOW}[+]${NC} Full compliance with scripting rules v116
    ${YELLOW}[*]${NC} Improved error handling and validation

${GREEN}Version 3.0.0 - 2025-11-01${NC}
    ${YELLOW}[+]${NC} Added Native Messaging Host installation
    ${YELLOW}[+]${NC} Auto-detection of Brave/Chrome/Chromium
    ${YELLOW}[+]${NC} Floating widget support (no more popup)
    ${YELLOW}[+]${NC} Model selection from widget
    ${YELLOW}[*]${NC} Complete architecture refactoring

${GREEN}Version 1.2.0 - 2025-10-31${NC}
    ${YELLOW}[*]${NC} Full English translation of script
    ${YELLOW}[*]${NC} Updated all help messages and output
    ${YELLOW}[*]${NC} Maintained all functionality

${GREEN}Version 1.1.0 - 2025-10-31${NC}
    ${YELLOW}[+]${NC} Added --whisper-path option to specify whisper.cpp path
    ${YELLOW}[+]${NC} Default path kept if not specified

${GREEN}Version 1.0.0 - 2025-10-31${NC}
    ${YELLOW}[+]${NC} Script creation
    ${YELLOW}[+]${NC} Support for various configuration options
    ${YELLOW}[+]${NC} --simulate mode for dry-run

EOF
}

################################################################################
# FUNCTION: Check prerequisites
################################################################################

check_prerequisites() {
    log_step 1 5 "Checking prerequisites..."
    
    local all_ok=true
    local issues=0
    
    # Check that required files exist
    log_step 2 5 "Verifying required files..."
    
    local required_files=(
        "manifest.json"
        "content-widget.js"
        "widget-style.css"
        "background.js"
    )
    
    for file in "${required_files[@]}"; do
        if [ ! -f "$SCRIPT_DIR/$file" ]; then
            log_error "$file file missing"
            ((issues++))
            all_ok=false
        else
            log_success "$file found"
            track_action "Verified file: $file"
        fi
    done
    
    # Check whisper-control.sh (warning only)
    log_step 3 5 "Checking optional files..."
    
    if [ ! -f "$SCRIPT_DIR/whisper-control.sh" ]; then
        log_warning "whisper-control.sh not found (Native Host won't work)"
    else
        log_success "whisper-control.sh found"
        track_action "Verified file: whisper-control.sh"
    fi
    
    # Check write permissions
    log_step 4 5 "Checking permissions..."
    
    if [ ! -w "$SCRIPT_DIR" ]; then
        log_error "No write permission in $SCRIPT_DIR"
        ((issues++))
        all_ok=false
    else
        log_success "Write permissions OK"
        track_action "Verified write permissions"
    fi
    
    # Summary
    log_step 5 5 "Prerequisites check complete"
    
    if [ "$all_ok" = true ]; then
        log_success "All prerequisites satisfied"
        track_action "Prerequisites check: PASSED"
        return 0
    else
        log_error "$issues issue(s) found"
        track_action "Prerequisites check: FAILED ($issues issues)"
        return 1
    fi
}

################################################################################
# FUNCTION: Install prerequisites
################################################################################

install_prerequisites() {
    log_info "Installing prerequisites..."
    log_warning "No automatic installation available"
    log_info "Please ensure all required files are present"
    track_action "Install prerequisites: SKIPPED (manual verification required)"
    return 0
}

################################################################################
# FUNCTION: Install Native Messaging Host
################################################################################

install_native_host() {
    log_step 1 3 "Installing Native Messaging Host"
    
    if [ "$SIMULATE" = true ]; then
        log_warning "[SIMULATE] Would run install-native-host.sh"
        track_action "SIMULATE: Would install Native Host"
        return 0
    fi
    
    # Check if install-native-host.sh exists
    log_step 2 3 "Verifying installer script..."
    
    if [ ! -f "$SCRIPT_DIR/install-native-host.sh" ]; then
        log_error "install-native-host.sh not found!"
        log_info "This file is required for Native Host installation"
        track_action "Native Host installation: FAILED (installer missing)"
        return 1
    fi
    
    # Make it executable
    chmod +x "$SCRIPT_DIR/install-native-host.sh"
    log_success "Installer script prepared"
    track_action "Made install-native-host.sh executable"
    
    # Run it
    log_step 3 3 "Executing Native Host installer..."
    
    "$SCRIPT_DIR/install-native-host.sh"
    local result=$?
    
    if [ $result -eq 0 ]; then
        log_success "Native Host installed successfully"
        track_action "Native Host installation: SUCCESS"
    else
        log_error "Native Host installation failed (exit code: $result)"
        track_action "Native Host installation: FAILED (exit code: $result)"
    fi
    
    return $result
}

################################################################################
# POST-EXECUTION SUMMARY (Rule 14.10.1)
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
}

################################################################################
# CLEANUP
################################################################################

cleanup() {
    log_message "END" "=== Script execution completed ==="
    show_summary
}

trap cleanup EXIT

################################################################################
# ARGUMENT PARSING
################################################################################

# Initialize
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
        --install|-i)
            INSTALL_PREREQ=true
            shift
            ;;
        --exec|-exe)
            EXEC_MODE=true
            shift
            ;;
        --install-native)
            INSTALL_NATIVE=true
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
            echo "Use --help to see available options"
            exit 1
            ;;
    esac
done

################################################################################
# EXECUTION
################################################################################

# Install prerequisites if requested
if [ "$INSTALL_PREREQ" = true ]; then
    install_prerequisites
    exit $?
fi

# Execute main installation if requested
if [ "$EXEC_MODE" = true ]; then
    log_info "Executing main installation..."
    INSTALL_NATIVE=true
    track_action "Main execution mode activated"
fi

# Install Native Host if requested
if [ "$INSTALL_NATIVE" = true ]; then
    install_native_host
    exit $?
fi

# No action specified
log_warning "No action specified"
log_info "Use --help to see available options"
exit 0
