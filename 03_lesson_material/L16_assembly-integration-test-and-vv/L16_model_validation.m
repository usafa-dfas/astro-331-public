%% L16_model_validation.m
% ASTRO 331, Lesson 16: Assembly, Integration & Test; Verification & Validation
%
% Validates a thermal model against the data of a thermal balance test.
%
% The hardware is the electronics box (node 1) bolted to a radiator
% (node 2) of Lesson 12. In the test it sits in a vacuum chamber with cold
% walls. A test heater on the radiator stands in for the heat that the
% radiator would absorb from the Earth in orbit.
%
%   heat made in the box --> through the bolted joint --> radiator --> cold walls
%                                                           ^
%                                              test heater (stands in for the Earth)
%
% The script does five things (slides 17 and 18):
%   1. Predicts the two temperatures at each test point, with the model.
%   2. Monte Carlo: finds how uncertain each prediction is.
%   3. Compares the predictions with the measurements.
%   4. Calibrates the model: finds the joint resistance from two test points.
%   5. Validates the calibrated model on the test point it has not seen,
%      and predicts the hot case in orbit again.
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
% The model, before the test (the values of Lesson 12)
A       = 0.20;      % radiator area (m^2)
epsIR   = 0.90;      % infrared emissivity of the radiator (unitless)
R_th    = 0.20;      % thermal resistance of the bolted joint (K/W)

% How well each model input is known: lowest and highest value
eps_rng = [0.87 0.93];     % emissivity (unitless)
R_rng   = [0.14 0.26];     % joint resistance (K/W)

% The test. One column for each test point: cold, middle, hot.
Q_int   = [  8   20   30];       % heat made in the box (W)
Q_htr   = [ 34   47   60];       % test heater on the radiator (W)
T_wall  = -173;                  % temperature of the chamber walls (deg C)

% The measurements (deg C), read when the temperatures stopped changing
T1_test = [-16.0  20.1  44.8];   % box
T2_test = [-18.4  11.8  33.9];   % radiator
s_test  = 0.5;                   % standard deviation of one temperature reading (deg C)

% Which test points calibrate the model, and which one checks it afterward
cal   = [1 3];       % used to find the joint resistance
check = 2;           % held back: the calibrated model has not seen it

% The hot case in orbit (Lesson 12) and the box's limit
Q_int_orbit = 30;    % heat made in the box (W)
Q_env_orbit = 59.5;  % heat the radiator absorbs from the Earth (W)
T_max       = 50;    % upper operating limit of the box (deg C)

N = 100000;          % number of Monte Carlo trials

%% SECTION 2: The model's predictions at the test points
% Radiator: heat out = heat in. It radiates to the walls, and the walls
% radiate a little back.
%   epsIR*sigmaSB*A*(T2^4 - T_wall^4) = Q_int + Q_htr
% Box: hotter than the radiator by (heat flow) x (resistance).
sigmaSB = 5.67e-8;               % Stefan-Boltzmann constant (W/(m^2 K^4))
Tw      = T_wall + 273.15;       % wall temperature (K)

T2_model = ((Q_int + Q_htr)/(epsIR*sigmaSB*A) + Tw^4).^0.25 - 273.15;   % radiator (deg C)
T1_model = T2_model + Q_int*R_th;                                       % box (deg C)

%% SECTION 3: Monte Carlo: how uncertain is each prediction?
% Draw the uncertain inputs at random from their ranges, N times.
% rand(N,1) gives N numbers spread evenly between 0 and 1.
eps_mc = eps_rng(1) + (eps_rng(2) - eps_rng(1))*rand(N, 1);
R_mc   = R_rng(1)   + (R_rng(2)   - R_rng(1))*rand(N, 1);

s1_model = zeros(1, 3);          % standard deviation of the box prediction (deg C)
s2_model = zeros(1, 3);          % standard deviation of the radiator prediction (deg C)
for p = 1:3                      % p = test point
    T2_mc = ((Q_int(p) + Q_htr(p))./(eps_mc*sigmaSB*A) + Tw^4).^0.25 - 273.15;
    T1_mc = T2_mc + Q_int(p)*R_mc;
    s2_model(p) = std(T2_mc);
    s1_model(p) = std(T1_mc);
end

%% SECTION 4: Compare the model with the test
% Validation error: model minus test.
% Validation uncertainty: the model's and the test's, root-sum-squared.
% The model and the test agree if the error is no more than twice the
% uncertainty.
e1 = T1_model - T1_test;                     % box (deg C)
e2 = T2_model - T2_test;                     % radiator (deg C)
s1_val = sqrt(s1_model.^2 + s_test^2);
s2_val = sqrt(s2_model.^2 + s_test^2);
agree1 = abs(e1) <= 2*s1_val;                % 1 = agrees, 0 = does not
agree2 = abs(e2) <= 2*s2_val;

%% SECTION 5: Calibrate the model
% The joint resistance is (temperature drop across the joint)/(heat flow).
% Fit one resistance to the calibration points: least squares through zero.
dT_test = T1_test - T2_test;                 % measured drop across the joint (deg C)
R_cal   = sum(Q_int(cal).*dT_test(cal))/sum(Q_int(cal).^2);      % (K/W)

% How well the test pins the resistance down. Each drop is the difference
% of two readings, so its standard deviation is sqrt(2)*s_test.
s_R = sqrt(2)*s_test/sqrt(sum(Q_int(cal).^2));                   % (K/W)

%% SECTION 6: Validate the calibrated model on the point held back
R_mc2  = R_cal + s_R*randn(N, 1);            % randn: bell-shaped, mean 0, std 1
T2_mc  = ((Q_int(check) + Q_htr(check))./(eps_mc*sigmaSB*A) + Tw^4).^0.25 - 273.15;
T1_mc  = T2_mc + Q_int(check)*R_mc2;

T1_new  = T2_model(check) + Q_int(check)*R_cal;      % new prediction of the box (deg C)
e1_new  = T1_new - T1_test(check);
s1_new  = sqrt(std(T1_mc)^2 + s_test^2);
agree_new = abs(e1_new) <= 2*s1_new;

%% SECTION 7: The hot case in orbit, before and after the test
% In orbit the radiator faces the Earth and deep space. There are no walls.
T2_orbit     = ((Q_int_orbit + Q_env_orbit)/(epsIR*sigmaSB*A))^0.25 - 273.15;
T1_orbit_old = T2_orbit + Q_int_orbit*R_th;          % with the joint as first modeled
T1_orbit_new = T2_orbit + Q_int_orbit*R_cal;         % with the joint as measured

%% SECTION 8: Print the results
name = {'cold', 'middle', 'hot'};
fprintf('BEFORE CALIBRATION (joint resistance %.2f K/W)\n', R_th);
fprintf('Point    Node      Model    Test     Error   2 x unc.  Agree?\n');
for p = 1:3
    fprintf('%-8s radiator %6.1f  %6.1f   %6.1f   %6.1f     %d\n', ...
            name{p}, T2_model(p), T2_test(p), e2(p), 2*s2_val(p), agree2(p));
    fprintf('%-8s box      %6.1f  %6.1f   %6.1f   %6.1f     %d\n', ...
            name{p}, T1_model(p), T1_test(p), e1(p), 2*s1_val(p), agree1(p));
end

fprintf('\nCALIBRATION\n');
fprintf('Joint resistance from the test = %.3f K/W (standard deviation %.3f K/W)\n', R_cal, s_R);

fprintf('\nAFTER CALIBRATION, at the point held back (%s)\n', name{check});
fprintf('Box: model %.1f C, test %.1f C, error %.1f C, 2 x unc. %.1f C, agree = %d\n', ...
        T1_new, T1_test(check), e1_new, 2*s1_new, agree_new);

fprintf('\nHOT CASE IN ORBIT\n');
fprintf('Before the test: box %.1f C, margin to the %.0f C limit %.1f C\n', ...
        T1_orbit_old, T_max, T_max - T1_orbit_old);
fprintf('After the test:  box %.1f C, margin to the %.0f C limit %.1f C\n', ...
        T1_orbit_new, T_max, T_max - T1_orbit_new);

%% SECTION 9: Plot
% Bars: the model's prediction, plus and minus twice the validation
% uncertainty. Circles: the measurements.
figure;
errorbar(Q_int - 0.4, T2_model, 2*s2_val, 'b.'); hold on;
errorbar(Q_int + 0.4, T1_model, 2*s1_val, 'r.');
plot(Q_int - 0.4, T2_test, 'bo', 'MarkerFaceColor', 'b');
plot(Q_int + 0.4, T1_test, 'ro', 'MarkerFaceColor', 'r');
xlabel('Heat made in the box (W)'); ylabel('Temperature (deg C)');
legend('Radiator, model', 'Box, model', 'Radiator, test', 'Box, test', 'Location', 'northwest');
title('Thermal balance test: model and measurement');
grid on;
