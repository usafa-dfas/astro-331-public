/*---------------------------------------------------------------------------------------------*/
// Reaction wheel: motor throttle and speed measurement.
//
// Throttle goes from -1.0 (full speed one way) to +1.0 (full speed the other way).
// The throttle rises gradually (see THROTTLE_RAMP_PER_S in kestrelsat_pins.h), so call
// updateWheel() again and again: once each time around loop() or a test's while loop.
/*---------------------------------------------------------------------------------------------*/
#pragma once
#include <Arduino.h>

void startWheel();                     // call once, in setup()
void setWheelThrottle(float target);   // choose the throttle. 0 stops the wheel at once
void stepWheelThrottle(float target);  // jump to the throttle with no ramp (Test A only)
void updateWheel();                    // move the throttle a little closer to the target

// Speeds in RPM. Both are negative when the throttle is positive.
float wheelRPM_commanded();            // expected speed at the present throttle
float wheelRPM_measured();             // average speed since the last time this was called
