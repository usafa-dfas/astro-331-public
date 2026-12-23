// Reaction wheel motor and encoder: see reaction_wheel.h for how to use these functions.
#include "reaction_wheel.h"
#include <TB9051FTGMotorCarrier.h>
#include "kestrelsat_pins.h"

static TB9051FTGMotorCarrier motor{MOTOR_PWM_1_PIN, MOTOR_PWM_2_PIN};
static float throttle = 0;                     // what the motor is getting now
static float targetThrottle = 0;               // what was asked for
static volatile long encoderCount = 0;         // "volatile": changed by an interrupt

/*---------------------------------------------------------------------------------------------*/
// Encoder:
/*---------------------------------------------------------------------------------------------*/

// The ESP32 needs interrupt code placed in fast memory. The RP2040 does not.
#if defined(ESP32)
#define FAST_CODE IRAM_ATTR
#else
#define FAST_CODE
#endif

// This runs by itself every time either encoder wire changes. The two wires, A and B, make a
// 2-bit number. Comparing it with the previous number tells which way the wheel moved.
static void FAST_CODE encoderChanged() {
  // Row = previous number, column = new number. +1 or -1 is one step, 0 is no movement.
  static const int8_t step[16] = {0, -1, 1, 0,  1, 0, 0, -1,  -1, 0, 0, 1,  0, 1, -1, 0};
  static uint8_t previous = 0;
  uint8_t now = (digitalRead(ENCODER_PIN_A) << 1) | digitalRead(ENCODER_PIN_B);
  encoderCount += step[(previous << 2) | now];
  previous = now;
}

float wheelRPM_measured() {
  static long lastCount = 0;
  static unsigned long lastTime = 0;

  noInterrupts();                              // hold the encoder off while we copy its count
  long count = encoderCount;
  unsigned long now = micros();
  interrupts();

  float turns = (count - lastCount) / ENCODER_COUNTS_PER_WHEEL_REV;
  float minutes = (now - lastTime) / 60.0e6;   // microseconds to minutes
  lastCount = count;
  lastTime = now;
  return turns / minutes;
}

/*---------------------------------------------------------------------------------------------*/
// Motor:
/*---------------------------------------------------------------------------------------------*/

void startWheel() {
#if defined(ARDUINO_ARCH_RP2040)
  analogWriteFreq(20000);                      // above human hearing, so the motor does not whine
#endif
  motor.enable();
  motor.setOutput(0);
  pinMode(ENCODER_PIN_A, INPUT_PULLUP);
  pinMode(ENCODER_PIN_B, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(ENCODER_PIN_A), encoderChanged, CHANGE);
  attachInterrupt(digitalPinToInterrupt(ENCODER_PIN_B), encoderChanged, CHANGE);
}

void setWheelThrottle(float target) {
  targetThrottle = constrain(target, -1.0f, 1.0f);
  if (targetThrottle == 0) {                   // stopping needs no ramp
    throttle = 0;
    motor.setOutput(0);
  }
}

void stepWheelThrottle(float target) {
  targetThrottle = constrain(target, -1.0f, 1.0f);
  throttle = targetThrottle;
  motor.setOutput(throttle);
}

void updateWheel() {
  static unsigned long lastTime = 0;
  float seconds = (millis() - lastTime) / 1000.0;
  if (seconds < 0.01) return;                  // 100 small steps per second is smooth enough
  lastTime = millis();
  if (throttle == targetThrottle) return;

  // If the last call was long ago, still take only a small step.
  float maxChange = THROTTLE_RAMP_PER_S * min(seconds, 0.05f);
  throttle += constrain(targetThrottle - throttle, -maxChange, maxChange);
  motor.setOutput(throttle);
}

float wheelRPM_commanded() {
  return 0 - throttle * WHEEL_RPM_AT_FULL_THROTTLE;
}
