% L08_attitude_filter.m
% ASTRO 331, Lesson 8: ADCS I, Attitude Determination
%
% What this script does:
%   A body sways back and forth about one axis. Two simulated sensors watch it:
%     - a gyroscope, which measures the turn rate but has a constant bias and some noise
%     - a reference sensor (think of a sun sensor or a magnetometer), which measures the
%       angle itself but is noisy
%   The script estimates the angle three ways and compares each with the true angle:
%     1) the reference sensor alone
%     2) the gyroscope alone (add up rate x time)
%     3) a complementary filter that blends the two (Lesson 8, slide 15)
%   The last section checks the root-sum-square (RSS) rule for an error budget with a
%   Monte Carlo run (Lesson 8, slide 16).
%
% All data here is simulated. Nothing comes from real hardware.
% Uses base MATLAB only (no toolboxes).

clear; clc; close all;

%% 1. Settings you can change
Kf      = 0.02;    % filter gain (unitless), 0 to 1. Typical 0.01 to 0.1
dt      = 0.1;     % time between sensor readings (s)
t_end   = 120;     % length of the run (s)

w_bias  = 0.2;     % gyroscope bias (deg/s). Large on purpose, so the drift shows in 2 minutes
w_noise = 0.1;     % gyroscope noise, one standard deviation (deg/s)
ref_noise = 4.0;   % reference sensor noise, one standard deviation (deg)

%% 2. The true motion: a slow sway between -30 deg and +30 deg
t = 0:dt:t_end;                         % time of each reading (s)
N = length(t);                          % number of readings
theta_true = 30*sin(2*pi*t/60);         % true angle (deg): one sway every 60 s
w_true = 30*(2*pi/60)*cos(2*pi*t/60);   % true turn rate (deg/s): the slope of the angle

%% 3. What the two sensors report
% Gyroscope: the true rate, plus a constant bias, plus random noise
w_gyro = w_true + w_bias + w_noise*randn(1, N);

% Reference sensor: the true angle, plus random noise
theta_ref = theta_true + ref_noise*randn(1, N);

%% 4. Estimate the angle from the gyroscope alone
% Both estimates start from the correct angle, so every error you see comes from the sensors.
% Then add up rate x time.
theta_gyro = zeros(1, N);
theta_gyro(1) = theta_true(1);
for k = 2:N
    theta_gyro(k) = theta_gyro(k-1) + w_gyro(k)*dt;
end

%% 5. Estimate the angle with the complementary filter
theta_filt = zeros(1, N);
theta_filt(1) = theta_true(1);
for k = 2:N
    % Predict: move the last estimate forward using the gyroscope
    theta_pred = theta_filt(k-1) + w_gyro(k)*dt;

    % Correct: move a fraction Kf of the way toward the reference sensor
    theta_filt(k) = theta_pred + Kf*(theta_ref(k) - theta_pred);
end
% Note: this simple filter assumes the angle stays well inside -180 to +180 deg.
% Real flight code must also handle the jump from 359 deg back to 0 deg.

%% 6. Compare the three estimates with the truth
% The root-mean-square (RMS) error is the typical size of the error over the whole run.
rms_ref  = sqrt(mean((theta_ref  - theta_true).^2));
rms_gyro = sqrt(mean((theta_gyro - theta_true).^2));
rms_filt = sqrt(mean((theta_filt - theta_true).^2));

tau = dt/Kf;   % approximate time constant of the filter (s)

fprintf('Filter gain Kf = %.3f, time constant about %.1f s\n', Kf, tau);
fprintf('RMS error, reference sensor alone: %6.2f deg\n', rms_ref);
fprintf('RMS error, gyroscope alone:        %6.2f deg\n', rms_gyro);
fprintf('RMS error, complementary filter:   %6.2f deg\n', rms_filt);

%% 7. Monte Carlo check of the RSS rule for an error budget
% Three independent errors add up to the total knowledge error.
% The RSS rule says: total = sqrt(e1^2 + e2^2 + e3^2), when each e is stated the same way.
e = [0.5, 0.2, 0.05];        % one-standard-deviation size of each error (deg)
n_trials = 100000;           % number of random trials

% Each row is one trial; each column is one error source
errors = randn(n_trials, 3) .* e;
total = sum(errors, 2);      % add the three errors in each trial

rss_rule = sqrt(sum(e.^2));  % what the RSS rule predicts (deg)
mc_std   = std(total);       % what the trials give (deg)
worst    = sum(e);           % worst case: all three at full size, same direction (deg)

fprintf('\nError budget check (%d trials):\n', n_trials);
fprintf('RSS rule:              %.4f deg\n', rss_rule);
fprintf('Monte Carlo (1 sigma): %.4f deg\n', mc_std);
fprintf('Worst case:            %.4f deg\n', worst);

%% 8. Plot the three estimates
figure;
plot(t, theta_ref, 'Color', [0.6 0.6 0.6]); hold on;
plot(t, theta_gyro, 'Color', [0.85 0.5 0.1], 'LineWidth', 1.5);
plot(t, theta_filt, 'Color', [0.45 0.2 0.6], 'LineWidth', 2);
plot(t, theta_true, 'k--', 'LineWidth', 1.2);
grid on;
xlabel('Time (s)');
ylabel('Angle (deg)');
title(sprintf('Single-Axis Attitude Estimates, K_f = %.3f', Kf));
legend('reference sensor only', 'gyro only', 'filter', 'true angle', 'Location', 'best');
