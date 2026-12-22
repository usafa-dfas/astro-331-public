/*---------------------------------------------------------------------------------------------*/
// KestrelSAT pin map.
//
// PlatformIO tells the compiler which board it is building for (see platformio.ini), and the
// matching block below is used. Every pin is 3.3 V only. Never connect 5 V to a pin.
/*---------------------------------------------------------------------------------------------*/
#pragma once

#if defined(ARDUINO_ADAFRUIT_FEATHER_RP2040_ADALOGGER)
// ---- Adafruit Feather RP2040 Adalogger (the standard KestrelSAT board) ----------------------
#define XBEE_SERIAL       Serial1  // XBee DOUT -> pin RX,  XBee DIN -> pin TX
#define SD_CS_PIN         23       // microSD card slot (built in)
#define MOTOR_PWM_1_PIN   9        // reaction wheel motor driver
#define MOTOR_PWM_2_PIN   10
#define ENCODER_PIN_A     11       // reaction wheel encoder
#define ENCODER_PIN_B     12
#define CAMERA_CS_PIN     25       // camera (Lab 5)

#elif defined(ESP32)
// ---- SparkFun Thing Plus C, ESP32 WROOM (the previous KestrelSAT board) ---------------------
#define XBEE_SERIAL       Serial2
#define XBEE_RX_PIN       16       // XBee DOUT -> pin 16
#define XBEE_TX_PIN       17       // XBee DIN  -> pin 17
#define SD_CS_PIN         5
#define MOTOR_PWM_1_PIN   33
#define MOTOR_PWM_2_PIN   15
#define ENCODER_PIN_A     14
#define ENCODER_PIN_B     32
#define CAMERA_CS_PIN     12

#else
#error "Unknown board. Set default_envs in platformio.ini to adalogger_rp2040 or esp32thing_plus."
#endif
