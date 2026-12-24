// Solar panel and battery voltage and current: see power_sensors.h.
#include "power_sensors.h"
#include <Wire.h>
#include <Adafruit_INA238.h>
#include "kestrelsat_pins.h"
#include "link.h"

static Adafruit_INA238 solar, battery;
static bool solarFound = false, batteryFound = false;

static const float SHUNT_OHMS = 0.015;       // measuring resistor on the INA238 breakout

bool startPowerSensors() {
  solarFound = solar.begin(SOLAR_INA238_ADDRESS, &Wire);
  batteryFound = battery.begin(BATTERY_INA238_ADDRESS, &Wire);
  if (solarFound) {
    solar.setShunt(SHUNT_OHMS, 0.5);         // largest current expected: 0.5 A
    solar.setAveragingCount(INA2XX_COUNT_16);
  }
  if (batteryFound) {
    battery.setShunt(SHUNT_OHMS, 10.0);      // the reaction wheel can draw several amps
    battery.setAveragingCount(INA2XX_COUNT_16);
  }
  if (!solarFound) say("[CAUTION] Solar panel INA238 not found.");
  if (!batteryFound) say("[CAUTION] Battery INA238 not found.");
  return solarFound && batteryFound;
}

float solarVoltage()      { return solarFound ? solar.getBusVoltage_V() : 0; }
float solarCurrent_mA()   { return solarFound ? solar.getCurrent_mA() : 0; }
float batteryVoltage()    { return batteryFound ? battery.getBusVoltage_V() : 0; }

// The battery is wired to VIN+, so the sensor reads + when current LEAVES the battery.
// The minus sign turns that around: + = charging.
float batteryCurrent_mA() { return batteryFound ? -battery.getCurrent_mA() : 0; }
