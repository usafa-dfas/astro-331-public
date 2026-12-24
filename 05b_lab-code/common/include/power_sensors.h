/*---------------------------------------------------------------------------------------------*/
// The two INA238 voltage and current sensors: one for the solar panels, one for the battery.
/*---------------------------------------------------------------------------------------------*/
#pragma once
#include <Arduino.h>

bool startPowerSensors();         // true if both sensors were found

// A sensor that was not found reads 0.
float solarVoltage();             // V
float solarCurrent_mA();          // + = the panels are giving power
float batteryVoltage();           // V
float batteryCurrent_mA();        // + = charging, - = discharging
