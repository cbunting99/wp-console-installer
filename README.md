# WordPress Console Installer

A Bash script with a menu-driven interface to automate the installation, configuration, and management of a complete WordPress 6.8.2 stack on Ubuntu/Debian systems.

## Features

- **Automated Installation**: Install Nginx, MariaDB, PHP, and WordPress with optimized configurations
- **Menu-Driven Interface**: Easy-to-use console menu for all operations
- **Component Management**: Install individual components or everything at once
- **WordPress Setup**: Automatic download, configuration, and admin user creation
- **System Status**: Check the status of installed components
- **Cleanup**: Remove all components and data when needed
- **PHP Version Management**: Install and upgrade PHP versions (7.4, 8.0, 8.1, 8.2)
- **WP-CLI Integration**: Install and use WordPress CLI for management

## Prerequisites

- Ubuntu or Debian-based Linux distribution
- Root privileges (run with `sudo`)
- Internet connection for package downloads
- At least 1GB of free disk space
- Basic knowledge of Linux command line

## Installation

1. Clone or download this repository
2. Make the script executable:
   ```bash
   chmod +x install_wordpress.sh
   ```
3. Run the script as root:
   ```bash
   sudo ./install_wordpress.sh
   ```

## Usage

After running the script, you'll see a menu with the following options:

1. **Install Nginx** - Installs and configures Nginx web server optimized for WordPress
2. **Install MariaDB** - Installs MariaDB database server with WordPress database setup
3. **Install PHP** - Installs PHP-FPM with all required WordPress extensions
4. **Download and Setup WordPress** - Downloads WordPress 6.8.2 and configures it
5. **Install All Components** - Runs options 1-4 automatically
6. **Auto Setup WordPress** - Creates WordPress admin user and completes installation
7. **Show System Status** - Displays status of all installed components
8. **Show WordPress URL/IP** - Shows server IP addresses and access URLs
9. **Remove Everything and Cleanup** - Removes all installed components and data
10. **Upgrade PHP to 8.2** - Upgrades PHP from 7.4 to 8.2
11. **Exit** - Exit the script

## Default Configuration

### Database
- **Database Name**: `wordpress`
- **Username**: `wordpress`
- **Password**: `wordpress_password`

### WordPress Admin
- **Username**: `admin`
- **Password**: `admin123`
- **Email**: `admin@example.com`

### Web Server
- **Port**: 80
- **Document Root**: `/var/www/html`
- **Server**: Nginx with PHP-FPM

## Important Notes

⚠️ **Security Warning**: This script uses default passwords for demonstration purposes. **Never use these defaults in production!**

- Change all default passwords immediately after installation
- Configure proper firewall rules
- Set up SSL/TLS certificates for HTTPS
- Regularly update all components
- Use strong, unique passwords for all accounts

## System Requirements

- **OS**: Ubuntu 18.04+ or Debian 10+
- **RAM**: Minimum 512MB, recommended 1GB+
- **Storage**: 1GB+ free space
- **Network**: Internet connection required for downloads

## Troubleshooting

### Common Issues

1. **Permission Denied**: Make sure you're running the script as root with `sudo`
2. **Package Installation Fails**: Ensure your package lists are up to date with `sudo apt update`
3. **PHP Installation Issues**: The script tries multiple PHP versions and repositories automatically
4. **Database Connection Issues**: Check MariaDB service status with `sudo systemctl status mariadb`

### Logs and Debugging

- Check system logs: `sudo journalctl -u nginx`, `sudo journalctl -u mariadb`
- PHP-FPM logs: `/var/log/php*/fpm/php-fpm.log`
- Nginx logs: `/var/log/nginx/error.log`

## Contributing

This script is provided as-is for educational and automation purposes. Feel free to modify and improve it according to your needs.

## License

Copyright (c) 2025 Chris Bunting. All rights reserved.

## Disclaimer

This script is provided for educational and automation purposes. Use at your own risk. The author is not responsible for any data loss, system damage, or security issues that may arise from using this script.
