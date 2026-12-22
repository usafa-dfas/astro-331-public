/* Astro331_Lab6_Code
* ===========================================================
* Created by: Lt Col Wyatt Harris, Spring 2026
* Updated for Spring 2027: RP2040 Adalogger, numbered commands and data lines
* Description: Use this code IAW Astro 331 Lab 6 instructions.
* Project: Attitude Determination Lab
*
* How it works:
*   - Once a second KestrelSAT sends a heartbeat, so the ground knows it is alive.
*   - The ground sends a command, which is a number. Send 1 to see the menu.
*   - Command 60 starts the test: 20 times a second, KestrelSAT reads its gyroscope,
*     magnetometer and sun sensor, sends the readings to the ground, and saves them on the
*     SD card.
*   - Command 0 stops the test.
*   Everything goes over both the USB cable and the XBee radio.
*
* Files:
*   src/main.cpp                 this file: the sensors, the menu and the tests
*   include/link.h               how to send data and read commands
*   include/sd_files.h           how to save data on the SD card
*   include/power_sensors.h      solar panel and battery voltage and current
*   include/kestrelsat_pins.h    pin numbers, sensor addresses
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
void showReady();

/////////////////////////////////////////////////////////////////////////////////////////////////
// SETUP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void setup() {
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
  // LAB 6 TASK 5: remove the // in front of the two lines below, and replace each ... with an
  // equation for the sun's brightness along that axis.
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
      acknowledge(command);         // Nothing is running here, so just reply.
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

    default:
      refuse(command, "unknown command - send 1 for the menu");
  }
}

void showMenu() {
  say("[MENU] Send a number:");
  say("  0  Stop the running test");
  say("  1  Show this menu");
  say("  2  Status: battery and solar power");
  say("  3  Toggle the LED");
  say("  4  List the files on the SD card");
  say("  60  Lab 6: attitude determination test");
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
