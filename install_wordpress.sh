#!/bin/bash

# -----------------------------------------------------------------------------
#  Copyright (c) 2025 Chris Bunting
# -----------------------------------------------------------------------------
#  File:        install_wordpress.sh
#  Brief:       Bash script with menu system to install, manage, and cleanup WordPress stack components
#  Scope:       Server setup and WordPress installation automation
# -----------------------------------------------------------------------------

# Global variables
PHP_VERSION=""

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to install packages with error checking
install_package() {
    local package=$1
    if ! apt install -y "$package"; then
        print_error "Failed to install $package"
        return 1
    fi
    return 0
}

# Function to check if package is available
package_available() {
    local package=$1
    if apt-cache show "$package" &>/dev/null; then
        return 0
    else
        return 1
    fi
}

# Function to check system requirements
check_requirements() {
    print_status "Checking system requirements..."

    # Check if running as root
    if [[ $EUID -ne 0 ]]; then
        print_error "This script must be run as root (use sudo)"
        return 1
    fi

    # Check if apt is available
    if ! command -v apt &> /dev/null; then
        print_error "apt package manager not found. This script requires Ubuntu/Debian."
        return 1
    fi

    # Check internet connectivity
    if ! ping -c 1 -W 2 google.com &> /dev/null; then
        print_warning "No internet connectivity detected. Package downloads may fail."
    fi

    print_status "System requirements check completed."
    return 0
}

# Function to install Nginx configured for WordPress
install_nginx() {
    print_status "Installing Nginx..."
    apt update
    apt install -y nginx

    print_status "Configuring Nginx for WordPress..."

    # Backup existing config
    cp /etc/nginx/sites-available/default /etc/nginx/sites-available/default.backup.$(date +%Y%m%d_%H%M%S)

    # Determine PHP version for nginx config
    if command -v php8.2 &> /dev/null; then
        PHP_SOCKET="unix:/var/run/php/php8.2-fpm.sock"
    elif command -v php8.1 &> /dev/null; then
        PHP_SOCKET="unix:/var/run/php/php8.1-fpm.sock"
    elif command -v php8.0 &> /dev/null; then
        PHP_SOCKET="unix:/var/run/php/php8.0-fpm.sock"
    else
        PHP_SOCKET="unix:/var/run/php/php7.4-fpm.sock"  # fallback
    fi

    # Create WordPress-optimized nginx config
    cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/www/html;
    index index.php index.html index.htm index.nginx-debian.html;

    server_name _;

    location / {
        try_files \$uri \$uri/ =404;
    }

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass $PHP_SOCKET;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
    }

    location ~ /\.ht {
        deny all;
    }

    # WordPress specific optimizations
    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }

    location = /favicon.ico {
        log_not_found off;
        access_log off;
    }

    location = /robots.txt {
        allow all;
        log_not_found off;
        access_log off;
    }
}
EOF

    # Enable and start nginx
    systemctl enable nginx
    systemctl start nginx

    print_status "Nginx installed and configured successfully!"
}

# Function to install MariaDB
install_mariadb() {
    print_status "Installing MariaDB..."
    apt update
    apt install -y mariadb-server

    # Secure MariaDB installation
    print_status "Securing MariaDB installation..."
    mysql_secure_installation <<EOF

y
wordpress_password
wordpress_password
y
y
y
y
EOF

    # Create WordPress database
    print_status "Creating WordPress database..."
    mysql -u root -pwordpress_password <<EOF
CREATE DATABASE wordpress DEFAULT CHARACTER SET utf8 COLLATE utf8_unicode_ci;
CREATE USER 'wordpress'@'localhost' IDENTIFIED BY 'wordpress_password';
GRANT ALL ON wordpress.* TO 'wordpress'@'localhost';
FLUSH PRIVILEGES;
EOF

    # Enable and start mariadb
    systemctl enable mariadb
    systemctl start mariadb

    print_status "MariaDB installed and configured successfully!"
    print_warning "Default database: wordpress, user: wordpress, password: wordpress_password"
}

# Function to install PHP and required extensions
install_php() {
    print_status "Installing PHP and required extensions..."

    # Try to install PHP 8.2 first from official repositories
    print_status "Attempting to install PHP 8.2 from official repositories..."
    if package_available php8.2-fpm && apt install -y php8.2-fpm php8.2-mysql php8.2-xml php8.2-xmlrpc php8.2-curl php8.2-gd php8.2-imagick php8.2-dev php8.2-imap php8.2-mbstring php8.2-opcache php8.2-soap php8.2-zip php8.2-intl 2>/dev/null; then
        PHP_VERSION="8.2"
    else
        # Add Ondrej's PHP repository for latest PHP versions
        print_status "PHP 8.2 not available in official repositories, adding Ondrej's PHP repository..."
        apt update
        install_package software-properties-common || return 1
        add-apt-repository -y ppa:ondrej/php
        apt update

        # Try to install PHP 8.2 from PPA
        print_status "Attempting to install PHP 8.2 from PPA..."
        if package_available php8.2-fpm; then
            PHP_PACKAGES="php8.2-fpm php8.2-mysql php8.2-xml php8.2-xmlrpc php8.2-curl php8.2-gd php8.2-imagick php8.2-dev php8.2-imap php8.2-mbstring php8.2-opcache php8.2-soap php8.2-zip php8.2-intl"
            if apt install -y $PHP_PACKAGES; then
                PHP_VERSION="8.2"
            else
                print_warning "PHP 8.2 installation failed, trying PHP 8.1..."
            fi
        fi
    fi

    # Try to install PHP 8.1 if 8.2 failed
    if [ -z "$PHP_VERSION" ] && package_available php8.1-fpm; then
        print_status "Attempting to install PHP 8.1..."
        PHP_PACKAGES="php8.1-fpm php8.1-mysql php8.1-xml php8.1-xmlrpc php8.1-curl php8.1-gd php8.1-imagick php8.1-dev php8.1-imap php8.1-mbstring php8.1-opcache php8.1-soap php8.1-zip php8.1-intl"
        if apt install -y $PHP_PACKAGES; then
            PHP_VERSION="8.1"
        else
            print_warning "PHP 8.1 installation failed, trying PHP 8.0..."
        fi
    fi

    # Fallback to PHP 8.0 if 8.1 failed or not available
    if [ -z "$PHP_VERSION" ] && package_available php8.0-fpm; then
        print_status "Installing PHP 8.0..."
        PHP_PACKAGES="php8.0-fpm php8.0-mysql php8.0-xml php8.0-xmlrpc php8.0-curl php8.0-gd php8.0-imagick php8.0-dev php8.0-imap php8.0-mbstring php8.0-opcache php8.0-soap php8.0-zip php8.0-intl"
        if apt install -y $PHP_PACKAGES; then
            PHP_VERSION="8.0"
        else
            print_warning "PHP 8.0 installation failed, trying PHP 7.4..."
        fi
    fi

    # Final fallback to PHP 7.4
    if [ -z "$PHP_VERSION" ] && package_available php7.4-fpm; then
        print_status "Installing PHP 7.4..."
        PHP_PACKAGES="php7.4-fpm php7.4-mysql php7.4-xml php7.4-xmlrpc php7.4-curl php7.4-gd php7.4-imagick php7.4-dev php7.4-imap php7.4-mbstring php7.4-opcache php7.4-soap php7.4-zip php7.4-intl"
        if apt install -y $PHP_PACKAGES; then
            PHP_VERSION="7.4"
        else
            print_error "Failed to install any supported PHP version"
            return 1
        fi
    fi

    if [ -z "$PHP_VERSION" ]; then
        print_error "No supported PHP version found in repositories"
        return 1
    fi

    # Configure PHP for WordPress
    print_status "Configuring PHP $PHP_VERSION for WordPress..."

    PHP_INI="/etc/php/$PHP_VERSION/fpm/php.ini"

    if [ -f "$PHP_INI" ]; then
        # Update PHP-FPM config for better performance
        sed -i 's/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/' "$PHP_INI"
        sed -i 's/upload_max_filesize = 2M/upload_max_filesize = 64M/' "$PHP_INI"
        sed -i 's/post_max_size = 8M/post_max_size = 64M/' "$PHP_INI"
        sed -i 's/max_execution_time = 30/max_execution_time = 300/' "$PHP_INI"

        # Enable and start PHP-FPM
        systemctl enable php$PHP_VERSION-fpm
        systemctl start php$PHP_VERSION-fpm

        print_status "PHP $PHP_VERSION installed and configured successfully!"
    else
        print_error "PHP configuration file not found at $PHP_INI"
        return 1
    fi
}

# Function to upgrade PHP to 8.2
upgrade_php_to_8_2() {
    print_status "Upgrading PHP from 7.4 to 8.2..."

    # Check if PHP 7.4 is installed
    if ! systemctl is-active php7.4-fpm >/dev/null 2>&1; then
        print_error "PHP 7.4 is not installed or not running. Cannot upgrade."
        return 1
    fi

    # Try to install PHP 8.2 from official repositories first
    print_status "Attempting to install PHP 8.2 from official repositories..."
    if apt install -y php8.2-fpm php8.2-mysql php8.2-xml php8.2-xmlrpc php8.2-curl php8.2-gd php8.2-imagick php8.2-dev php8.2-imap php8.2-mbstring php8.2-opcache php8.2-soap php8.2-zip php8.2-intl 2>/dev/null; then
        print_status "PHP 8.2 installed from official repositories"
    else
        print_status "PHP 8.2 not available in official repositories, trying Ondrej PPA..."
        # Add Ondrej's repository if not present
        if ! grep -q "ondrej/php" /etc/apt/sources.list.d/* 2>/dev/null; then
            print_status "Adding Ondrej's PHP repository..."
            apt update
            apt install -y software-properties-common
            add-apt-repository -y ppa:ondrej/php
            apt update
        fi
        
        # Install PHP 8.2 packages
        print_status "Installing PHP 8.2..."
        PHP8_2_PACKAGES="php8.2-fpm php8.2-mysql php8.2-xml php8.2-xmlrpc php8.2-curl php8.2-gd php8.2-imagick php8.2-dev php8.2-imap php8.2-mbstring php8.2-opcache php8.2-soap php8.2-zip php8.2-intl"
        if ! apt install -y $PHP8_2_PACKAGES; then
            print_error "Failed to install PHP 8.2 from both official and PPA repositories"
            return 1
        fi
    fi

    # Configure PHP 8.2
    PHP_INI="/etc/php/8.2/fpm/php.ini"
    if [ -f "$PHP_INI" ]; then
        sed -i 's/;cgi.fix_pathinfo=1/cgi.fix_pathinfo=0/' "$PHP_INI"
        sed -i 's/upload_max_filesize = 2M/upload_max_filesize = 64M/' "$PHP_INI"
        sed -i 's/post_max_size = 8M/post_max_size = 64M/' "$PHP_INI"
        sed -i 's/max_execution_time = 30/max_execution_time = 300/' "$PHP_INI"
    fi

    # Stop PHP 7.4
    systemctl stop php7.4-fpm
    systemctl disable php7.4-fpm

    # Start PHP 8.2
    systemctl enable php8.2-fpm
    systemctl start php8.2-fpm

    # Update Nginx config
    if [ -f /etc/nginx/sites-available/default ]; then
        sed -i 's|unix:/var/run/php/php[0-9.]*-fpm.sock|unix:/var/run/php/php8.2-fpm.sock|' /etc/nginx/sites-available/default
        systemctl reload nginx
    fi

    # Update global variable
    PHP_VERSION="8.2"

    print_status "PHP upgraded to 8.2 successfully!"
    print_warning "PHP 7.4 is still installed. You can remove it manually if desired: apt purge php7.4*"
    return 0
}

# Function to download and setup WordPress
download_wordpress() {
    print_status "Downloading and setting up WordPress..."

    # Create directory if it doesn't exist
    mkdir -p /var/www/html

    # Download latest WordPress
    cd /tmp
    wget -O wordpress.tar.gz https://wordpress.org/latest.tar.gz

    # Extract to /var/www/html
    tar -xzf wordpress.tar.gz -C /var/www/html --strip-components=1

    # Set proper permissions
    chown -R www-data:www-data /var/www/html
    chmod -R 755 /var/www/html

    # Create wp-config.php
    cp /var/www/html/wp-config-sample.php /var/www/html/wp-config.php

    # Configure database settings in wp-config.php
    sed -i "s/database_name_here/wordpress/" /var/www/html/wp-config.php
    sed -i "s/username_here/wordpress/" /var/www/html/wp-config.php
    sed -i "s/password_here/wordpress_password/" /var/www/html/wp-config.php

    # Generate unique salts
    print_status "Generating WordPress salts..."
    SALT=$(curl -s https://api.wordpress.org/secret-key/1.1/salt/)
    sed -i "/AUTH_KEY/d; /SECURE_AUTH_KEY/d; /LOGGED_IN_KEY/d; /NONCE_KEY/d; /AUTH_SALT/d; /SECURE_AUTH_SALT/d; /LOGGED_IN_SALT/d; /NONCE_SALT/d" /var/www/html/wp-config.php
    sed -i "/define( 'DB_COLLATE', '' );/a $SALT" /var/www/html/wp-config.php

    print_status "WordPress downloaded and configured successfully!"
    print_warning "WordPress is now available at /var/www/html"
}

# Function to install WP-CLI
install_wp_cli() {
    print_status "Installing WP-CLI..."

    # Download WP-CLI
    curl -O https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar

    # Make it executable and move to PATH
    chmod +x wp-cli.phar
    mv wp-cli.phar /usr/local/bin/wp

    # Verify installation
    if command -v wp &> /dev/null; then
        print_status "WP-CLI installed successfully!"
        return 0
    else
        print_error "Failed to install WP-CLI"
        return 1
    fi
}

# Function to setup WordPress admin user
setup_wordpress_admin() {
    print_status "Setting up WordPress admin user..."

    # Change to WordPress directory
    cd /var/www/html

    # Wait for database to be ready
    sleep 5

    # Run WordPress installation
    sudo -u www-data wp core install \
        --url="http://localhost" \
        --title="WordPress Site" \
        --admin_user="admin" \
        --admin_password="admin123" \
        --admin_email="admin@example.com" \
        --allow-root

    if [ $? -eq 0 ]; then
        print_status "WordPress admin user created successfully!"
        print_warning "Admin login: admin / admin123"
        print_warning "Please change the default password after first login!"
        return 0
    else
        print_error "Failed to create WordPress admin user"
        return 1
    fi
}

# Function to install all components
install_all() {
    print_status "Installing all components (Nginx, MariaDB, PHP, WordPress)..."

    local install_errors=0

    if ! install_nginx; then
        print_error "Nginx installation failed"
        ((install_errors++))
    fi

    if ! install_mariadb; then
        print_error "MariaDB installation failed"
        ((install_errors++))
    fi

    if ! install_php; then
        print_error "PHP installation failed"
        ((install_errors++))
    fi

    if ! download_wordpress; then
        print_error "WordPress download/setup failed"
        ((install_errors++))
    fi

    if ! install_wp_cli; then
        print_error "WP-CLI installation failed"
        ((install_errors++))
    fi

    if ! setup_wordpress_admin; then
        print_error "WordPress admin setup failed"
        ((install_errors++))
    fi

    if [ $install_errors -eq 0 ]; then
        print_status "All components installed successfully!"
        print_warning "You can now access WordPress at http://your-server-ip"
        print_warning "Default database credentials:"
        print_warning "  Database: wordpress"
        print_warning "  User: wordpress"
        print_warning "  Password: wordpress_password"
        print_warning "WordPress Admin Login:"
        print_warning "  Username: admin"
        print_warning "  Password: admin123"
        print_warning "  URL: http://localhost/wp-admin/"
        print_warning "Remember to change these default credentials in production!"
    else
        print_error "$install_errors component(s) failed to install. Check the errors above."
    fi
}

# Function to show system status
show_status() {
    echo -e "${BLUE}=== System Status ===${NC}"
    echo "Nginx status:"
    systemctl is-active nginx 2>/dev/null || echo "Not installed"
    echo ""
    echo "MariaDB status:"
    systemctl is-active mariadb 2>/dev/null || echo "Not installed"
    echo ""
    echo "PHP-FPM status:"
    if systemctl is-active php8.2-fpm 2>/dev/null; then
        echo "PHP 8.2-FPM: active"
    elif systemctl is-active php8.1-fpm 2>/dev/null; then
        echo "PHP 8.1-FPM: active"
    elif systemctl is-active php8.0-fpm 2>/dev/null; then
        echo "PHP 8.0-FPM: active"
    elif systemctl is-active php7.4-fpm 2>/dev/null; then
        echo "PHP 7.4-FPM: active"
    else
        echo "PHP-FPM: not installed or not running"
    fi
    echo ""
    echo "WordPress directory:"
    if [ -d "/var/www/html" ] && [ -f "/var/www/html/wp-config.php" ]; then
        echo "WordPress is installed in /var/www/html"
    else
        echo "WordPress is not installed"
    fi
}

# Function to show WordPress URL/IP and port
show_wordpress_url() {
    echo -e "${BLUE}=== WordPress Access Information ===${NC}"

    # Get server IP addresses
    echo "Server IP addresses:"
    hostname -I 2>/dev/null || echo "Unable to determine IP addresses"

    # Check if nginx is running and get port
    if systemctl is-active nginx >/dev/null 2>&1; then
        echo ""
        echo "Nginx is running on:"
        echo "  - http://localhost"
        echo "  - http://127.0.0.1"

        # Get all IP addresses and show URLs
        for ip in $(hostname -I 2>/dev/null); do
            echo "  - http://$ip"
        done

        echo ""
        echo "Port: 80 (default HTTP port)"
        echo ""
        echo "WordPress should be accessible at the URLs above"
        echo "If you have a domain configured, replace the IP with your domain name"
    else
        print_warning "Nginx is not running. Start nginx first to access WordPress."
    fi

    # Check if WordPress is installed
    if [ -d "/var/www/html" ] && [ -f "/var/www/html/wp-config.php" ]; then
        echo ""
        echo "WordPress installation directory: /var/www/html"
        echo "WordPress configuration file: /var/www/html/wp-config.php"
    else
        print_warning "WordPress does not appear to be installed in /var/www/html"
    fi

    echo ""
    echo "Database credentials (if using default setup):"
    echo "  Database: wordpress"
    echo "  Username: wordpress"
    echo "  Password: wordpress_password"
    print_warning "Remember to change these default credentials in production!"
}

# Function to remove everything and cleanup
cleanup_all() {
    print_warning "This will remove all WordPress components and data!"
    read -p "Are you sure you want to continue? (y/N): " confirm

    if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
        print_status "Cleanup cancelled."
        return 0
    fi

    print_status "Starting cleanup process..."

    local cleanup_errors=0

    # Stop and remove services
    print_status "Stopping and removing services..."

    # Stop nginx
    if systemctl is-active nginx >/dev/null 2>&1; then
        systemctl stop nginx
        systemctl disable nginx
        print_status "Nginx stopped and disabled"
    fi

    # Stop MariaDB
    if systemctl is-active mariadb >/dev/null 2>&1; then
        systemctl stop mariadb
        systemctl disable mariadb
        print_status "MariaDB stopped and disabled"
    fi

    # Stop PHP-FPM (check all versions)
    for version in 8.2 8.1 8.0 7.4; do
        if systemctl is-active php${version}-fpm >/dev/null 2>&1; then
            systemctl stop php${version}-fpm
            systemctl disable php${version}-fpm
            print_status "PHP ${version}-FPM stopped and disabled"
        fi
    done

    # Remove packages
    print_status "Removing packages..."

    # Remove nginx
    if dpkg -l | grep -q nginx; then
        apt purge -y nginx nginx-common nginx-full
        apt autoremove -y
        print_status "Nginx packages removed"
    fi

    # Remove MariaDB
    if dpkg -l | grep -q mariadb; then
        apt purge -y mariadb-server mariadb-client mariadb-common
        apt autoremove -y
        print_status "MariaDB packages removed"
    fi

    # Remove PHP packages (all versions)
    for version in 8.2 8.1 8.0 7.4; do
        PHP_PACKAGES="php${version}-fpm php${version}-mysql php${version}-xml php${version}-xmlrpc php${version}-curl php${version}-gd php${version}-imagick php${version}-dev php${version}-imap php${version}-mbstring php${version}-opcache php${version}-soap php${version}-zip php${version}-intl"
        if apt list --installed 2>/dev/null | grep -q "php${version}"; then
            apt purge -y $PHP_PACKAGES
            print_status "PHP ${version} packages removed"
        fi
    done

    # Remove Ondrej's PHP repository if it exists
    if [ -f /etc/apt/sources.list.d/ondrej-ubuntu-php-*.list ]; then
        rm -f /etc/apt/sources.list.d/ondrej-ubuntu-php-*.list
        apt update
        print_status "PHP repository removed"
    fi

    # Remove WordPress files
    if [ -d "/var/www/html" ]; then
        print_warning "Removing WordPress directory: /var/www/html"
        rm -rf /var/www/html
        print_status "WordPress directory removed"
    fi

    # Remove nginx configuration backups
    if ls /etc/nginx/sites-available/default.backup.* >/dev/null 2>&1; then
        rm -f /etc/nginx/sites-available/default.backup.*
        print_status "Nginx configuration backups removed"
    fi

    # Clean up package cache
    apt clean
    apt autoremove -y

    # Remove temporary files
    if [ -f "/tmp/wordpress.tar.gz" ]; then
        rm -f /tmp/wordpress.tar.gz
        print_status "Temporary WordPress archive removed"
    fi

    print_status "Cleanup completed!"

    if [ $cleanup_errors -eq 0 ]; then
        print_status "All components have been successfully removed."
        print_warning "Note: Database data may still exist in /var/lib/mysql if you want to keep it."
        print_warning "To completely remove database data, you can run: rm -rf /var/lib/mysql"
    else
        print_error "$cleanup_errors error(s) occurred during cleanup."
    fi
}

# Main menu function
show_menu() {
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}  WordPress Installation Menu${NC}"
    echo -e "${BLUE}================================${NC}"
    echo "1. Install Nginx (configured for WordPress)"
    echo "2. Install MariaDB"
    echo "3. Install PHP and extensions"
    echo "4. Download and setup WordPress"
    echo "5. Install All Components"
    echo "6. Auto Setup WordPress (admin/admin123)"
    echo "7. Show System Status"
    echo "8. Show WordPress URL/IP"
    echo "9. Remove Everything and Cleanup"
    echo "10. Upgrade PHP to 8.2"
    echo "11. Exit"
    echo -e "${BLUE}================================${NC}"
}

# Main script logic
main() {
    if ! check_requirements; then
        exit 1
    fi

    while true; do
        show_menu
        read -p "Enter your choice (1-11): " choice

        case $choice in
            1)
                install_nginx
                ;;
            2)
                install_mariadb
                ;;
            3)
                install_php
                ;;
            4)
                download_wordpress
                ;;
            5)
                install_all
                ;;
            6)
                if ! install_wp_cli; then
                    print_error "WP-CLI installation failed"
                elif ! setup_wordpress_admin; then
                    print_error "WordPress admin setup failed"
                else
                    print_status "WordPress auto-setup completed!"
                    print_warning "Admin login: admin / admin123"
                    print_warning "URL: http://localhost/wp-admin/"
                fi
                ;;
            7)
                show_status
                ;;
            8)
                show_wordpress_url
                ;;
            9)
                cleanup_all
                ;;
            10)
                upgrade_php_to_8_2
                ;;
            11)
                print_status "Exiting..."
                exit 0
                ;;
            *)
                print_error "Invalid option. Please choose 1-11."
                ;;
        esac

        echo ""
        read -p "Press Enter to continue..."
        clear
    done
}

# Run main function
main