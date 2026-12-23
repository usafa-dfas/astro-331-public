/* Astro331_Lab7_Code
* ===========================================================
* Created by: Lt Col Wyatt Harris, Spring 2026
* Updated for Spring 2027: RP2040 Adalogger, numbered commands and data lines
* Description: Use this code IAW Astro 331 Lab 7 instructions.
* Project: Attitude Control Lab
*
* How it works:
*   - Once a second KestrelSAT sends a heartbeat, so the ground knows it is alive.
*   - The ground sends a command, which is a number. Send 1 to see the menu.
*   - Command 60 runs the Lab 6 test. Commands 70 to 73 run the reaction wheel.
*   - Command 0 stops the running test and the wheel.
*   Everything goes over both the USB cable and the XBee radio.
*
* Files:
*   src/main.cpp                 this file: the sensors, the menu and the tests
*   include/link.h               how to send data and read commands
*   include/sd_files.h           how to save data on the SD card
*   include/reaction_wheel.h     how to run the wheel and measure its speed
*   include/power_sensors.h      solar panel and battery voltage and current
*   include/kestrelsat_pins.h    pin numbers, sensor addresses, wheel constants
* =========================================================== */

/*---------------------------------------------------------------------------------------------*/
// Library includes:
/*---------------------------------------------------------------------------------------------*/
#include <Arduino.h>          // Main Arduino library
#include <Wire.h>             // I2C communication
#include <Adafruit_ADS1X15.h> // ADS1015 analog-to-digital converter (reads the sun sensors)
#include <ICM_20948.h>        // IMU: gyroscope and magnetometer
#include "kestrelsat_pins.h"  // Pin numbers and sensor addresses
#include "link.h"             // Talk to the ground station: say(), tlm, readCommand()
#include "sd_files.h"         // Save data on the SD card
#include "status_led.h"       // RGB status LED: setStatusColor()
#include "power_sensors.h"    // Solar panel and battery voltage and current
#include "reaction_wheel.h"   // Reaction wheel throttle and speed

/*---------------------------------------------------------------------------------------------*/
// Globals:
/*---------------------------------------------------------------------------------------------*/
ICM_20948_I2C imu;                      // gyroscope and magnetometer
Adafruit_ADS1015 sunSensorADC;          // turns the sun sensor voltages into numbers
bool imuFound = false;                  // true once the IMU has answered
bool sunSensorFound = false;            // true once the ADS1015 has answered

const unsigned long POINT_INTERVAL = 50;    // time between test points (ms)

// The latest readings (see readSensors()):
float gyro_Z;                                             // deg/s about the Z axis
float mag_X, mag_Y;                                       // magnetic field (microtesla)
float sun_plusX, sun_plusY, sun_minusX, sun_minusY;       // sun sensor voltages (V)
float sun_X = 0, sun_Y = 0;                               // brightness along X and Y
float sun_direction;                                      // 0 to 360 deg, 0 = +X, 90 = +Y

/*---------------------------------------------------------------------------------------------*/
// Function Prototypes (see definitions after loop()):
/*---------------------------------------------------------------------------------------------*/
void startSensors();
void readSensors();
void findSunDirection();
void sendHeartbeat();
void doCommand(const Command &command);
void showMenu();
void sendStatus();
void runLab6Test(const Command &command);
void runTestA(const Command &command);
void runTestB(const Command &command);
float testBThrottle(unsigned long time);
void setThrottle(const Command &command);
void streamWheelSpeed(const Command &command);
void showReady();

/////////////////////////////////////////////////////////////////////////////////////////////////
// SETUP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void setup() {
  startWheel();                     // First of all, make sure the wheel is stopped
  linkBegin();                      // Start the USB and XBee links
  pinMode(LED_BUILTIN, OUTPUT);
  setStatusColor(40, 40, 0);        // yellow = starting

  Wire.begin();                     // Start I2C communication
  Wire.setClock(400000);            // Use I2C "fast mode", 400 kHz
  startSensors();
  startPowerSensors();
  startSDCard();

  showReady();
  say("[INFO] KestrelSAT online. Send 1 for the menu.");
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// MAIN LOOP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void loop() {
  updateWheel();                    // Let the throttle ramp move on
  if (heartbeatDue()) sendHeartbeat();

  Command command;
  if (readCommand(command)) doCommand(command);
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// SENSORS:
/////////////////////////////////////////////////////////////////////////////////////////////////

// Find the IMU and the sun sensor converter.
void startSensors() {
  imuFound = (imu.begin(Wire, 1) == ICM_20948_Stat_Ok);     // 1 = address 0x69
  say(imuFound ? "[INFO] IMU ready." : "[ERROR] IMU not found. Check its cable.");

  sunSensorFound = sunSensorADC.begin(SUN_SENSOR_ADC_ADDRESS, &Wire);
  if (sunSensorFound) {
    sunSensorADC.setGain(GAIN_ONE);                         // can measure up to 4.096 V
    sunSensorADC.setDataRate(RATE_ADS1015_3300SPS);         // its fastest setting
  }
  say(sunSensorFound ? "[INFO] Sun sensor ready."
                     : "[CAUTION] Sun sensor ADS1015 not found. Its readings will be 0.");
}

// Green = ready to test, red = the IMU is missing.
void showReady() {
  if (imuFound) setStatusColor(0, 40, 0);
  else setStatusColor(40, 0, 0);
}

// Read one sun sensor. Channels 0, 1, 2, 3 are +X, +Y, -X, -Y.
float readSunSensor(int channel) {
  if (!sunSensorFound) return 0;
  return sunSensorADC.computeVolts(sunSensorADC.readADC_SingleEnded(channel));
}

// Read every sensor once and put the results in the global variables.
void readSensors() {
  imu.getAGMT();                    // get new data from the IMU
  gyro_Z = imu.gyrZ();
  mag_X = imu.magX();
  mag_Y = imu.magY();

  sun_plusX  = readSunSensor(0);
  sun_plusY  = readSunSensor(1);
  sun_minusX = readSunSensor(2);
  sun_minusY = readSunSensor(3);
  findSunDirection();
}

// Work out the direction of the sun from the four sun sensor voltages.
void findSunDirection() {
  // Replace the two commented lines below with your own two lines from Lab 6 (Task 5).
  // S_mag is the total brightness of all four sensors.
  float S_mag = sun_plusX + sun_minusX + sun_plusY + sun_minusY;
  if (S_mag <= 0) return;                          // no light at all: keep the last direction
  // sun_X = ... ;
  // sun_Y = ... ;

  sun_direction = atan2(sun_Y, sun_X) * RAD_TO_DEG;
  if (sun_direction < 0) sun_direction += 360;     // use 0 to 360 instead of -180 to 180
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// COMMANDS:
/////////////////////////////////////////////////////////////////////////////////////////////////

// Tell the ground station that KestrelSAT is alive, and how its battery is doing.
void sendHeartbeat() {
  tlm.start("HB");
  tlm.add("up_s", millis() / 1000);
  tlm.add("bat_V", batteryVoltage(), 2);
  tlm.send();
}

// Do what the ground station asked for.
void doCommand(const Command &command) {
  switch (command.number) {
    case 0:
      setWheelThrottle(0);
      acknowledge(command);
      say("[INFO] Wheel stopped.");
      break;

    case 1:
      acknowledge(command);
      showMenu();
      break;

    case 2:
      acknowledge(command);
      sendStatus();
      break;

    case 3:
      acknowledge(command);
      digitalWrite(LED_BUILTIN, !digitalRead(LED_BUILTIN));
      say(digitalRead(LED_BUILTIN) ? "[INFO] LED on" : "[INFO] LED off");
      break;

    case 4:
      acknowledge(command);
      listFiles();
      break;

    case 60:
      runLab6Test(command);
      break;

    case 70:
      runTestA(command);
      break;

    case 71:
      runTestB(command);
      break;

    case 72:
      setThrottle(command);
      break;

    case 73:
      streamWheelSpeed(command);
      break;

    default:
      refuse(command, "unknown command - send 1 for the menu");
  }
}

void showMenu() {
  say("[MENU] Send a number:");
  say("  0  Stop the running test and the wheel");
  say("  1  Show this menu");
  say("  2  Status: battery and solar power");
  say("  3  Toggle the LED");
  say("  4  List the files on the SD card");
  say("  60  Lab 6: attitude determination test");
  say("  70  Lab 7: Test A, wheel torque (17 s, on the bench)");
  say("  71  Lab 7: Test B, slew (40 s, hanging)");
  say("  72,<percent>  Set the wheel throttle, -100 to 100");
  say("  73  Stream the wheel speed");
}

void sendStatus() {
  tlm.start("ST");
  tlm.add("up_s", millis() / 1000);
  tlm.add("bat_V", batteryVoltage(), 2);
  tlm.add("bat_mA", batteryCurrent_mA(), 0);       // + = charging, - = discharging
  tlm.add("sol_V", solarVoltage(), 2);
  tlm.add("sol_mA", solarCurrent_mA(), 1);
  tlm.send();
}

/**
 * @brief Lab 6: record the attitude sensors 20 times a second until command 0 arrives.
 */
void runLab6Test(const Command &command) {
  if (!imuFound) {
    refuse(command, "IMU not found");
    return;
  }
  if (!openDataFile("Lab6", "time (ms),gyro Z (deg/s),mag X (uT),mag Y (uT),"
                    "sun direction (deg),sun_plusX (V),sun_plusY (V),sun_minusX (V),sun_minusY (V)")) {
    refuse(command, "no SD card");
    return;
  }
  acknowledge(command);
  say("[INFO] Lab 6 test started. Send 0 to stop.");
  setStatusColor(0, 0, 40);                    // blue = test running

  unsigned long startTime = millis();
  unsigned long nextPoint = startTime;
  while (true) {
    if (stopRequested()) break;                // command 0 ends the test
    if (millis() < nextPoint) continue;        // not time for the next test point yet
    nextPoint += POINT_INTERVAL;

    unsigned long time = millis() - startTime;
    readSensors();

    // Save on the SD card:
    writeDataRow(String(time) + "," + String(gyro_Z, 3) + "," + String(mag_X, 2) + "," +
                 String(mag_Y, 2) + "," + String(sun_direction, 1) + "," +
                 String(sun_plusX, 3) + "," + String(sun_plusY, 3) + "," +
                 String(sun_minusX, 3) + "," + String(sun_minusY, 3));

    // Send to the ground station. The names are short so that everything fits in one packet:
    tlm.start("TP");
    tlm.add("gyro_Z", gyro_Z, 1);
    tlm.add("mag_X", mag_X, 1);
    tlm.add("mag_Y", mag_Y, 1);
    tlm.add("sun_dir", sun_direction, 1);
    tlm.add("pX", sun_plusX, 2);               // p = plus, m = minus
    tlm.add("pY", sun_plusY, 2);
    tlm.add("mX", sun_minusX, 2);
    tlm.add("mY", sun_minusY, 2);
    tlm.send();
  }

  closeDataFile();
  say("[INFO] Lab 6 test complete.");
  showReady();
}

/////////////////////////////////////////////////////////////////////////////////////////////////
// REACTION WHEEL:
/////////////////////////////////////////////////////////////////////////////////////////////////

// Command 72,<percent>: run the wheel until command 0 stops it.
void setThrottle(const Command &command) {
  if (command.args.length() == 0) {
    refuse(command, "add the percent after a comma");
    return;
  }
  long percent = constrain(command.arg(0, 0), -100, 100);
  setWheelThrottle(percent / 100.0);
  acknowledge(command);
  say("[INFO] Wheel throttle going to " + String(percent) + "%. Send 0 to stop the wheel.");
}

// Command 73: send the wheel speed 20 times a second until command 0 arrives.
void streamWheelSpeed(const Command &command) {
  acknowledge(command);
  say("[INFO] Streaming the wheel speed. Send 0 to stop the stream and the wheel.");
  wheelRPM_measured();                         // start a new average
  unsigned long nextPoint = millis() + POINT_INTERVAL;
  while (true) {
    if (stopRequested()) break;
    updateWheel();
    if (millis() < nextPoint) continue;
    nextPoint += POINT_INTERVAL;

    tlm.start("TP");
    tlm.add("w_cmd", wheelRPM_commanded(), 0);
    tlm.add("w_meas", wheelRPM_measured(), 1);
    tlm.send();
  }
  setWheelThrottle(0);
  say("[INFO] Stream and wheel stopped.");
}

/**
 * @brief Test A: find the wheel's torque and top speed, with KestrelSAT still on the bench.
 *
 *   0 to 3 s    wheel stopped
 *   3 to 7 s    throttle jumps to 50%. The slope of the speed just after the jump is the
 *               wheel's angular acceleration at half throttle.
 *   7 to 12 s   throttle rises smoothly to 100%, and the wheel reaches its top speed
 *   12 to 17 s  throttle off
 *
 * 70,<percent> jumps to a different throttle. A bigger jump draws more current: about 3 A at
 * 50% and 5 A at 100%, which is more than the 5 V supply is rated for.
 */
void runTestA(const Command &command) {
  float stepThrottle = constrain(command.arg(0, 50), 10, 100) / 100.0;

  if (!openDataFile("Lab7_testA", "time (ms),w_RW_cmd (RPM),w_RW_meas (RPM),"
                    "battery (V),battery current (mA)")) {
    refuse(command, "no SD card");
    return;
  }
  acknowledge(command);
  say("[INFO] Test A started. Send 0 to cancel.");
  setStatusColor(0, 100, 100);                 // cyan = Test A
  setWheelThrottle(0);
  wheelRPM_measured();                         // start a new average

  bool cancelled = false;
  int stage = 1;                               // 1 = stopped, 2 = step, 3 = full, 4 = off
  unsigned long startTime = millis();
  unsigned long nextPoint = startTime + POINT_INTERVAL;
  while (millis() - startTime < 17000) {
    if (stopRequested()) {                     // command 0 cancels the test
      cancelled = true;
      break;
    }
    unsigned long time = millis() - startTime;
    if (stage == 1 && time >= 3000) {
      stage = 2;
      stepWheelThrottle(stepThrottle);         // jump, with no ramp
    }
    if (stage == 2 && time >= 7000) {
      stage = 3;
      setWheelThrottle(1.0);                   // rise smoothly to full throttle
    }
    if (stage == 3 && time >= 12000) {
      stage = 4;
      setWheelThrottle(0);
    }
    updateWheel();

    if (millis() < nextPoint) continue;        // not time for the next test point yet
    nextPoint += POINT_INTERVAL;
    float commanded = wheelRPM_commanded();
    float measured = wheelRPM_measured();
    float volts = batteryVoltage();
    float milliamps = batteryCurrent_mA();     // negative = the battery is supplying power

    writeDataRow(String(time) + "," + String(commanded, 1) + "," + String(measured, 1) + "," +
                 String(volts, 3) + "," + String(milliamps, 0));

    tlm.start("TP");
    tlm.add("w_cmd", commanded, 0);
    tlm.add("w_meas", measured, 1);
    tlm.add("bat_V", volts, 2);
    tlm.add("bat_mA", milliamps, 0);
    tlm.send();
  }

  setWheelThrottle(0);
  closeDataFile();
  say(cancelled ? "[CAUTION] Test A cancelled." : "[INFO] Test A complete.");
  showReady();
}

/**
 * @brief Test B: turn KestrelSAT one way and back by changing the wheel speed.
 *
 * KestrelSAT hangs from its string. Hold it still until the LED turns blue, then let go
 * smoothly. The wheel follows testBThrottle(). No sensor is used to correct the motion.
 */
void runTestB(const Command &command) {
  if (!imuFound) {
    refuse(command, "IMU not found");
    return;
  }
  if (!openDataFile("Lab7_testB", "time (ms),gyro Z (deg/s),mag X (uT),mag Y (uT),"
                    "sun direction (deg),sun_plusX (V),sun_plusY (V),sun_minusX (V),sun_minusY (V),"
                    "w_RW_cmd (RPM),w_RW_meas (RPM)")) {
    refuse(command, "no SD card");
    return;
  }
  acknowledge(command);
  say("[INFO] Test B started. Hold KestrelSAT still until the LED turns blue. Send 0 to cancel.");
  setStatusColor(100, 100, 0);                 // yellow = hold KestrelSAT still
  wheelRPM_measured();                         // start a new average

  bool cancelled = false;
  int stage = 1;                               // 1 = hold, 2 = let go, 3 = wheel off
  unsigned long startTime = millis();
  unsigned long nextPoint = startTime + POINT_INTERVAL;
  while (millis() - startTime < 40000) {
    if (stopRequested()) {                     // command 0 cancels the test
      cancelled = true;
      break;
    }
    unsigned long time = millis() - startTime;
    setWheelThrottle(testBThrottle(time));
    updateWheel();

    if (stage == 1 && time >= 10000) {
      stage = 2;
      setStatusColor(0, 0, 255);               // blue = let go
    }
    if (stage == 2 && time >= 35000) {
      stage = 3;
      setStatusColor(100, 100, 100);           // white = wheel off, KestrelSAT spins freely
    }

    if (millis() < nextPoint) continue;        // not time for the next test point yet
    nextPoint += POINT_INTERVAL;
    readSensors();
    float commanded = wheelRPM_commanded();
    float measured = wheelRPM_measured();

    writeDataRow(String(time) + "," + String(gyro_Z, 3) + "," + String(mag_X, 2) + "," +
                 String(mag_Y, 2) + "," + String(sun_direction, 1) + "," +
                 String(sun_plusX, 3) + "," + String(sun_plusY, 3) + "," +
                 String(sun_minusX, 3) + "," + String(sun_minusY, 3) + "," +
                 String(commanded, 1) + "," + String(measured, 1));

    // The four sun sensor voltages are only on the SD card. They do not fit in the packet.
    tlm.start("TP");
    tlm.add("gyro_Z", gyro_Z, 1);
    tlm.add("mag_X", mag_X, 1);
    tlm.add("mag_Y", mag_Y, 1);
    tlm.add("sun_dir", sun_direction, 1);
    tlm.add("w_cmd", commanded, 0);
    tlm.add("w_meas", measured, 1);
    tlm.send();
  }

  setWheelThrottle(0);
  closeDataFile();
  say(cancelled ? "[CAUTION] Test B cancelled." : "[INFO] Test B complete.");
  showReady();
}

/**
 * @brief The wheel throttle to use at each moment of Test B.
 *
 * Speeding the wheel up turns KestrelSAT one way. Slowing it back down stops the turn.
 *
 * @param time  Time since the test started (ms)
 */
float testBThrottle(unsigned long time) {
  const float STEADY = 0.38;      // throttle between the turns
  const float EXTRA = 0.18;       // extra throttle at the middle of a turn. More = turn further

  float t = time / 1000.0;        // seconds
  if (t < 15.0) return STEADY;                                  // steady speed
  if (t < 17.5) return STEADY + EXTRA * (t - 15.0) / 2.5;       // first turn: speed up,
  if (t < 20.0) return STEADY + EXTRA * (20.0 - t) / 2.5;       //   then slow back down
  if (t < 25.0) return STEADY;                                  // steady speed
  if (t < 27.5) return STEADY - EXTRA * (t - 25.0) / 2.5;       // turn back: slow down,
  if (t < 30.0) return STEADY - EXTRA * (30.0 - t) / 2.5;       //   then speed back up
  if (t < 35.0) return STEADY;                                  // steady speed
  return 0;                                                     // wheel off
}
