%% L04_battery_dod_montecarlo.m
% ASTRO 331, Lesson 4 (Electrical Power Subsystem): Monte Carlo demo
%
% PURPOSE
%   Estimate the spread in battery depth of discharge (DoD) during eclipse
%   when the inputs are uncertain. A single "nominal" calculation gives one
%   number; a Monte Carlo simulation runs thousands of random cases and shows
%   the whole distribution, so we can design to a percentile (e.g., 95th).
%
% MODEL (one eclipse)
%   E_e = (P_load * T_e + dP_dl * t_dl) / 60      eclipse energy [W*h]
%   DoD = E_e / (eta_bat * C_bat)                  depth of discharge [-]
%     P_load  : eclipse load in nominal mode [W]       (uncertain, normal)
%     dP_dl   : extra power during a downlink pass [W] (fixed)
%     t_dl    : minutes of the pass that fall in eclipse (uncertain, uniform)
%     T_e     : eclipse duration [min] (from orbit geometry)
%     C_bat   : battery capacity [W*h] (uncertain, normal)
%     eta_bat : battery discharge efficiency [-]
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again to
%   see how each uncertainty moves the 95th percentile.

clear; clc; close all;

%% SECTION 1: Inputs (notional LEO smallsat from the Lesson 4 slides)
N        = 10000;     % number of random trials
h        = 500;       % altitude [km]
Re       = 6378.137;  % Earth radius [km]
mu       = 398600.44; % Earth gravitational parameter [km^3/s^2]

P_mean   = 30;        % mean eclipse load [W]
P_sigma  = 3;         % standard deviation of eclipse load [W]
dP_dl    = 35;        % extra power while downlinking [W]
t_dl_max = 10;        % downlink minutes in eclipse: uniform from 0 to this [min]
C_mean   = 100;       % mean battery capacity [W*h]
C_sigma  = 3;         % standard deviation of capacity [W*h]
eta_bat  = 0.9;       % battery discharge efficiency [-]
DoD_lim  = 0.25;      % allowed depth of discharge [-]

%% SECTION 2: Orbit geometry (Astro 310 equations, worst-case eclipse)
r      = Re + h;                         % orbit radius [km]
Period = 2*pi*sqrt(r^3/mu)/60;           % orbit period [min]
rho    = asind(Re/r);                    % Earth angular radius [deg]
T_e    = (2*rho/360)*Period;             % eclipse time [min]
fprintf('Period = %.1f min, eclipse = %.1f min\n', Period, T_e);

%% SECTION 3: Draw random inputs (one value per trial)
P_load = P_mean + P_sigma*randn(N,1);    % normal distribution
t_dl   = t_dl_max*rand(N,1);             % uniform distribution, 0 to t_dl_max
C_bat  = C_mean + C_sigma*randn(N,1);    % normal distribution

%% SECTION 4: Compute DoD for every trial (element-wise math with .* and ./)
E_e = (P_load*T_e + dP_dl*t_dl)/60;      % eclipse energy [W*h]
DoD = E_e ./ (eta_bat*C_bat);            % depth of discharge [-]

%% SECTION 5: Summarize
DoD_nom  = (P_mean*T_e/60)/(eta_bat*C_mean);   % nominal: mean load, no downlink
DoD_sort = sort(DoD);
DoD_95   = DoD_sort(round(0.95*N));            % 95th percentile
P_exceed = mean(DoD > DoD_lim);                % fraction of trials over the limit

fprintf('Nominal DoD         = %.1f %%\n', 100*DoD_nom);
fprintf('Mean DoD            = %.1f %%\n', 100*mean(DoD));
fprintf('95th percentile DoD = %.1f %%\n', 100*DoD_95);
fprintf('P(DoD > %.0f %%)      = %.1f %%\n', 100*DoD_lim, 100*P_exceed);

%% SECTION 6: Plot the distribution
figure;
histogram(100*DoD, 50); hold on;               % histogram of all trials
xline(100*DoD_nom, '--', 'Nominal');           % vertical reference lines
xline(100*DoD_95,  '-',  '95th percentile');
xline(100*DoD_lim, ':',  'Limit');
xlabel('Eclipse depth of discharge (%)');
ylabel('Number of trials');
title(sprintf('%.0f%% of trials exceed the DoD limit', 100*P_exceed));
grid on;
