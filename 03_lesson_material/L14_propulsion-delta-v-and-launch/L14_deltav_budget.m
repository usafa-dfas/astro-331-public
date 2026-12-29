%% L14_deltav_budget.m
% ASTRO 331, Lesson 14: Propulsion, Delta-V Budgets & Launch
%
% Builds the delta-V budget of a satellite in a circular low Earth orbit
% (LEO), and sizes the propellant and the tank that the budget needs:
%
%   mission  -->  delta-V budget  -->  propellant mass  -->  tank
%   (orbit,       (one line for        (rocket             (volume, radius,
%    life)         each maneuver)       equation)           wall, mass)
%
% The script does six things:
%   1. Delta-V budget: one line for each maneuver, with margin (slides 8-9).
%   2. Propellant: the rocket equation turns the budget into mass (slide 10).
%   3. Options: the same budget flown with five kinds of thruster
%      (slides 11-13).
%   4. Tank: a spherical tank for the propellant (slides 14-15).
%   5. Sweep: repeats the budget for a range of altitudes to show how drag
%      and the deorbit burn trade against each other (slide 8).
%   6. Monte Carlo: flies the mission many times with uncertain inputs to
%      see how often the loaded propellant is enough (slide 20).
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
% Satellite and orbit
m_dry  = 400;        % dry mass: the satellite without propellant (kg)
h      = 500;        % altitude of the circular orbit (km)
A_r    = 3.0;        % area that faces the direction of flight (m^2)
C_d    = 2.2;        % drag coefficient (unitless); course default
L_yr   = 5;          % design life (yr)

% Maneuvers
dV_insert = 15;      % correction of the launch vehicle's insertion error (m/s)
dV_ca_yr  = 1.0;     % collision avoidance, each year (m/s)
h_p       = 50;      % perigee altitude of the disposal orbit (km)

% Margins on the delta-V budget (course defaults)
M_calc = 0.05;       % on maneuvers that can be calculated (unitless)
M_est  = 1.00;       % on estimates: drag makeup, collision avoidance (unitless)

% Chemical thruster: hydrazine monopropellant
I_sp   = 220;        % specific impulse (s)
F_t    = 4.0;        % thrust of the thrusters that fire together (N)
f_res  = 0.02;       % residual: propellant that cannot be used, as a
                     % fraction of the usable propellant (unitless)

% Electric thruster for the comparison in Section 6: a Hall thruster
I_sp_e = 1500;       % specific impulse (s)
P_in   = 600;        % electrical power into the thruster (W)
eta_t  = 0.50;       % thruster efficiency (unitless)

% Tank: a sphere of titanium (Ti-6Al-4V, typical values)
rho_p   = 1010;      % density of hydrazine (kg/m^3)
f_u     = 0.25;      % ullage: the fraction of the tank that holds gas (unitless)
p_t     = 2.4e6;     % highest pressure in the tank (Pa)
sigma_y = 880e6;     % yield strength (Pa)
sigma_u = 950e6;     % ultimate strength (Pa)
rho_m   = 4430;      % density of the tank wall (kg/m^3)
FS_y    = 1.10;      % factor of safety on yield (unitless)
FS_u    = 1.25;      % factor of safety on ultimate failure (unitless)

% Sweep and Monte Carlo settings
h_sweep = 350:10:800;    % altitudes to try (km)
N       = 200000;        % number of Monte Carlo trials

% Constants
mu    = 398600.4418;     % Earth's gravitational parameter (km^3/s^2)
R_E   = 6378.137;        % Earth's equatorial radius (km)
g_0   = 9.81;            % standard gravity (m/s^2)
yr    = 365.25*86400;    % seconds in a year (s)

% Density of the upper atmosphere (U.S. Standard Atmosphere, 1976), the
% table of Lesson 9. The real density changes by a factor of ten or more
% with the Sun's activity.
h_tab   = [200 300 400 500 600 700 800];                                  % km
rho_tab = [2.54e-10 1.92e-11 2.80e-12 5.22e-13 1.14e-13 3.07e-14 1.14e-14]; % kg/m^3

%% SECTION 2: The orbit
r     = R_E + h;                 % orbit radius (km)
v     = sqrt(mu/r)*1000;         % orbital speed (m/s)
P_orb = 2*pi*sqrt(r^3/mu);       % period (s)

% Density at this altitude: interpolate the table on a log scale, because
% density falls by a constant factor for each step in altitude
rho_a = 10^interp1(h_tab, log10(rho_tab), h);

fprintf('ORBIT\n');
fprintf('  Altitude %.0f km: radius %.0f km, speed %.0f m/s, period %.0f s\n', h, r, v, P_orb);
fprintf('  Density of the atmosphere: %.3g kg/m^3\n\n', rho_a);

%% SECTION 3: The delta-V of each maneuver
% Drag makeup. Drag shrinks the orbit by da each orbit (Lesson 11). A small
% change da in the size of a circular orbit costs dV = v*da/(2r).
% The dry mass is used: the lightest satellite decays the fastest.
da        = 2*pi*(C_d*A_r/m_dry)*rho_a*(r*1000)^2;   % decay in one orbit (m)
dV_orbit  = v*da/(2*r*1000);                         % delta-V to undo it (m/s)
dV_drag   = dV_orbit*(yr/P_orb)*L_yr;                % over the design life (m/s)

% Collision avoidance over the design life
dV_ca     = dV_ca_yr*L_yr;                           % (m/s)

% Deorbit: one burn that lowers the perigee to h_p. It is the first burn
% of a Hohmann transfer (Astro 310): the speed of the circular orbit less
% the speed at the apogee of the transfer ellipse.
r_p       = R_E + h_p;                               % perigee radius (km)
a_t       = (r + r_p)/2;                             % semimajor axis of the transfer (km)
v_apo     = sqrt(mu*(2/r - 1/a_t))*1000;             % speed at its apogee (m/s)
dV_deorb  = v - v_apo;                               % (m/s)

%% SECTION 4: The delta-V budget
dV_calc   = dV_insert + dV_deorb;                    % calculated maneuvers (m/s)
dV_est    = dV_drag + dV_ca;                         % estimated maneuvers (m/s)
dV_total  = (1 + M_calc)*dV_calc + (1 + M_est)*dV_est;   % budget with margin (m/s)

fprintf('DELTA-V BUDGET (m/s)                     estimate   margin   with margin\n');
fprintf('  Insertion correction                    %7.1f    %4.0f%%    %7.1f\n', dV_insert, 100*M_calc, (1+M_calc)*dV_insert);
fprintf('  Drag makeup, %.0f yr (%.2f m/orbit)        %7.1f    %4.0f%%    %7.1f\n', L_yr, da, dV_drag, 100*M_est, (1+M_est)*dV_drag);
fprintf('  Collision avoidance, %.0f yr              %7.1f    %4.0f%%    %7.1f\n', L_yr, dV_ca, 100*M_est, (1+M_est)*dV_ca);
fprintf('  Deorbit to a %.0f km perigee             %7.1f    %4.0f%%    %7.1f\n', h_p, dV_deorb, 100*M_calc, (1+M_calc)*dV_deorb);
fprintf('  TOTAL                                   %7.1f             %7.1f\n\n', dV_calc + dV_est, dV_total);

%% SECTION 5: Propellant (the rocket equation)
% dV = I_sp*g_0*ln(m_0/m_f). After the last burn the satellite is dry, so
% m_f = m_dry, and the usable propellant is m_p = m_dry*(exp(dV/(I_sp*g_0)) - 1).
m_p     = m_dry*(exp(dV_total/(I_sp*g_0)) - 1);      % usable propellant (kg)
m_load  = (1 + f_res)*m_p;                           % loaded propellant (kg)
m_0     = m_dry + m_load;                            % launch (wet) mass (kg)

fprintf('PROPELLANT (hydrazine, I_sp = %.0f s)\n', I_sp);
fprintf('  Usable propellant:  %6.1f kg\n', m_p);
fprintf('  Loaded propellant:  %6.1f kg (with %.0f%% residual)\n', m_load, 100*f_res);
fprintf('  Launch mass:        %6.1f kg (%.1f%% of it is propellant)\n\n', m_0, 100*m_load/m_0);

%% SECTION 6: The same budget with other thrusters
% Each row: name, specific impulse (s)
names   = {'Cold gas (nitrogen)', 'Monopropellant (hydrazine)', ...
           'Bipropellant', 'Hall thruster (xenon)', 'Gridded ion (xenon)'};
I_sp_k  = [70 220 310 1500 3000];
m_p_k   = m_dry*(exp(dV_total./(I_sp_k*g_0)) - 1);   % usable propellant (kg)

fprintf('THE SAME %.0f m/s WITH OTHER THRUSTERS\n', dV_total);
for k = 1:numel(I_sp_k)
    fprintf('  %-28s I_sp %5.0f s: %6.1f kg of propellant\n', names{k}, I_sp_k(k), m_p_k(k));
end

% Thrust and burn time. An electric thruster turns electrical power into
% thrust: F_t = 2*eta_t*P_in/(I_sp*g_0). The burn time of any thruster
% follows from its propellant flow: t_b = m_p*I_sp*g_0/F_t.
F_t_e   = 2*eta_t*P_in/(I_sp_e*g_0);                 % thrust of the Hall thruster (N)
m_p_e   = m_dry*(exp(dV_total/(I_sp_e*g_0)) - 1);    % its propellant (kg)
t_b     = m_p*I_sp*g_0/F_t;                          % total burn time, hydrazine (s)
t_b_e   = m_p_e*I_sp_e*g_0/F_t_e;                    % total burn time, Hall (s)

fprintf('\nTHRUST AND TIME\n');
fprintf('  Hydrazine: %.1f N,   %6.1f kg, total burn time %6.1f hours\n', F_t, m_p, t_b/3600);
fprintf('  Hall:      %.4f N, %6.1f kg, total burn time %6.1f days at %.0f W\n\n', F_t_e, m_p_e, t_b_e/86400, P_in);

%% SECTION 7: The tank
V_p     = m_load/rho_p;                              % volume of the propellant (m^3)
V_tank  = V_p/(1 - f_u);                             % volume of the tank (m^3)
r_t     = (3*V_tank/(4*pi))^(1/3);                   % radius of a spherical tank (m)

% Wall: the stress in a thin sphere is p_t*r_t/(2*t_w). Hold it below the
% allowable stress: the smaller of yield/FS_y and ultimate/FS_u (Lesson 13).
sigma_allow = min(sigma_y/FS_y, sigma_u/FS_u);       % allowable stress (Pa)
t_w     = p_t*r_t/(2*sigma_allow);                   % thinnest wall (m)
m_tank  = 4*pi*r_t^2*t_w*rho_m;                      % mass of the shell (kg)

fprintf('TANK (titanium sphere)\n');
fprintf('  Propellant volume %.1f L, tank volume %.1f L, radius %.3f m\n', 1000*V_p, 1000*V_tank, r_t);
fprintf('  Allowable stress %.0f MPa, wall %.2f mm, shell mass %.2f kg\n\n', sigma_allow/1e6, 1000*t_w, m_tank);

%% SECTION 8: Sweep the altitude
% Low orbits pay for drag every year. High orbits pay for a longer way
% down at the end. The same budget is repeated for each altitude.
r_s        = R_E + h_sweep;                                  % km
v_s        = sqrt(mu./r_s)*1000;                             % m/s
P_s        = 2*pi*sqrt(r_s.^3/mu);                           % s
rho_s      = 10.^interp1(h_tab, log10(rho_tab), h_sweep);    % kg/m^3
da_s       = 2*pi*(C_d*A_r/m_dry)*rho_s.*(r_s*1000).^2;      % m per orbit
dV_drag_s  = v_s.*da_s./(2*r_s*1000).*(yr./P_s)*L_yr;        % m/s
a_t_s      = (r_s + r_p)/2;                                  % km
dV_deorb_s = v_s - sqrt(mu*(2./r_s - 1./a_t_s))*1000;        % m/s
dV_tot_s   = (1 + M_calc)*(dV_insert + dV_deorb_s) + (1 + M_est)*(dV_drag_s + dV_ca);
[dV_min, i_min] = min(dV_tot_s);

fprintf('SWEEP\n');
fprintf('  The budget is smallest, %.0f m/s, at %.0f km\n\n', dV_min, h_sweep(i_min));

%% SECTION 9: Monte Carlo
% Four inputs are uncertain. Each trial draws them and finds the usable
% propellant that the mission really needs, with no margin. The trial
% runs short if that is more than the usable propellant in the tank, m_p.
% rand() gives numbers spread evenly from 0 to 1, so the answers change a
% little from run to run.
k_rho   = 10.^(-0.5 + 1.0*rand(N,1));       % density: 0.32 to 3.2 times the table
I_sp_mc = 210 + 20*rand(N,1);               % specific impulse: 210 to 230 s
m_mc    = m_dry*(1 + 0.10*rand(N,1));       % dry mass: up to 10% heavier than planned (kg)
ca_mc   = 3.0*dV_ca_yr*rand(N,1)*L_yr;      % collision avoidance: 0 to 3 times the plan (m/s)

% Drag falls as the mass grows; the density multiplies it
dV_drag_mc = dV_drag*k_rho.*(m_dry./m_mc);
dV_mc      = dV_insert + dV_deorb + dV_drag_mc + ca_mc;        % m/s
need       = m_mc.*(exp(dV_mc./(I_sp_mc*g_0)) - 1);            % usable propellant needed (kg)
p_short    = 100*mean(need > m_p);                             % percent of trials that run short
s_need     = sort(need);

fprintf('MONTE CARLO (%d trials)\n', N);
fprintf('  Usable propellant in the tank:       %.1f kg\n', m_p);
fprintf('  Needed: median %.1f kg, 95th percentile %.1f kg\n', s_need(round(0.50*N)), s_need(round(0.95*N)));
fprintf('  Trials that run out of propellant:   %.1f%%\n', p_short);

%% SECTION 10: Plots
figure(1);
plot(h_sweep, (1 + M_est)*dV_drag_s, 'b-', 'LineWidth', 1.5); hold on;
plot(h_sweep, (1 + M_calc)*dV_deorb_s, 'r-', 'LineWidth', 1.5);
plot(h_sweep, dV_tot_s, 'k-', 'LineWidth', 2);
plot(h_sweep(i_min), dV_min, 'ko', 'MarkerSize', 8);
xlabel('Altitude (km)'); ylabel('Delta-V with margin (m/s)');
legend('Drag makeup', 'Deorbit burn', 'Whole budget', 'Smallest budget');
title('Delta-V Budget vs. Altitude'); grid on;

figure(2);
[counts, centers] = hist(need, 60);
bar(centers, 100*counts/N, 1); hold on;
plot([m_p m_p], [0 1.05*max(100*counts/N)], 'r-', 'LineWidth', 2);
xlabel('Usable propellant needed (kg)'); ylabel('Percent of trials');
title('Monte Carlo: Propellant Needed vs. Propellant in the Tank'); grid on;
