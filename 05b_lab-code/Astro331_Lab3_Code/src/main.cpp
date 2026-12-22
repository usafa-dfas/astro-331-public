/* Astro331_Lab3_Code
* ===========================================================
* Created by: Lt Col Wyatt Harris, Spring 2026
* Updated for Spring 2027: RP2040 Adalogger, numbered commands and data lines
* Description: Use this code IAW Astro 331 Lab 3 instructions.
* Project: Electrical Power Subsystem (EPS) Lab
*
* How it works:
*   - Once a second KestrelSAT sends a heartbeat, so the ground knows it is alive.
*   - The ground sends a command, which is a number. Send 1 to see the menu.
*   - Command 30 starts the test: ten times a second, KestrelSAT measures the solar array's
*     current and voltage, sends them to the ground, and saves them on the SD card.
*   - Command 0 stops the test.
*
* Files:
*   src/main.cpp                 this file: the sensor, the menu and the test
*   include/link.h               how to send data and read commands
*   include/sd_files.h           how to save data on the SD card
*   include/kestrelsat_pins.h    pin numbers and sensor addresses
* =========================================================== */

/*---------------------------------------------------------------------------------------------*/
// Library includes:
/*---------------------------------------------------------------------------------------------*/
#include <Arduino.h>          // Main Arduino library
#include <Wire.h>             // I2C communication
#include <Adafruit_INA238.h>  // INA238 voltage and current sensor
#include "kestrelsat_pins.h"  // Pin numbers and sensor addresses
#include "link.h"             // Talk to the ground station: say(), tlm, readCommand()
#include "sd_files.h"         // Save data on the SD card
#include "status_led.h"       // RGB status LED: setStatusColor()

/*---------------------------------------------------------------------------------------------*/
// Globals:
/*---------------------------------------------------------------------------------------------*/
Adafruit_INA238 ina238;                  // solar array voltage and current sensor
bool sensorFound = false;                // true once the INA238 has answered

const unsigned long POINT_INTERVAL = 100;   // time between test points (ms)

/*---------------------------------------------------------------------------------------------*/
// Function Prototypes (see definitions after loop()):
/*---------------------------------------------------------------------------------------------*/
void startSensor();
void sendHeartbeat();
void doCommand(const Command &command);
void showMenu();
void sendStatus();
void runEPSTest(const Command &command);
float arrayVoltage();
void showReady();

/////////////////////////////////////////////////////////////////////////////////////////////////
// SETUP:
/////////////////////////////////////////////////////////////////////////////////////////////////
void setup() {
  linkBegin();                      // Start the USB and XBee links
  pinMode(LED_BUILTIN, OUTPUT);
  setStatusColor(40, 40, 0);        // yellow = starting

  Wire.begin();                     // Start I2C communication
  startSensor();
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
// FUNCTION DEFINITIONS:
/////////////////////////////////////////////////////////////////////////////////////////////////

// Find the INA238 and choose how it measures.
void startSensor() {
  sensorFound = ina238.begin(SOLAR_INA238_ADDRESS, &Wire);
  if (!sensorFound) {
    say("[ERROR] INA238 not found. Check its cable, then press the reset button.");
    return;
  }
  // The INA238 finds current from the tiny voltage across a 0.015 ohm "shunt" resistor.
  // 0.5 A is the largest current we expect. A smaller limit gives a finer reading.
  ina238.setShunt(0.015, 0.5);

  // Each reading is the average of 128 quick measurements of 150 microseconds each.
  // Voltage and current together take about 40 ms, so every test point gets a new reading.
  ina238.setMode(INA2XX_MODE_CONT_BUS_SHUNT);       // measure voltage and current, nonstop
  ina238.setAveragingCount(INA2XX_COUNT_128);
  ina238.setVoltageConversionTime(INA2XX_TIME_150_us);
  ina238.setCurrentConversionTime(INA2XX_TIME_150_us);
  say("[INFO] INA238 ready.");
}

// Green = ready to test, red = the sensor is missing.
void showReady() {
  if (sensorFound) setStatusColor(0, 40, 0);
  else setStatusColor(40, 0, 0);
}

// Voltage of the solar array (V). The sensor measures the voltage on the load side of its
// shunt resistor, so add the small voltage lost in the shunt to get the array side.
float arrayVoltage() {
  return ina238.getBusVoltage_V() + ina238.getShuntVoltage_mV() / 1000.0;
}

// Tell the ground station that KestrelSAT is alive, and for how long it has been on.
void sendHeartbeat() {
  tlm.start("HB");
  tlm.add("up_s", millis() / 1000);
  tlm.send();
}

// Do what the ground station asked for.
void doCommand(const Command &command) {
  switch (command.number) {
    case 0:                         // Stop. Nothing is running here, so just reply.
      acknowledge(command);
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

    case 30:
      runEPSTest(command);
      break;

    default:
      refuse(command, "unknown command - send 1 for the menu");
  }
}

void showMenu() {
  say("[MENU] Send a number:");
  say("  0  Stop the running test");
  say("  1  Show this menu");
  say("  2  Status");
  say("  3  Toggle the LED");
  say("  4  List the files on the SD card");
  say("  30  Start the solar array test");
}

void sendStatus() {
  tlm.start("ST");
  tlm.add("up_s", millis() / 1000);
  if (sensorFound) {
    tlm.add("I_mA", ina238.getCurrent_mA(), 2);
    tlm.add("V", arrayVoltage(), 3);
  }
  tlm.send();
}

/**
 * @brief Record the solar array's current and voltage until command 0 arrives.
 *
 * Turn the potentiometer slowly from end to end during the test to trace out the I-V curve.
 */
void runEPSTest(const Command &command) {
  if (!sensorFound) {
    refuse(command, "INA238 not found");
    return;
  }
  if (!openDataFile("Lab3", "time (ms),current (mA),voltage (V)")) {
    refuse(command, "no SD card");
    return;
  }
  acknowledge(command);
  say("[INFO] Test started. Send 0 to stop.");
  setStatusColor(0, 0, 40);                    // blue = test running

  unsigned long startTime = millis();
  unsigned long nextPoint = startTime;
  while (true) {
    if (stopRequested()) break;                // command 0 ends the test
    if (millis() < nextPoint) continue;        // not time for the next test point yet
    nextPoint += POINT_INTERVAL;

    // Measure:
    unsigned long time = millis() - startTime;
    float current = ina238.getCurrent_mA();
    float voltage = arrayVoltage();

    // Save on the SD card:
    writeDataRow(String(time) + "," + String(current, 3) + "," + String(voltage, 4));

    // Send to the ground station:
    tlm.start("TP");
    tlm.add("I_mA", current, 2);
    tlm.add("V", voltage, 3);
    tlm.send();
  }

  closeDataFile();
  say("[INFO] Test complete.");
  showReady();
}
