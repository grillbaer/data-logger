# Data Logger
Measure, display and log temperatures with Raspberry PI 3B / 3B+.

This is a simple hobby project for logging temperatures of my heat pump and heating system. 
Feel free to use it in your own projects (Apache License Version 2.0).

It contains some icons from [Flaticon](https://www.flaticon.com/), license [Creative Commons BY 3.0](http://creativecommons.org/licenses/by/3.0/), see [CREDITS](CREDITS.html) for details.

## Features

### Current Temperatures
Show the current readings

![Measurements View](screenshots/measurements.png)

### Temperature Graphs
Show how temperatures developed over the last 24 hours

![Graphs View](screenshots/graphs.png)

### MQTT Client
Publish all temperature readings to a MQTT broker. This allows to track and show them in common MQTT apps.
The MQTT messages contain JSON with timestamp and value:

    { "status": "ok", "timestamp": "2020-11-13T17:08:57.753064", "value": 9.697, "unit": "°C", "formatted": "9.7" }

### CSV Logging
The temperature readings are written to CSV files and held for 32 days. This also allows to immediately re-fill the graphs view after restart.

## Hardware

- Raspberry PI 3B or 3B+
- Official Raspberry PI 7" touch display, 800x480 (expensive, but well supported in Raspberry Pi OS, multi-touch)
- Official Raspberry power supply 5.1V/2.5A with additional 330uF capacitor for stabilization (Raspi is quite picky here...)
- Heat sink on Raspberry CPU (... to avoid the random crashes that may occur otherwise)
- DS 18B20 temperature sensors (1-Wire bus allows many sensors at the same GPIO port, well supported in Raspberry Pi OS)
- TSIC 306 temperature sensors (high accurracy, expensive, but already installed from a previous project)

## Platform

- Raspberry Pi OS Trixie (64-bit, with desktop)
- Python 3.13
- UI toolkit Kivy (nice and simple UIs with multi-touch support)
- Charts with Kivy Garden Graph (fast drawing)
- TSIC temperature sensors: python module tsic (sensor reading based on pigpio)
- GPIO access: pigpio (IO with precise timing), must be built from source because Trixie has no package for the daemon `pigpiod`

## Installation / Configuration

Steps last performed on Raspberry Pi OS Trixie (64-bit) in December 2026
```
# Install Raspberry Pi OS (64-bit) with desktop to SD card using Raspberry Pi Imager,
# set hostname, time zone, WLAN and SSH there and create a user "pi" with a secure password
# (another user name requires to change the path in data-logger.desktop),
# boot Raspi and ssh to it as user pi

# Required packages
sudo apt update
sudo apt full-upgrade
sudo apt install git build-essential python3-venv python3-setuptools libmtdev1t64

# Basic config
sudo raspi-config
- set boot to desktop with auto-login
- enable VNC for remote access to desktop
- enable 1-Wire
- disable screen blanking

# Serial port for powermeter IR interface support
# (will disable bluetooth that is attached to UART)
sudo raspi-config
- disable login shell over serial, but enable serial port hardware
printf '\n[all]\ndtoverlay=disable-bt\n' | sudo tee -a /boot/firmware/config.txt

# Raspi 3 with 64-bit OS only: use the dwc2 USB driver, with the default driver USB serial
# adapters stop receiving after a while ("urb stopped: -32" in dmesg)
printf '\n[all]\ndtoverlay=dwc2,dr_mode=host\n' | sudo tee -a /boot/firmware/config.txt

# Disable analog audio, it uses the same PWM hardware as pigpiod with option "-t 0"
sudo sed -i 's/^dtparam=audio=on/dtparam=audio=off/' /boot/firmware/config.txt
sudo reboot

# GPIO access for TSIC sensor support: build and install pigpio
cd ~
wget -O pigpio-79.tar.gz https://github.com/joan2937/pigpio/archive/refs/tags/v79.tar.gz
tar xzf pigpio-79.tar.gz
cd pigpio-79
make
sudo make install

# Run pigpiod as service, reachable from localhost only
sudo tee /etc/systemd/system/pigpiod.service >/dev/null <<'EOF'
[Unit]
Description=pigpio daemon

[Service]
ExecStart=/usr/local/bin/pigpiod -g -l -t 0
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
sudo systemctl daemon-reload
sudo systemctl enable --now pigpiod

# Data-logger and required python packages including Kivy in a virtual environment,
# start.sh uses the directory "venv" automatically if it exists
cd ~
git clone https://github.com/grillbaer/data-logger.git
cd data-logger
python3 -m venv venv
venv/bin/pip install -r requirements.txt

# Display backlight switch permissions
echo 'SUBSYSTEM=="backlight",RUN+="/bin/chmod 666 /sys/class/backlight/%k/brightness /sys/class/backlight/%k/bl_power"' | \
  sudo tee /etc/udev/rules.d/backlight-permissions.rules

# Bulk read permissions for DS18x20 sensors, reading many sensors is too slow without
echo 'SUBSYSTEM=="w1",ACTION=="add",KERNEL=="10-*|28-*",RUN+="/bin/chmod 666 /sys/bus/w1/devices/w1_bus_master1/therm_bulk_read"' | \
  sudo tee /etc/udev/rules.d/w1-permissions.rules

# Allow reboot and shutdown from the service view without password
echo 'pi ALL=(root) NOPASSWD: /usr/sbin/reboot, /usr/sbin/shutdown' | sudo tee /etc/sudoers.d/data-logger
sudo chmod 440 /etc/sudoers.d/data-logger
sudo visudo -c

# Manually start data-logger with simulated signals and without MQTT,
# run this in a terminal on the desktop, not via ssh
DATA_LOGGER_MOCK=1 ~/data-logger/start.sh

# Official Raspberry Pi 7" display multi-touch and fullscreen,
# the file is created by the first start
# nano ~/.kivy/config.ini:
[graphics]
...
fullscreen = 1
...
[input]
mouse = mouse
%(name)s = probesysfs,provider=hidinput
mtdev_%(name)s = probesysfs,provider=mtdev
hid_%(name)s = probesysfs,provider=hidinput
...

# For data-logger configuration change ~/data-logger/signalsourcesconfig.py

# MQTT secret and TLS certificate
cd ~/data-logger
echo "my-secret-mqtt-broker-password" >secret-mqtt-password
chmod 600 secret-mqtt-password
cp my-mqtt-broker-public-root-certificate mqtt_broker_cacert.pem
# set mqtt_broker_host: '' in signalsourcesconfig.py to disable MQTT

# Manually start data-logger with real signals, again in a terminal on the desktop
~/data-logger/start.sh

# Autostart data-logger at desktop login
mkdir -p ~/.config/autostart
ln -sf ~/data-logger/data-logger.desktop ~/.config/autostart/
sudo reboot
```

- Log files path `logs/`
- CSV files path `csv/`
- Discover the DS18B20 sensor IDs in `/sys/bus/w1/devices/` 
- Configure data logger by changing `signalsourcesconfig.py`
- Prefer WLAN to LAN to avoid power surges depending on sensor cabling!
