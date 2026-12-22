# KestrelSAT block diagram

System block diagram of KestrelSAT, the ASTRO 331 engineering-model satellite, in three sizes:

| File | Use |
|---|---|
| `KestrelSAT_block-diagram_slide-16x9.png` / `.pdf` / `.svg` | 16:9 slide: function and part name for each block |
| `KestrelSAT_block-diagram_letter.pdf` | Letter landscape: adds part numbers, pins and I²C addresses; page 2 is the parts reference |
| `KestrelSAT_block-diagram_poster-11x17.pdf` | 11×17 lab poster: adds key specs for every part |
| `KestrelSAT_parts-reference.pdf` | Parts reference table on its own (clickable links) |

The diagram is generated from `source/` (`cd source && python3 publish.py`), so edit `source/parts.py` to change a part and rebuild rather than editing the images. Needs Python 3 with `Pillow` and `segno`, Node with `playwright`, and the Inter and JetBrains Mono fonts.

## Parts list

| # | Function | Part | Part number | Key specs | Links |
|---|---|---|---|---|---|
| 1 | Solar Array | 4× Voltaic P123 mini solar panel | Adafruit 5856 | 0.6 W each at ≈6 V (≈2.4 W array); 10 SunPower mono cells, ≈22 % eff.; 65.5 × 65.5 mm, ETFE coated | [Product](https://www.adafruit.com/product/5856), [Datasheet](https://cdn-shop.adafruit.com/product-files/5856/P5856_Data+Sheet.pdf) |
| 2 | Solar Power Monitor | INA238 V/I/P monitor | Adafruit 6349 | 0–85 V bus, 15 mΩ shunt; 16-bit ADC, up to 10 A; Reads V, I, P of solar array | [Product](https://www.adafruit.com/product/6349), [Datasheet](https://www.ti.com/lit/ds/symlink/ina238.pdf), [Guide](https://learn.adafruit.com/adafruit-ina237-dc-current-voltage-power-monitor) |
| 3 | Power Conditioning & Charging | Waveshare Solar Power Manager (D) | Waveshare 26363 | MPPT solar input, 6–24 V; 1S Li-ion charging (4.2 V cutoff); Boosts battery to 5 V / 3 A out | [Product](https://www.waveshare.com/solar-power-manager-d.htm?sku=26363), [Wiki](https://www.waveshare.com/wiki/Solar_Power_Manager_(D)) |
| 4 | Battery | 1S3P 18650 Li-ion pack | 3× 18650 cells in parallel | 1 cell in series, 3 in parallel; 3.0–4.2 V, 3.7 V nominal; Protection on power manager | — |
| 5 | Battery Power Monitor | INA238 V/I/P monitor | Adafruit 6349 | 0–85 V bus, 15 mΩ shunt; 16-bit ADC, up to 10 A; Reads V, I, P in/out of battery | [Product](https://www.adafruit.com/product/6349), [Datasheet](https://www.ti.com/lit/ds/symlink/ina238.pdf), [Guide](https://learn.adafruit.com/adafruit-ina237-dc-current-voltage-power-monitor) |
| 6 | C&DH Flight Computer | Adafruit Feather RP2040 Adalogger | Adafruit 5980 | RP2040 dual Cortex-M0+ @ 133 MHz; 264 KB RAM · 8 MB flash; microSD (SPI1) · STEMMA QT · USB-C | [Product](https://www.adafruit.com/product/5980), [Guide](https://learn.adafruit.com/adafruit-feather-rp2040-adalogger), [RP2040 datasheet](https://datasheets.raspberrypi.com/rp2040/rp2040-datasheet.pdf) |
| 7 | Comm Radio | Digi XBee 3 (2.4 GHz) on SparkFun XBee Explorer Regulated | Digi XB3-24Z8PT · SparkFun WRL-11373 | 250 kbps RF, +8 dBm, ≈1.2 km line of sight; Carrier: 5 V → 3.3 V regulator | [XBee 3](https://www.digi.com/products/xbee-rf-solutions/2-4-ghz-modules/xbee3-zigbee-3), [Datasheet](https://www.digi.com/resources/library/data-sheets/ds_xbee-3-zigbee-3), [Carrier](https://www.sparkfun.com/sparkfun-xbee-explorer-regulated.html) |
| 8 | Ground Radio | XBee 3 on SparkFun XBee Explorer USB | Digi XB3-24Z8PT · SparkFun WRL-11812 | Same radio as the satellite; USB-powered, appears as COM port | [XBee 3](https://www.digi.com/products/xbee-rf-solutions/2-4-ghz-modules/xbee3-zigbee-3), [Carrier](https://www.sparkfun.com/sparkfun-xbee-explorer-usb.html) |
| 9 | Ground Station | Laptop + KestrelSAT GCS app | KestrelSAT GCS v3.3 | Sends commands, logs telemetry; Camera tab for image downlink | — |
| 10 | Reaction Wheel Driver | Pololu TB9051FTG motor driver carrier | Pololu 2997 | 4.5–28 V motor supply; 2.6 A continuous, 5 A peak; PWM up to 20 kHz | [Product](https://www.pololu.com/product/2997), [Datasheet](https://www.pololu.com/file/0J1663/TB9051FTG_datasheet_en_20190206.pdf) |
| 11 | Reaction Wheel Motor | 9.7:1 25D HP 6 V gearmotor + encoder | Pololu 4802 | 1000 RPM no-load at 6 V; 48 CPR Hall encoder (464.64 counts/output rev); Stall 2.3 kg·cm, 6 A (extrap.) | [Product](https://www.pololu.com/product/4802), [Datasheet](https://www.pololu.com/file/0J1829/pololu-25d-metal-gearmotors-rev-2-0.pdf) |
| 12 | Reaction Wheel | Flywheel on motor output shaft | KestrelSAT flywheel | Spins up or down to turn the satellite | — |
| 13 | IMU (Attitude Sensor) | ICM-20948 9-DoF IMU breakout (Qwiic) | SparkFun SEN-15335 | Accel ±2–16 g, gyro ±250–2000 °/s; Magnetometer up to ±4900 µT; On-chip digital motion processor (DMP) | [Product](https://www.sparkfun.com/sparkfun-9dof-imu-breakout-icm-20948-qwiic.html), [Datasheet](https://cdn.sparkfun.com/assets/8/4/6/4/2/ds-000189-icm-20948-datasheet-2024.pdf), [Guide](https://learn.sparkfun.com/tutorials/sparkfun-9dof-imu-icm-20948-breakout-hookup-guide) |
| 14 | Sun Sensor ADC | ADS1015 4-channel 12-bit ADC | Adafruit 1083 | 4 single-ended inputs; 12-bit, up to 3300 samples/s; Programmable gain | [Product](https://www.adafruit.com/product/1083), [Datasheet](https://www.ti.com/lit/ds/symlink/ads1015.pdf) |
| 15 | Sun Sensors | 4× phototransistor + 1 kΩ resistor | BPT-NPG3C1 | Powered by the ADC board (3.3 V); Emitter → ADC input, 1 kΩ to GND; Output rises with light | — |
| 16 | Payload Camera | Arducam Mega 3MP SPI camera, M12 lens | Arducam B0434 | 2048 × 1536, JPEG / RGB / YUV; 90° diagonal FOV, manual focus; 3.3/5 V, ≈0.6 W working | [Product](https://www.arducam.com/product/mega-3mp-color-rolling-shutter-camera-module-with-m12-lens-for-any-microcontroller/), [Docs](https://docs.arducam.com/Arduino-SPI-camera/MEGA-SPI/MEGA-SPI-Camera/) |

## Wiring colors

| Color | Signal |
|---|---|
| Red (thick) | +5 V bus from the power manager, after the power switch |
| Dark red | +3.3 V from the Adalogger to the motor encoder |
| Orange | Battery (3.0–4.2 V) |
| Amber | Solar array (≈6 V) |
| Black / red / blue / yellow cable | STEMMA QT (Qwiic) I²C: GND / 3.3 V / SDA / SCL |
| Green | UART serial to the XBee |
| Violet | SPI to the camera |
| Pink | PWM motor commands |
| Teal | Encoder A/B from the reaction wheel motor |
| Dark gray | Motor drive (OUT1/OUT2) |
| Lime | Analog sun sensor voltages |
| Dashed slate | USB |
| Dashed blue | 2.4 GHz RF link |
