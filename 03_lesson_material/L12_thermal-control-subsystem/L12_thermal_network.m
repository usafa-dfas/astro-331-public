%% L12_thermal_network.m
% ASTRO 331, Lesson 12: Thermal Control Subsystem (TCS)
%
% A two-node thermal network: an electronics box (node 1) bolted to a
% radiator (node 2) that faces the Earth.
%
%   heat made in the box --> through the bolted joint --> radiator --> space
%                                                           ^
%                                   albedo and Earth infrared land here
%
% The script does three things:
%   1. Steady state: the hot-case and cold-case temperatures (slides 9-11).
%   2. Transient: steps both cases through several orbits of sunlight and
%      eclipse (slide 13), with a heater on a thermostat.
%   3. Monte Carlo: repeats the hot case many times with uncertain inputs
%      to see how far the prediction could be off (slide 17).
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
% Orbit
h      = 500;        % altitude (km)

% Radiator (node 2)
A      = 0.20;       % radiator area (m^2)
alphaS = 0.30;       % solar absorptivity, white paint at end of life (unitless)
epsIR  = 0.90;       % infrared emissivity (unitless)
C2     = 1350;       % thermal capacitance of the radiator, m*c_p (J/K)

% Box (node 1)
R_th   = 0.20;       % thermal resistance of the bolted joint (K/W)
C1     = 2250;       % thermal capacitance of the box, m*c_p (J/K)
T_max  = 50;         % upper operating limit of the box (deg C)
T_min  = -20;        % lower operating limit of the box (deg C)

% The two cases. Column 1 is the hot case, column 2 is the cold case.
Q_int  = [ 30    8];   % heat made in the box (W): imaging, standby
S_alb  = [422  303];   % albedo flux at the Earth's surface (W/m^2)
S_IR   = [244  218];   % Earth infrared flux at the Earth's surface (W/m^2)

% Heater on the box, switched by a thermostat
P_htr  = 10;         % heater power when it is on (W)
T_set  = -9;         % the heater turns on when the box is colder than this (deg C)

% Simulation settings
n_orbits = 5;        % orbits to simulate
dt       = 5;        % time step (s)
T_start  = 20;       % temperature of both nodes at the start (deg C)
N        = 200000;   % number of Monte Carlo trials

%% SECTION 2: Constants and the orbit
sigmaSB = 5.67e-8;           % Stefan-Boltzmann constant (W/(m^2 K^4))
R_E     = 6378.137;          % radius of the Earth (km)
mu      = 398600.4418;       % gravitational parameter of the Earth (km^3/s^2)

r      = R_E + h;                        % orbit radius (km)
period = 2*pi*sqrt(r^3/mu);              % orbit period (s)
rho    = asin(R_E/r);                    % angular radius of the Earth (rad)
T_e    = period*(2*rho)/(2*pi);          % longest eclipse (s), Lesson 4
F      = (R_E/r)^2;                      % how much weaker the Earth's fluxes are at altitude

%% SECTION 3: Steady state (the hand calculation of the lesson)
% Radiator first: heat out = heat in. Then walk back up the network: the
% box is hotter than the radiator by (heat flow) x (resistance).
%   Hot case:  the Earth below is always sunlit (albedo all the time).
%   Cold case: the Earth below is always dark (no albedo).
Q_env_hot  = (alphaS*S_alb(1) + epsIR*S_IR(1))*F*A;         % absorbed from the Earth (W)
Q_env_cold = (epsIR*S_IR(2))*F*A;                           % infrared only (W)

T2_hot  = ((Q_int(1) + Q_env_hot )/(epsIR*sigmaSB*A))^0.25;  % radiator (K)
T2_cold = ((Q_int(2) + Q_env_cold)/(epsIR*sigmaSB*A))^0.25;  % radiator (K)

T1_hot  = T2_hot  + Q_int(1)*R_th;       % box (K)
T1_cold = T2_cold + Q_int(2)*R_th;       % box (K)

%% SECTION 4: Transient (step through the orbits)
% Each node obeys:  C * (change in T per second) = heat in - heat out.
% Take a small step in time, update both temperatures, and repeat.
n_steps = round(n_orbits*period/dt);
t   = (0:n_steps)*dt;                    % time (s)
T1  = zeros(2, n_steps+1);               % box temperature (K); row 1 hot, row 2 cold
T2  = zeros(2, n_steps+1);               % radiator temperature (K)
htr = zeros(2, n_steps);                 % 1 when the heater is on, 0 when it is off

for c = 1:2                              % c = 1: hot case; c = 2: cold case
    T1(c, 1) = T_start + 273.15;
    T2(c, 1) = T_start + 273.15;
    for k = 1:n_steps
        % Where are we in the orbit? Sunlight comes first, then eclipse.
        time_in_orbit = mod(t(k), period);
        sunlit = time_in_orbit < (period - T_e);

        % Heat the radiator absorbs from the Earth (W)
        if sunlit
            Q_env = (alphaS*S_alb(c) + epsIR*S_IR(c))*F*A;
        else
            Q_env = (epsIR*S_IR(c))*F*A;         % no albedo over the dark side
        end

        % Thermostat: the heater is on only when the box is too cold
        if T1(c, k) < T_set + 273.15
            htr(c, k) = 1;
        end

        % Heat flows (W)
        Q_12  = (T1(c, k) - T2(c, k))/R_th;          % box to radiator, by conduction
        Q_out = epsIR*sigmaSB*A*T2(c, k)^4;          % radiator to space, by radiation

        % Update the two temperatures
        T1(c, k+1) = T1(c, k) + dt*(Q_int(c) + htr(c, k)*P_htr - Q_12)/C1;
        T2(c, k+1) = T2(c, k) + dt*(Q_12 + Q_env - Q_out)/C2;
    end
end

% Highest and lowest box temperature in the last orbit of each case (deg C)
last   = t > (n_orbits - 1)*period;
T1_max = max(T1(:, last), [], 2) - 273.15;
T1_min = min(T1(:, last), [], 2) - 273.15;
duty   = mean(htr, 2);                   % fraction of the time the heater was on

%% SECTION 5: Monte Carlo of the hot case
% The inputs are not known exactly. Draw each one at random from a range,
% repeat the steady-state calculation N times, and look at the spread.
% rand(N,1) gives N numbers spread evenly between 0 and 1.
alpha_mc = 0.25 + 0.10*rand(N, 1);       % absorptivity: 0.25 to 0.35
eps_mc   = 0.87 + 0.06*rand(N, 1);       % emissivity:   0.87 to 0.93
R_mc     = 0.14 + 0.12*rand(N, 1);       % resistance:   0.14 to 0.26 K/W
Q_mc     = 27   + 6*rand(N, 1);          % heat made:    27 to 33 W

Q_env_mc = (alpha_mc*S_alb(1) + eps_mc*S_IR(1))*F*A;                 % (W)
T2_mc    = ((Q_mc + Q_env_mc)./(eps_mc*sigmaSB*A)).^0.25;            % radiator (K)
T1_mc    = T2_mc + Q_mc.*R_mc - 273.15;                              % box (deg C)

T1_sorted = sort(T1_mc);
T1_p05    = T1_sorted(round(0.05*N));    % 5% of the trials are colder than this
T1_p95    = T1_sorted(round(0.95*N));    % 95% of the trials are colder than this
share_hot = sum(T1_mc > T_max)/N;        % share of trials above the limit

%% SECTION 6: Print the results
fprintf('Orbit period            = %.1f min\n', period/60);
fprintf('Longest eclipse         = %.1f min\n', T_e/60);
fprintf('Factor (R_E/(R_E+h))^2  = %.3f\n\n', F);

fprintf('STEADY STATE\n');
fprintf('Hot case:  radiator %6.1f C, box %6.1f C, margin to the limit %5.1f C\n', ...
        T2_hot - 273.15, T1_hot - 273.15, T_max - (T1_hot - 273.15));
fprintf('Cold case: radiator %6.1f C, box %6.1f C, margin to the limit %5.1f C\n\n', ...
        T2_cold - 273.15, T1_cold - 273.15, (T1_cold - 273.15) - T_min);

fprintf('TRANSIENT (last of %d orbits)\n', n_orbits);
fprintf('Hot case:  box between %6.1f C and %6.1f C\n', T1_min(1), T1_max(1));
fprintf('Cold case: box between %6.1f C and %6.1f C, heater on %.0f%% of the time\n\n', ...
        T1_min(2), T1_max(2), 100*duty(2));

fprintf('MONTE CARLO of the hot case (%d trials)\n', N);
fprintf('5%% to 95%% of trials: %.1f C to %.1f C\n', T1_p05, T1_p95);
fprintf('Share of trials above the %.0f C limit: %.2f%%\n', T_max, 100*share_hot);

%% SECTION 7: Plots
figure;
plot(t/60, T1(1, :) - 273.15, 'r', 'LineWidth', 1.5); hold on;
plot(t/60, T1(2, :) - 273.15, 'b', 'LineWidth', 1.5);
plot([0 t(end)/60], [T_max T_max], 'r:');
plot([0 t(end)/60], [T_min T_min], 'b:');
xlabel('Time (min)'); ylabel('Box temperature (deg C)');
legend('Hot case', 'Cold case', 'Upper limit', 'Lower limit', 'Location', 'east');
title('Box temperature through the orbits');
grid on;

figure;
hist(T1_mc, 40);
xlabel('Box temperature in the hot case (deg C)'); ylabel('Number of trials');
title('Monte Carlo of the hot case');
