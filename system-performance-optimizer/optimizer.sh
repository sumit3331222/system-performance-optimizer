#!/bin/bash
# ==========================================
#  SYSTEM PERFORMANCE OPTIMIZER v3.0
#  Advanced Linux CLI Suite
# ==========================================

# ---------- COLORS ----------
RED="\033[31m"
GREEN="\033[32m"
YELLOW="\033[33m"
BLUE="\033[34m"
MAGENTA="\033[35m"
CYAN="\033[36m"
BOLD="\033[1m"
RESET="\033[0m"

# ---------- ROOT CHECK ----------
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}[!] Please run this script with sudo or as root.${RESET}"
    echo "Example: sudo ./optimizer.sh"
    exit 1
fi

# ---------- LOG SETUP ----------
LOG_DIR="logs"
mkdir -p "$LOG_DIR"
NOW="$(date +"%Y-%m-%d_%H-%M-%S")"
LOG_FILE="$LOG_DIR/optimization_$NOW.log"

# ---------- COMMON HELPER ----------
pause() {
    read -rp "Press Enter to continue..." _
}

banner() {
    clear
    echo -e "${MAGENTA}=============================================="
    echo -e "   🚀 SYSTEM PERFORMANCE OPTIMIZER v3.0"
    echo -e "==============================================${RESET}"
}

# ============= CORE FEATURES =============

system_summary() {
    echo -e "${CYAN}${BOLD}===== SYSTEM SUMMARY =====${RESET}"
    echo -e "${YELLOW}Hostname  :${RESET} $(hostname)"
    echo -e "${YELLOW}Uptime    :${RESET} $(uptime -p)"
    echo -e "${YELLOW}Kernel    :${RESET} $(uname -r)"

    loadavg=$(awk '{print $1" "$2" "$3}' /proc/loadavg)
    echo -e "${YELLOW}CPU Load (1m 5m 15m):${RESET} $loadavg"

    ram_used=$(free -h | awk 'NR==2{print $3"/"$2}')
    swap_used=$(free -h | awk 'NR==3{print $3"/"$2}')
    echo -e "${YELLOW}RAM Usage :${RESET} $ram_used"
    echo -e "${YELLOW}Swap Usage:${RESET} $swap_used"

    disk_root=$(df -h / | awk 'NR==2{print $3"/"$2" ("$5")"}')
    echo -e "${YELLOW}Disk (/)  :${RESET} $disk_root"

    echo -e "${YELLOW}Top 5 memory-hungry processes:${RESET}"
    ps aux --sort=-%mem | head -n 6
    echo -e "${CYAN}==============================${RESET}"
}

optimize_ram() {
    echo -e "${BLUE}[+] Dropping filesystem caches (pagecache, dentries, inodes)...${RESET}"
    sync
    echo 3 > /proc/sys/vm/drop_caches
    echo -e "${GREEN}[✔] RAM cache cleared and optimized.${RESET}"
}

clean_junk() {
    echo -e "${BLUE}[+] Cleaning temporary directories...${RESET}"
    rm -rf /tmp/* /var/tmp/* 2>/dev/null

    echo -e "${BLUE}[+] Cleaning old log files (older than 7 days)...${RESET}"
    find /var/log -type f -mtime +7 -exec rm -f {} \; 2>/dev/null

    echo -e "${BLUE}[+] Cleaning package manager cache...${RESET}"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get clean >/dev/null 2>&1
    fi
    if command -v yum >/dev/null 2>&1; then
        yum clean all >/dev/null 2>&1
    fi
    if command -v dnf >/dev/null 2>&1; then
        dnf clean all >/dev/null 2>&1
    fi

    echo -e "${GREEN}[✔] Junk and cache cleaned.${RESET}"
}

cpu_boost() {
    echo -e "${BLUE}[+] Attempting to switch CPU governor to 'performance'...${RESET}"
    GOV_PATH="/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"

    if [ -f "$GOV_PATH" ]; then
        for gov in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
            echo performance > "$gov" 2>/dev/null
        done
        echo -e "${GREEN}[✔] CPU set to performance mode (where supported).${RESET}"
    else
        echo -e "${YELLOW}[!] CPU frequency scaling interface not found."
        echo "    Likely running inside a VM or unsupported CPU."
        echo -e "    Skipping CPU boost.${RESET}"
    fi
}

kill_heavy_process() {
    echo -e "${CYAN}Top 10 memory-consuming processes:${RESET}"
    ps aux --sort=-%mem | head -n 11
    echo
    read -rp "Enter PID to kill (or 0 to cancel): " pid
    if [ "$pid" = "0" ] || [ -z "$pid" ]; then
        echo "Cancelled."
        return
    fi
    if kill -0 "$pid" 2>/dev/null; then
        kill -9 "$pid" 2>/dev/null && \
            echo -e "${GREEN}[✔] Process $pid terminated.${RESET}" || \
            echo -e "${RED}[!] Failed to kill PID $pid.${RESET}"
    else
        echo -e "${RED}[!] PID $pid does not exist.${RESET}"
    fi
}

# ============= AUTO PROCESS CONTROL =============

auto_high_load_check() {
    echo -e "${BLUE}[+] Checking system load...${RESET}"
    load_1m=$(awk '{print $1}' /proc/loadavg)
    load_int=${load_1m%.*}  # integer part

    echo -e "Current 1-minute load average: ${YELLOW}$load_1m${RESET}"

    if [ "$load_int" -ge 2 ]; then
        echo -e "${RED}[!] High system load detected!${RESET}"
        echo -e "${CYAN}Top CPU consumers:${RESET}"
        ps aux --sort=-%cpu | head -n 11
        echo
        read -rp "Do you want to kill a heavy process now? (y/n): " ans
        if [ "$ans" = "y" ] || [ "$ans" = "Y" ]; then
            kill_heavy_process
        else
            echo "Skipping kill operation."
        fi
    else
        echo -e "${GREEN}[✔] System load is under control.${RESET}"
    fi
}

# ============= SERVICE OPTIMIZER =============

service_optimizer() {
    while true; do
        echo -e "${CYAN}${BOLD}--- Service Optimizer ---${RESET}"
        echo "1) List running services (top 15)"
        echo "2) Disable a service"
        echo "3) Enable a service"
        echo "4) Back to main menu"
        read -rp "Choose: " choice

        case "$choice" in
            1)
                echo -e "${YELLOW}Running services:${RESET}"
                systemctl list-units --type=service --state=running | head -n 20
                ;;
            2)
                read -rp "Enter service name to disable (e.g. bluetooth.service): " svc
                if [ -n "$svc" ]; then
                    systemctl disable "$svc" >/dev/null 2>&1
                    systemctl stop "$svc" >/dev/null 2>&1
                    echo -e "${GREEN}[✔] Service $svc disabled and stopped.${RESET}"
                fi
                ;;
            3)
                read -rp "Enter service name to enable (e.g. bluetooth.service): " svc2
                if [ -n "$svc2" ]; then
                    systemctl enable "$svc2" >/dev/null 2>&1
                    systemctl start "$svc2" >/dev/null 2>&1
                    echo -e "${GREEN}[✔] Service $svc2 enabled and started.${RESET}"
                fi
                ;;
            4)
                break
                ;;
            *)
                echo "Invalid option."
                ;;
        esac
        pause
    done
}

# ============= NETWORK BOOSTER =============

network_booster() {
    echo -e "${CYAN}${BOLD}--- Network Performance Booster ---${RESET}"
    echo "1) Flush DNS cache"
    echo "2) Basic latency test (ping google.com)"
    echo "3) Show active TCP connections"
    echo "4) Back"
    read -rp "Choose: " nopt

    case "$nopt" in
        1)
            echo -e "${BLUE}[+] Flushing DNS cache...${RESET}"
            if command -v systemd-resolve >/dev/null 2>&1; then
                systemd-resolve --flush-caches
                echo -e "${GREEN}[✔] DNS cache flushed (systemd-resolve).${RESET}"
            elif command -v resolvectl >/dev/null 2>&1; then
                resolvectl flush-caches
                echo -e "${GREEN}[✔] DNS cache flushed (resolvectl).${RESET}"
            elif systemctl is-active --quiet nscd 2>/dev/null; then
                systemctl restart nscd
                echo -e "${GREEN}[✔] nscd restarted (DNS cache cleared).${RESET}"
            else
                echo -e "${YELLOW}[!] No known DNS cache service found.${RESET}"
            fi
            ;;
        2)
            echo -e "${BLUE}[+] Pinging google.com (4 packets)...${RESET}"
            ping -c 4 google.com
            ;;
        3)
            echo -e "${BLUE}[+] Active TCP connections (top 15):${RESET}"
            if command -v ss >/dev/null 2>&1; then
                ss -tulpn | head -n 15
            else
                netstat -tulpn | head -n 15
            fi
            ;;
        4)
            ;;
        *)
            echo "Invalid option."
            ;;
    esac
}

# ============= TEMPERATURE MONITOR =============

temperature_monitor() {
    echo -e "${BLUE}[+] Checking system temperatures...${RESET}"
    if command -v sensors >/dev/null 2>&1; then
        sensors | head -n 15
        echo
        echo -e "${YELLOW}Tip:${RESET} If temperatures are above 80°C, consider cleaning dust, improving cooling or lowering CPU boost."
    else
        echo -e "${YELLOW}[!] 'sensors' command not found."
        echo "Install with: sudo apt install lm-sensors"
        echo "Then run: sudo sensors-detect"
    fi
}

# ============= DISK ANALYZER & DUPLICATES =============

disk_analyzer() {
    echo -e "${CYAN}${BOLD}--- Disk Analyzer ---${RESET}"
    echo -e "${BLUE}[+] Top 10 largest files/directories under /home:${RESET}"
    du -ah /home 2>/dev/null | sort -rh | head -n 10

    echo
    read -rp "Scan a directory for duplicate files? (y/n): " dup_ans
    if [ "$dup_ans" = "y" ] || [ "$dup_ans" = "Y" ]; then
        read -rp "Enter directory path (e.g. /home/kali/Downloads): " dpath
        if [ ! -d "$dpath" ]; then
            echo -e "${RED}[!] Directory not found.${RESET}"
            return
        fi

        if command -v fdupes >/dev/null 2>&1; then
            echo -e "${BLUE}[+] Using fdupes to list duplicates:${RESET}"
            fdupes -r "$dpath"
            echo -e "${YELLOW}Note:${RESET} By default this only lists duplicates, does NOT delete."
        else
            echo -e "${YELLOW}[!] 'fdupes' not installed. Basic duplicate detection using checksums...${RESET}"
            find "$dpath" -type f -print0 | xargs -0 md5sum 2>/dev/null | sort | uniq -w32 -d --all-repeated=separate
            echo -e "${YELLOW}Note:${RESET} Review above before manually deleting."
        fi
    fi
}

# ============= SYSTEM UPDATE MANAGER =============

system_update() {
    echo -e "${CYAN}${BOLD}--- System Update & Patch Manager ---${RESET}"
    echo "1) Update & upgrade (APT)"
    echo "2) Update (YUM/DNF)"
    echo "3) Back"
    read -rp "Choose: " uopt

    case "$uopt" in
        1)
            if command -v apt-get >/dev/null 2>&1; then
                echo -e "${BLUE}[+] Running apt-get update && apt-get upgrade -y ...${RESET}"
                apt-get update && apt-get upgrade -y
            else
                echo -e "${YELLOW}[!] APT not available on this system.${RESET}"
            fi
            ;;
        2)
            if command -v yum >/dev/null 2>&1; then
                echo -e "${BLUE}[+] Running yum update -y ...${RESET}"
                yum update -y
            elif command -v dnf >/dev/null 2>&1; then
                echo -e "${BLUE}[+] Running dnf upgrade -y ...${RESET}"
                dnf upgrade -y
            else
                echo -e "${YELLOW}[!] YUM/DNF not available.${RESET}"
            fi
            ;;
        3)
            ;;
        *)
            echo "Invalid option."
            ;;
    esac
}

# ============= BENCHMARK MODE =============

benchmark_tests() {
    echo -e "${CYAN}${BOLD}--- Benchmark Tests ---${RESET}"

    # Disk write speed test
    echo -e "${BLUE}[+] Testing disk write speed (256MB to /tmp)...${RESET}"
    result=$(dd if=/dev/zero of=/tmp/disk_test.bin bs=1M count=256 oflag=direct 2>&1 | grep -Eo '[0-9.]+ MB/s' | tail -n 1)
    rm -f /tmp/disk_test.bin 2>/dev/null
    if [ -n "$result" ]; then
        echo -e "${GREEN}[✔] Approx disk write speed: $result${RESET}"
    else
        echo -e "${YELLOW}[!] Could not determine disk speed.${RESET}"
    fi

    # Simple CPU benchmark (calculating primes)
    echo -e "${BLUE}[+] Running simple CPU benchmark (prime calculations)...${RESET}"
    start_time=$(date +%s)
    # Simple CPU load loop
    num=2
    count=0
    while [ $count -lt 2000 ]; do
        i=2
        is_prime=1
        while [ $i -lt $num ]; do
            if [ $((num % i)) -eq 0 ]; then
                is_prime=0
                break
            fi
            i=$((i + 1))
        done
        if [ $is_prime -eq 1 ]; then
            count=$((count + 1))
        fi
        num=$((num + 1))
    done
    end_time=$(date +%s)
    diff=$((end_time - start_time))
    echo -e "${GREEN}[✔] CPU benchmark finished in ${diff} seconds.${RESET}"
}

# ============= FULL OPTIMIZATION + REPORT =============

full_optimization() {
    echo -e "${BLUE}[+] Running full optimization and generating report...${RESET}"

    before_ram=$(free -m | awk 'NR==2{print $3}')
    before_disk=$(df -m / | awk 'NR==2{print $3}')
    before_load=$(awk '{print $1" "$2" "$3}' /proc/loadavg)

    system_summary > "$LOG_FILE"

    optimize_ram
    clean_junk
    cpu_boost

    after_ram=$(free -m | awk 'NR==2{print $3}')
    after_disk=$(df -m / | awk 'NR==2{print $3}')
    after_load=$(awk '{print $1" "$2" "$3}' /proc/loadavg)

    echo "" >> "$LOG_FILE"
    echo "===== AFTER OPTIMIZATION =====" >> "$LOG_FILE"
    echo "RAM Before (MB):  $before_ram" >> "$LOG_FILE"
    echo "RAM After  (MB):  $after_ram" >> "$LOG_FILE"
    echo "RAM Freed (MB):   $((before_ram - after_ram))" >> "$LOG_FILE"
    echo "Disk Before (MB): $before_disk" >> "$LOG_FILE"
    echo "Disk After  (MB): $after_disk" >> "$LOG_FILE"
    echo "Disk Freed (MB):  $((before_disk - after_disk))" >> "$LOG_FILE"
    echo "Load Before:      $before_load" >> "$LOG_FILE"
    echo "Load After:       $after_load" >> "$LOG_FILE"

    echo -e "${GREEN}[✔] Full optimization complete.${RESET}"
    echo -e "${CYAN}📄 Report saved to: ${BOLD}$LOG_FILE${RESET}"
}

# ============= MAIN MENU LOOP =============

while true; do
    banner
    echo -e "${BOLD}Select an option:${RESET}"
    echo " 1) System Summary"
    echo " 2) Optimize RAM"
    echo " 3) Clean Junk Files"
    echo " 4) CPU Performance Boost"
    echo " 5) Kill Heavy Process Manually"
    echo " 6) Auto High Load Check"
    echo " 7) Service Optimizer"
    echo " 8) Network Performance Booster"
    echo " 9) Temperature Monitor"
    echo "10) Disk Analyzer & Duplicate Finder"
    echo "11) System Update & Patch Manager"
    echo "12) Benchmark Tests"
    echo "13) Full Optimization + Report"
    echo "14) Exit"
    echo "----------------------------------------------"
    read -rp "Enter your choice: " main_choice

    case "$main_choice" in
        1) system_summary; pause ;;
        2) optimize_ram; pause ;;
        3) clean_junk; pause ;;
        4) cpu_boost; pause ;;
        5) kill_heavy_process; pause ;;
        6) auto_high_load_check; pause ;;
        7) service_optimizer ;;
        8) network_booster; pause ;;
        9) temperature_monitor; pause ;;
        10) disk_analyzer; pause ;;
        11) system_update; pause ;;
        12) benchmark_tests; pause ;;
        13) full_optimization; pause ;;
        14) echo -e "${GREEN}Goodbye! System tuned like a pro 😎${RESET}"; exit 0 ;;
        *) echo "Invalid option."; sleep 1 ;;
    esac
done
