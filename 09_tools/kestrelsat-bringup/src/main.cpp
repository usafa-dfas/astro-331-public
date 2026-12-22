/* KestrelSAT hardware bring-up
* ===========================================================
* Purpose: check, one at a time, that every KestrelSAT peripheral works on the
*          Feather RP2040 Adalogger (or the ESP32 Thing Plus) before the lab
*          code is moved to the new XBee protocol.
* How to use:
*   1. Upload, then open the Serial Monitor (or KestrelSAT GCS, Direct
*      Connection) at 115200 baud.
*   2. The quick checks run once at start-up and print PASS / FAIL / WARN.
*   3. Then use the menu (type a letter and press Enter) for the checks that
*      move the wheel, use the radio, or stream live readings.
* =========================================================== */

/*---------------------------------------------------------------------------------------------*/
// Library includes:
/*---------------------------------------------------------------------------------------------*/
#include <Arduino.h>
#include <Wire.h>                 // I2C: INA238s and IMU
#include <SPI.h>                  // SPI: SD card
#include <SdFat.h>                // SD card file system
#include <Adafruit_INA238.h>      // voltage / current sensors
#include <Adafruit_ADS1X15.h>     // ADS1015 analog-to-digital converter (sun sensors)
#include <ICM_20948.h>            // IMU (gyro, accelerometer, magnetometer)
#include <TB9051FTGMotorCarrier.h> // reaction wheel motor driver
#include "bringup_pins.h"         // every pin number, for both boards
#if defined(ARDUINO_ARCH_RP2040)
#include <Adafruit_NeoPixel.h>    // the Adalogger's RGB status LED
#endif

/*---------------------------------------------------------------------------------------------*/
// Globals:
/*---------------------------------------------------------------------------------------------*/
SdFat sd;                                         // SD card
Adafruit_INA238 inaSolar;                         // solar panel V and I
Adafruit_INA238 inaBattery;                       // battery V and I
Adafruit_ADS1015 ads;                             // sun sensor ADC
bool adsFound = false;                            // true if the ADS1015 answered
ICM_20948_I2C imu;                                // IMU
TB9051FTGMotorCarrier motor{MOTOR_PWM_1_PIN, MOTOR_PWM_2_PIN};

#if defined(ARDUINO_ARCH_RP2040)
Adafruit_NeoPixel statusPixel(1, PIN_NEOPIXEL, NEO_GRB + NEO_KHZ800);
#endif

// Encoder count. "volatile" because the interrupt routine below changes it.
volatile long encoderCount = 0;

// Results of the start-up checks, so the summary can list them at the end.
int numPass = 0, numFail = 0, numWarn = 0;

/*---------------------------------------------------------------------------------------------*/
// Small helpers:
/*---------------------------------------------------------------------------------------------*/

// Set the RGB status LED. Each color is 0 (off) to 255 (full).
void setStatusColor(uint8_t red, uint8_t green, uint8_t blue) {
#if defined(ARDUINO_ARCH_RP2040)
  statusPixel.setPixelColor(0, statusPixel.Color(red, green, blue));
  statusPixel.show();
#else
  neopixelWrite(RGB_BUILTIN, red, green, blue);
#endif
}

// Print one result line, e.g. "[PASS] SD card: write and read back OK", and count it.
void report(const char *result, const char *item, const String &detail) {
  Serial.print("[");
  Serial.print(result);
  Serial.print("] ");
  Serial.print(item);
  Serial.print(": ");
  Serial.println(detail);
  if (strcmp(result, "PASS") == 0) numPass++;
  else if (strcmp(result, "FAIL") == 0) numFail++;
  else numWarn++;
}

// Wait for the user to type something (or for timeout_ms), then clear what they typed.
// Returns the first character typed, or 0 if nothing arrived in time.
char waitForKey(uint32_t timeout_ms) {
  uint32_t start = millis();
  while (!Serial.available() && millis() - start < timeout_ms) delay(5);
  char c = Serial.available() ? Serial.read() : 0;
  delay(20);
  while (Serial.available()) Serial.read();
  return c;
}

/*---------------------------------------------------------------------------------------------*/
// Encoder: count every edge on both encoder wires ("full quadrature", 4 counts per slot).
/*---------------------------------------------------------------------------------------------*/
// The ESP32 needs interrupt code placed in fast RAM; the RP2040 does not.
#if defined(ESP32)
#define ISR_ATTR IRAM_ATTR
#else
#define ISR_ATTR
#endif

// Runs automatically every time either encoder wire changes. The two wires (A and B) make a
// 2-bit number; comparing it with the previous one tells us which way the wheel moved.
void ISR_ATTR encoderISR() {
  static uint8_t previous = 0;
  uint8_t now = (digitalRead(ENCODER_PIN_A) << 1) | digitalRead(ENCODER_PIN_B);
  // Row = previous state, column = new state. +1 / -1 = one step either way, 0 = no move.
  static const int8_t step[16] = {0, -1, 1, 0,  1, 0, 0, -1,  -1, 0, 0, 1,  0, 1, -1, 0};
  encoderCount += step[(previous << 2) | now];
  previous = now;
}

// Read the encoder count safely (interrupts are paused for the instant it takes to copy it).
long readEncoder() {
  noInterrupts();
  long count = encoderCount;
  interrupts();
  return count;
}

/*---------------------------------------------------------------------------------------------*/
// Start-up checks (nothing moves, the radio only listens):
/*---------------------------------------------------------------------------------------------*/

// List every device that answers on the I2C bus.
void checkI2CBus() {
  String found = "";
  for (uint8_t addr = 1; addr < 127; addr++) {
    Wire.beginTransmission(addr);
    if (Wire.endTransmission() == 0) {
      found += "0x" + String(addr, HEX) + " ";
    }
  }
  if (found.length() == 0) report("FAIL", "I2C bus", "no devices answered. Check SDA/SCL and 3.3 V.");
  else report("PASS", "I2C bus", "devices at " + found);
}

// Start one INA238 and print a voltage and current reading.
void checkINA238(Adafruit_INA238 &ina, uint8_t address, const char *name, float maxCurrent_A, int currentSign) {
  if (!ina.begin(address, &Wire)) {
    report("FAIL", name, "no INA238 at 0x" + String(address, HEX) + ". Check wiring and address jumper.");
    return;
  }
  ina.setShunt(0.015, maxCurrent_A);        // 0.015 ohm shunt on the breakout
  ina.setAveragingCount(INA2XX_COUNT_16);
  delay(50);
  float volts = ina.getBusVoltage_V();
  float milliamps = currentSign * ina.getCurrent_mA();   // sign: see bringup_pins.h
  report("PASS", name, String(volts, 3) + " V, " + String(milliamps, 1) + " mA");
}

// Start the IMU and read the gyro and magnetometer once.
void checkIMU() {
  if (imu.begin(Wire, 1) != ICM_20948_Stat_Ok) {   // 1 = AD0 high, address 0x69
    report("FAIL", "IMU (ICM-20948)", "not found at 0x69");
    return;
  }
  delay(100);
  imu.getAGMT();
  report("PASS", "IMU (ICM-20948)", "gyro Z " + String(imu.gyrZ(), 2) + " dps, mag X " +
         String(imu.magX(), 1) + " uT, mag Y " + String(imu.magY(), 1) + " uT");
}

// Start the SD card, write a small file, read it back, then delete it.
void checkSD() {
#if defined(ARDUINO_ARCH_RP2040)
  // The Adalogger's card has its own SPI bus (SPI1), so nothing else can interfere with it.
  bool started = sd.begin(SdSpiConfig(SD_CS_PIN, DEDICATED_SPI, SD_SCK_MHZ(16), &SPI1));
#else
  bool started = sd.begin(SdSpiConfig(SD_CS_PIN, SHARED_SPI, SD_SCK_MHZ(25)));
#endif
  if (!started) {
    report("FAIL", "SD card", "would not start. Is a card inserted?");
    return;
  }
  const char *testName = "bringup_test.txt";
  const char *testText = "KestrelSAT bring-up test line";
  FsFile file = sd.open(testName, O_WRONLY | O_CREAT | O_TRUNC);
  file.println(testText);
  file.close();

  file = sd.open(testName, O_RDONLY);
  String readBack = file.readStringUntil('\n');
  file.close();
  sd.remove(testName);
  readBack.trim();

  if (readBack == testText) report("PASS", "SD card", "write and read back OK");
  else report("FAIL", "SD card", "read back \"" + readBack + "\"");
}

// Print-ready sun sensor voltages read by the ADS1015 (its inputs A0-A3 = +X, +Y, -X, -Y).
String readSunSensorsADS() {
  String line = "";
  const char *label[] = {"+X ", "  +Y ", "  -X ", "  -Y "};
  for (int i = 0; i < 4; i++) {
    line += label[i] + String(ads.computeVolts(ads.readADC_SingleEnded(i)), 3);
  }
  return line + " V";
}

// The same, but read by the MCU's own analog pins A0-A3 (12-bit: 4095 counts = 3.3 V).
String readSunSensorsMCU() {
  String line = "";
  const char *label[] = {"+X ", "  +Y ", "  -X ", "  -Y "};
  const int pin[] = {SUN_PLUS_X_PIN, SUN_PLUS_Y_PIN, SUN_MINUS_X_PIN, SUN_MINUS_Y_PIN};
  for (int i = 0; i < 4; i++) {
    line += label[i] + String(analogRead(pin[i]) * 3.3 / 4095, 3);
  }
  return line + " V";
}

// Read the sun sensors from the ADS1015, or from the MCU's own pins if there is no ADS1015.
String readSunSensors() {
  if (adsFound) return "ADS1015: " + readSunSensorsADS();
  return "MCU pins A0-A3: " + readSunSensorsMCU();
}

// Find the ADS1015 and read the sun sensors once. This prints INFO and not PASS because
// only shining a light on each sensor (menu 's') proves that it works.
void checkSunSensors() {
  analogReadResolution(12);
  adsFound = ads.begin(ADS1015_ADDR, &Wire);
  if (adsFound) ads.setGain(GAIN_ONE);       // measures up to 4.096 V, enough for 3.3 V signals
  else report("WARN", "Sun sensor ADC (ADS1015)", "not found at 0x48. Reading the MCU's analog pins instead.");
  Serial.println("[INFO] Sun sensors, " + readSunSensors());
  Serial.println("[INFO] Use menu 's' and shine a light on each sensor to test them.");
}

/*---------------------------------------------------------------------------------------------*/
// XBee checks:
/*---------------------------------------------------------------------------------------------*/

// Read characters from the XBee until a carriage return or until timeout_ms passes.
String readXBeeReply(uint32_t timeout_ms) {
  String reply = "";
  uint32_t start = millis();
  while (millis() - start < timeout_ms) {
    if (XBEE_SERIAL.available()) {
      char c = XBEE_SERIAL.read();
      if (c == '\r') break;
      reply += c;
    }
  }
  return reply;
}

// Start the XBee serial port at a given speed.
void startXBeeSerial(uint32_t baud) {
#if defined(ESP32)
  XBEE_SERIAL.begin(baud, SERIAL_8N1, XBEE_RX_PIN, XBEE_TX_PIN);
#else
  XBEE_SERIAL.begin(baud);
#endif
}

// Put the XBee in command mode ("+++"), read its settings, then return it to normal.
// Success proves both wires work: MCU -> XBee (DIN) and XBee -> MCU (DOUT).
bool readXBeeSettings(uint32_t baud) {
  startXBeeSerial(baud);
  while (XBEE_SERIAL.available()) XBEE_SERIAL.read();
  delay(1100);                       // the XBee needs 1 s of silence before "+++"
  XBEE_SERIAL.print("+++");
  if (readXBeeReply(2500) != "OK") return false;

  // Each setting: the AT command and what it means.
  const char *commands[] = {"VR", "AP", "BD", "ID", "CH", "DL", "PL", "MY"};
  const char *meanings[] = {"firmware", "mode (0 = transparent)", "baud (7 = 115200)",
                            "PAN ID", "channel", "destination", "power level", "16-bit address"};
  for (int i = 0; i < 8; i++) {
    XBEE_SERIAL.print("AT");
    XBEE_SERIAL.print(commands[i]);
    XBEE_SERIAL.print('\r');
    String value = readXBeeReply(500);
    Serial.print("         AT");
    Serial.print(commands[i]);
    Serial.print(" = ");
    Serial.print(value);
    Serial.print("   (");
    Serial.print(meanings[i]);
    Serial.println(")");
  }
  XBEE_SERIAL.print("ATCN\r");       // leave command mode without saving anything
  readXBeeReply(500);
  return true;
}

// Menu 'x': talk to the KestrelSAT XBee and report its settings.
void checkXBeeSettings() {
  Serial.println("[INFO] Reading the KestrelSAT XBee settings (about 3 s)...");
  if (readXBeeSettings(XBEE_BAUD)) {
    report("PASS", "XBee wiring", "radio answered at 115200 baud (settings listed above)");
  } else if (readXBeeSettings(9600)) {
    report("WARN", "XBee wiring", "radio answered only at 9600 baud: load KestrelSAT_sat_profile_2014.xpro");
  } else {
    report("FAIL", "XBee wiring", "no answer at 115200 or 9600. Check DOUT->RX, DIN->TX, 5 V and GND.");
  }
  startXBeeSerial(XBEE_BAUD);
}

// Menu 'u': send a numbered line every second and show anything the ground sends back.
// Use a ground XBee in XCTU (or the GCS) to watch the downlink and type replies.
void xbeeLinkTest() {
  Serial.println("[INFO] Link test: sending \"bring-up hello N\" each second over XBee.");
  Serial.println("[INFO] Anything received from the ground is shown below. Press Enter to stop.");
  startXBeeSerial(XBEE_BAUD);
  uint32_t lastSend = 0;
  int count = 0;
  while (!Serial.available()) {
    if (millis() - lastSend >= 1000) {
      lastSend = millis();
      count++;
      XBEE_SERIAL.print("bring-up hello ");
      XBEE_SERIAL.println(count);
    }
    while (XBEE_SERIAL.available()) Serial.write(XBEE_SERIAL.read());  // uplink -> USB
  }
  waitForKey(0);
  Serial.println("\n[INFO] Link test stopped.");
}

/*---------------------------------------------------------------------------------------------*/
// Interactive checks:
/*---------------------------------------------------------------------------------------------*/

// Change the wheel throttle gradually instead of all at once, to limit the current it draws.
// Throttle is -1.0 (full backward) to +1.0 (full forward).
void rampThrottleTo(float target) {
  static float throttle = 0.0;                         // remembers the present throttle
  const float step = THROTTLE_RAMP_PER_S * 0.01;       // change allowed every 10 ms
  while (throttle != target) {
    if (fabs(target - throttle) <= step) throttle = target;   // close enough: finish exactly
    else if (target > throttle) throttle += step;
    else throttle -= step;
    motor.setOutput(throttle);
    delay(10);
  }
}

// Menu 'm': run the wheel forward then backward and check the encoder counts both ways.
void checkMotorAndEncoder() {
  Serial.println("[CAUTION] The reaction wheel will spin for about 20 s. Press Enter to start, or wait 10 s to cancel.");
  if (waitForKey(10000) == 0) {
    Serial.println("[INFO] Motor check cancelled.");
    return;
  }
  const float throttle[] = {0.5, -0.5, 1.0};          // 50% forward, 50% backward, 100% forward
  const char *label[] = {"+50%", "-50%", "+100%"};
  long counts[3];
  for (int i = 0; i < 3; i++) {
    rampThrottleTo(throttle[i]);
    delay(2000);                                       // let the wheel reach a steady speed
    long before = readEncoder();
    delay(1000);                                       // count for exactly 1 s
    counts[i] = readEncoder() - before;
    rampThrottleTo(0);
    delay(1000);                                       // let the wheel stop
    float rpm = counts[i] * 60.0 / ENCODER_COUNTS_PER_WHEEL_REV;
    Serial.print("         ");
    Serial.print(label[i]);
    Serial.print(": ");
    Serial.print(counts[i]);
    Serial.print(" counts in 1 s = ");
    Serial.print(rpm, 0);
    Serial.println(" RPM");
  }
  if (counts[0] == 0 && counts[1] == 0) {
    report("FAIL", "Motor / encoder", "no encoder counts. Did the wheel turn? Check the encoder wires and its power.");
  } else if ((counts[0] > 0) == (counts[1] > 0)) {
    report("FAIL", "Motor / encoder", "counts have the same sign both ways. Check the motor or encoder wiring.");
  } else {
    report("PASS", "Motor / encoder", "wheel turns both ways and the encoder follows it");
  }
}

// Menu 's': print the sun sensors twice a second until the user presses Enter.
void streamSunSensors() {
  Serial.println("[INFO] Shine a light on each sensor. Press Enter to stop.");
  while (!Serial.available()) {
    Serial.println(readSunSensors());
    delay(500);
  }
  waitForKey(0);                             // clear what the user typed
  Serial.println("[INFO] Sun sensor readings stopped.");
}

// Menu 'p': print solar and battery readings for 10 s.
void streamPower() {
  Serial.println("[INFO] Power for 10 s. Battery current: + = charging, - = discharging.");
  for (int i = 0; i < 20; i++) {
    Serial.print("solar ");
    Serial.print(inaSolar.getBusVoltage_V(), 3);   Serial.print(" V ");
    Serial.print(SOLAR_CURRENT_SIGN * inaSolar.getCurrent_mA(), 1);     Serial.print(" mA | battery ");
    Serial.print(inaBattery.getBusVoltage_V(), 3); Serial.print(" V ");
    Serial.print(BATTERY_CURRENT_SIGN * inaBattery.getCurrent_mA(), 1);   Serial.println(" mA");
    delay(500);
  }
}

void showMenu() {
  Serial.println("\n--------------------------------------------------");
  Serial.println("[MENU] Type a letter and press Enter:");
  Serial.println("  a  Run the quick checks again");
  Serial.println("  x  Read the KestrelSAT XBee settings (tests both XBee wires)");
  Serial.println("  u  XBee link test: send to the ground, show what comes back");
  Serial.println("  m  Spin the reaction wheel and check the encoder");
  Serial.println("  s  Show sun sensor readings until you press Enter");
  Serial.println("  p  Show solar and battery power for 10 s");
  Serial.println("--------------------------------------------------");
}

void runQuickChecks() {
  numPass = numFail = numWarn = 0;
  Serial.println("\n[INFO] Quick checks on " KESTRELSAT_BOARD ":");
  checkI2CBus();
  checkINA238(inaSolar, INA238_SOLAR_ADDR, "INA238 solar (0x40)", 0.5, SOLAR_CURRENT_SIGN);
  checkINA238(inaBattery, INA238_BATTERY_ADDR, "INA238 battery (0x44)", 10.0, BATTERY_CURRENT_SIGN);  // motor starts can exceed 3 A
  checkIMU();
  checkSD();
  checkSunSensors();
  Serial.print("[INFO] Done: ");
  Serial.print(numPass);  Serial.print(" pass, ");
  Serial.print(numWarn);  Serial.print(" warning, ");
  Serial.print(numFail);  Serial.println(" fail.");
  // LED: green = all passed, yellow = warnings only, red = something failed.
  if (numFail > 0) setStatusColor(40, 0, 0);
  else if (numWarn > 0) setStatusColor(40, 40, 0);
  else setStatusColor(0, 40, 0);
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// SETUP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void setup() {
  Serial.begin(115200);
  while (!Serial) delay(10);          // wait until the Serial Monitor is open

#if defined(ARDUINO_ARCH_RP2040)
  statusPixel.begin();
  analogWriteFreq(20000);             // motor PWM above hearing range (no whine)
#endif
  setStatusColor(0, 0, 40);           // blue = checks running

  Wire.begin();                       // I2C
  startXBeeSerial(XBEE_BAUD);         // XBee serial port

  motor.enable();
  motor.setOutput(0);                 // make sure the wheel is stopped
  pinMode(ENCODER_PIN_A, INPUT_PULLUP);
  pinMode(ENCODER_PIN_B, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(ENCODER_PIN_A), encoderISR, CHANGE);
  attachInterrupt(digitalPinToInterrupt(ENCODER_PIN_B), encoderISR, CHANGE);

  Serial.println("\n[INFO] KestrelSAT bring-up, " KESTRELSAT_BOARD);
  runQuickChecks();
  showMenu();
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// MAIN LOOP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void loop() {
  char choice = waitForKey(60000);
  switch (choice) {
    case 'a': runQuickChecks();        break;
    case 'x': checkXBeeSettings();     break;
    case 'u': xbeeLinkTest();          break;
    case 'm': checkMotorAndEncoder();  break;
    case 's': streamSunSensors();      break;
    case 'p': streamPower();           break;
    case 0:   break;                   // nothing typed for 60 s: just show the menu again
    default:  Serial.println("[CAUTION] Unknown choice."); break;
  }
  showMenu();
}
