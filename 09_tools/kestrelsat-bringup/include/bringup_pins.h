/*---------------------------------------------------------------------------------------------*/
// KestrelSAT pin map used by the bring-up sketch.
//
// PlatformIO tells the compiler which board it is building for (see platformio.ini), and the
// matching block below is used. These RP2040 pin choices are PROPOSED: if the bring-up shows
// a better choice, change it here, and the same numbers will move into the lab code.
//
// Every pin is 3.3 V only. Never connect 5 V to a pin.
/*---------------------------------------------------------------------------------------------*/
#pragma once

#if defined(ARDUINO_ADAFRUIT_FEATHER_RP2040_ADALOGGER)
// ---- Adafruit Feather RP2040 Adalogger (env:adalogger_rp2040) -------------------------------
#define KESTRELSAT_BOARD          "Feather RP2040 Adalogger"

// XBee: the Feather TX/RX pins are the RP2040's hardware "Serial1" port.
//   XBee DOUT (its transmit pin) -> Adalogger RX (GP1)
//   XBee DIN  (its receive pin)  -> Adalogger TX (GP0)
#define XBEE_SERIAL         Serial1

// SD card: built into the Adalogger, on its own SPI bus ("SPI1"). Chip select is GP23.
#define SD_CS_PIN           PIN_SD_DAT3_CS

// Sun sensors: the Adalogger's only four analog inputs.
#define SUN_PLUS_X_PIN      A0
#define SUN_PLUS_Y_PIN      A1
#define SUN_MINUS_X_PIN     A2
#define SUN_MINUS_Y_PIN     A3

// Reaction wheel motor driver (TB9051FTG) and its encoder. PROPOSED pins, labelled as on the board.
#define MOTOR_PWM_1_PIN     9    // pin "9"
#define MOTOR_PWM_2_PIN     10   // pin "10"
#define ENCODER_PIN_A       11   // pin "11"
#define ENCODER_PIN_B       12   // pin "12"

// Camera chip select used by Lab 5 (listed so nothing else is wired to it).
#define CAMERA_CS_PIN       25

#elif defined(ESP32)
// ---- SparkFun Thing Plus C, ESP32 WROOM (env:esp32thing_plus): today's wiring --------------
#define KESTRELSAT_BOARD          "Thing Plus ESP32"

#define XBEE_SERIAL         Serial2
#define XBEE_RX_PIN         16   // ESP32 RX <- XBee DOUT
#define XBEE_TX_PIN         17   // ESP32 TX -> XBee DIN

#define SD_CS_PIN           5

#define SUN_PLUS_X_PIN      A0
#define SUN_PLUS_Y_PIN      A1
#define SUN_MINUS_X_PIN     A2
#define SUN_MINUS_Y_PIN     A3

#define MOTOR_PWM_1_PIN     33
#define MOTOR_PWM_2_PIN     15
#define ENCODER_PIN_A       14
#define ENCODER_PIN_B       32

#define CAMERA_CS_PIN       12

#else
#error "Unsupported board. Set default_envs in platformio.ini to adalogger_rp2040 or esp32thing_plus."
#endif

// I2C addresses (the same on both boards)
#define INA238_SOLAR_ADDR   0x40   // solar panel INA238 (factory address, as in Lab 3)
#define INA238_BATTERY_ADDR 0x44   // battery INA238 (A1 address jumper soldered closed)

// Which way current flows through each INA238. The chip reads + when current flows from
// VIN+ to VIN-. Multiplying by -1 flips that.
//   Solar:   array + on VIN+, power manager on VIN-,   so + = power coming from the panels
//   Battery: battery + on VIN+, power manager on VIN-, so the chip reads + when DISCHARGING.
//            We flip it so that + = charging and - = discharging.
#define SOLAR_CURRENT_SIGN    1
#define BATTERY_CURRENT_SIGN -1

#define ADS1015_ADDR        0x48   // sun sensor ADC (factory address)
#define IMU_ADDR_AD0_HIGH   0x69   // ICM-20948 (the lab code uses AD0 = 1)
#define MAX17048_ADDR       0x36   // fuel gauge on the ESP32 Thing Plus only

// Reaction wheel encoder counts for one turn of the wheel = motor counts x gear ratio.
//   Pololu 4802 (6 V, 25D):   48 x 9.68 = 464.64
//   Pololu 4758 (12 V, 37D):  64 x 10   = 640   (older kits: change the number below)
#define ENCODER_COUNTS_PER_WHEEL_REV  464.64

// Throttle ramp: how fast the throttle may change, in fraction of full throttle per second.
// 0.5 means 2 s from stopped to full. A sudden full-throttle start of the 4802 can draw about
// 5 A, more than the 3 A that the 5 V supply is rated for.
#define THROTTLE_RAMP_PER_S  0.5
#define XBEE_BAUD           115200  // set by the new XCTU profiles (BD = 7)
