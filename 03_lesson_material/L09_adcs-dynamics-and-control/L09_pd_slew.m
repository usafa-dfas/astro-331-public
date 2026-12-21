% L09_pd_slew.m
% ASTRO 331, Lesson 9: ADCS II, Dynamics and Control
%
% What this script does:
%   A spacecraft turns about one axis to a new commanded angle (a slew). A reaction wheel
%   supplies the torque, and a proportional-derivative (PD) controller decides how much
%   torque to ask for at each time step (Lesson 9, slides 17 and 18).
%   The script:
%     1) picks the two gains, Kp and Kd, from a natural frequency and a damping ratio
%     2) steps through time: controller -> wheel torque limit -> spacecraft motion
%     3) reports the settling time, the overshoot, the peak wheel momentum, and the
%        steady pointing error
%     4) repeats the slew many times with a different moment of inertia each time
%        (a Monte Carlo run), because the moment of inertia is never known exactly
%     5) plots the angle, the torque, and the wheel momentum
%
% All data here is simulated. Nothing comes from real hardware.
% Uses base MATLAB only (no toolboxes).

clear; clc; close all;

%% 1. Settings you can change
I         = 20;       % moment of inertia of the spacecraft about the slew axis (kg*m^2)
theta_deg = 40;       % size of the slew (deg)
wn        = 0.3;      % natural frequency of the control loop (rad/s): how fast it responds
zeta      = 0.7;      % damping ratio (unitless). 0.7 is the usual first choice

T_max  = 0.25;        % largest torque the wheel can supply (N*m)
H_max  = 4.0;         % largest momentum the wheel can store (N*m*s)
T_dist = 4.3e-5;      % constant disturbance torque (N*m)

dt    = 0.05;         % time step (s)
t_end = 80;           % length of the run (s)

%% 2. Gains (Lesson 9, slide 18, solved for Kp and Kd)
Kp = I*wn^2;          % proportional gain (N*m/rad):   wn = sqrt(Kp/I)
Kd = 2*zeta*wn*I;     % derivative gain (N*m*s/rad):   zeta = Kd/(2*sqrt(Kp*I))

theta_cmd = theta_deg*pi/180;   % commanded angle (rad). The equations need radians

%% 3. Step through time
t = 0:dt:t_end;             % time of each step (s)
N = length(t);              % number of steps
theta = zeros(1, N);        % angle of the spacecraft (rad). It starts at 0
w     = zeros(1, N);        % turn rate of the spacecraft (rad/s). It starts at rest
T     = zeros(1, N);        % torque the wheel puts on the spacecraft (N*m)
H_rw  = zeros(1, N);        % momentum stored in the wheel (N*m*s). It starts empty

for k = 1:N-1
    % Controller: a "spring" toward the command, and a "damper" on the rate
    T_ask = Kp*(theta_cmd - theta(k)) - Kd*w(k);

    % The wheel cannot supply more than T_max in either direction
    T(k) = max(-T_max, min(T_max, T_ask));

    % Spacecraft: torque = I x angular acceleration
    alpha = (T(k) + T_dist)/I;          % angular acceleration (rad/s^2)
    w(k+1)     = w(k) + alpha*dt;       % new rate
    theta(k+1) = theta(k) + w(k+1)*dt;  % new angle

    % Wheel: it gains the momentum that its torque takes from the spacecraft
    H_rw(k+1) = H_rw(k) - T(k)*dt;
end
T(N) = T(N-1);   % fill in the last point for the plot

%% 4. Results
err = theta_cmd - theta;                        % pointing error at each step (rad)

% Settling time: the last time the error is larger than 2% of the slew
outside  = find(abs(err) > 0.02*theta_cmd);
t_settle = t(outside(end));

overshoot = (max(theta) - theta_cmd)/theta_cmd*100;   % how far past the command (%)
H_peak    = max(abs(H_rw));                           % most momentum the wheel held (N*m*s)
e_end     = err(end)*180/pi;                          % error at the end of the run (deg)
e_predict = -T_dist/Kp*180/pi;                        % slide 18: size T_dist/Kp (deg). The sign
                                                      % says the push carries it past the command

fprintf('Gains: Kp = %.2f N*m/rad, Kd = %.2f N*m*s/rad\n', Kp, Kd);
fprintf('Torque asked for at the start: %.2f N*m (the wheel limit is %.2f N*m)\n', Kp*theta_cmd, T_max);
fprintf('Settling time (within 2%%):     %.1f s\n', t_settle);
fprintf('Overshoot:                     %.1f %%\n', overshoot);
fprintf('Peak wheel momentum:           %.2f N*m*s (the wheel holds %.1f N*m*s)\n', H_peak, H_max);
fprintf('Pointing error at the end:     %.5f deg\n', e_end);
fprintf('Predicted from T_dist/Kp:      %.5f deg\n', e_predict);

%% 5. Monte Carlo: the moment of inertia is not known exactly
% The gains above were chosen for I = 20 kg*m^2. The real spacecraft will differ.
% Run the same slew many times. Each trial draws its own moment of inertia.
n_trials = 500;                 % number of random trials
I_sigma  = 2;                   % uncertainty in I, one standard deviation (kg*m^2)
ts_all   = zeros(1, n_trials);  % settling time of each trial (s)
Hp_all   = zeros(1, n_trials);  % peak wheel momentum of each trial (N*m*s)

for n = 1:n_trials
    I_real = I + I_sigma*randn;     % this trial's moment of inertia (kg*m^2)

    % The same loop as section 3, with I_real in place of I. The gains do not change.
    th = 0;  wk = 0;  Hk = 0;       % angle (rad), rate (rad/s), wheel momentum (N*m*s)
    Hp = 0;  ts = 0;                % peak wheel momentum and settling time so far
    for k = 1:N-1
        T_ask = Kp*(theta_cmd - th) - Kd*wk;
        Tk = max(-T_max, min(T_max, T_ask));
        wk = wk + (Tk + T_dist)/I_real*dt;
        th = th + wk*dt;
        Hk = Hk - Tk*dt;
        Hp = max(Hp, abs(Hk));
        if abs(theta_cmd - th) > 0.02*theta_cmd
            ts = t(k+1);            % still outside the 2% band at this time
        end
    end
    ts_all(n) = ts;
    Hp_all(n) = Hp;
end

fprintf('\nMonte Carlo (%d trials, I = %.0f +/- %.0f kg*m^2):\n', n_trials, I, I_sigma);
fprintf('Settling time:       mean %.1f s, standard deviation %.1f s, longest %.1f s\n', ...
        mean(ts_all), std(ts_all), max(ts_all));
fprintf('Peak wheel momentum: mean %.2f N*m*s, largest %.2f N*m*s\n', mean(Hp_all), max(Hp_all));

%% 6. Plot the slew
figure;
subplot(3, 1, 1);
plot(t, theta*180/pi, 'b', 'LineWidth', 1.5); hold on;
plot([0 t_end], [theta_deg theta_deg], 'k--');
grid on; ylabel('Angle (deg)');
title(sprintf('PD Slew: \\omega_n = %.2f rad/s, \\zeta = %.2f', wn, zeta));
legend('angle', 'command', 'Location', 'southeast');

subplot(3, 1, 2);
plot(t, T, 'r', 'LineWidth', 1.5);
grid on; ylabel('Wheel torque (N m)');

subplot(3, 1, 3);
plot(t, H_rw, 'Color', [0.45 0.2 0.6], 'LineWidth', 1.5); hold on;
plot([0 t_end], [-H_max -H_max], 'k--');
grid on; ylabel('Wheel momentum (N m s)'); xlabel('Time (s)');
legend('wheel', 'wheel limit', 'Location', 'east');
