%% L13_launch_loads.m
% ASTRO 331, Lesson 13: Structures, Materials, Mechanisms & Launch Interface
%
% Checks the primary structure of a satellite against the launch loads in
% a launch vehicle user's guide. The primary structure is a thin-walled
% cylinder that stands on the payload adapter:
%
%        payload and bus (mass m, center of mass z_cm above the base)
%                 |
%          thin-walled cylinder (radius R, length L, wall t_w)
%                 |
%          separation plane  -->  payload adapter  -->  launch vehicle
%
% The script does four things:
%   1. Limit loads: turns the load factors of the user's guide into an
%      equivalent axial load on the cylinder (slides 7-8).
%   2. Checks: margins of safety against yield, ultimate failure and
%      buckling, and the natural frequencies (slides 11-13).
%   3. Sweep: repeats the checks for a range of wall thicknesses to find
%      the thinnest wall that passes (slide 13).
%   4. Monte Carlo: repeats the buckling check many times with uncertain
%      inputs to see how sure the answer is (slide 18).
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
% Satellite
m     = 450;         % launch mass of the satellite (kg)
z_cm  = 0.70;        % height of the center of mass above the separation plane (m)

% Primary structure: a thin-walled cylinder
R     = 0.47;        % radius (m)
L     = 1.4;         % length (m)
t_w   = 1.0e-3;      % wall thickness (m)

% Material: aluminum 7075-T73 (typical values)
E       = 71e9;      % Young's modulus (Pa)
sigma_y = 435e6;     % yield strength (Pa)
sigma_u = 505e6;     % ultimate strength (Pa)
rho_m   = 2810;      % density (kg/m^3)

% Factors of safety (course defaults for a structure that will be tested)
FS_y  = 1.10;        % on yield (unitless)
FS_u  = 1.25;        % on ultimate failure and on buckling (unitless)

% Load cases: the corners of the load factor envelope that put the
% cylinder in compression. Falcon User's Guide, Table 5-3, payloads under
% 1,000 kg. Each row is one corner: [axial g, lateral g].
corners = [11.0  4.0
            5.0  7.5];

% What the user's guide asks of the natural frequencies (Hz)
f_lat_req = 10;      % lowest lateral frequency
f_ax_req  = 25;      % lowest axial frequency

% Sweep and Monte Carlo settings
t_sweep = (0.6:0.01:2.2)*1e-3;   % wall thicknesses to try (m)
N       = 200000;                % number of Monte Carlo trials
t_mc    = 1.3e-3;                % nominal wall thickness for the Monte Carlo (m)

%% SECTION 2: Limit loads
g0 = 9.81;                       % standard gravity (m/s^2)

n_ax  = corners(:,1);            % axial load factor at each corner (g)
n_lat = corners(:,2);            % lateral load factor at each corner (g)

F_ax  = m*g0*n_ax;               % axial force (N)
F_lat = m*g0*n_lat;              % lateral force (N)
M_b   = F_lat*z_cm;              % bending moment at the base (N m)

% A bending moment squeezes one side of the cylinder and stretches the
% other. The equivalent axial load is the axial force that would squeeze
% the whole wall as hard as the worst side.
F_eq  = F_ax + 2*M_b/R;          % equivalent axial load (N)

[F_worst, i_worst] = max(F_eq);  % the corner that governs

%% SECTION 3: Stress and margins of safety
A_x   = 2*pi*R*t_w;              % cross-section area of the wall (m^2)
sigma = F_worst/A_x;             % limit stress (Pa)

MS_y  = sigma_y/(FS_y*sigma) - 1;    % margin of safety against yield
MS_u  = sigma_u/(FS_u*sigma) - 1;    % margin of safety against ultimate failure

%% SECTION 4: Buckling
% A thin wall in compression buckles long before the metal yields.
% gamma corrects the textbook formula for the small dents and waves of a
% real cylinder (NASA SP-8007).
gamma    = 1 - 0.901*(1 - exp(-(1/16)*sqrt(R/t_w)));
sigma_cr = 0.6*gamma*E*t_w/R;            % buckling stress (Pa)
MS_b     = sigma_cr/(FS_u*sigma) - 1;    % margin of safety against buckling

%% SECTION 5: Natural frequencies
% The satellite is treated as a beam fixed at its base, with its mass
% spread evenly along its length.
I_x   = pi*R^3*t_w;                      % area moment of inertia (m^4)
f_lat = 0.560*sqrt(E*I_x/(m*L^3));       % lateral (bending) frequency (Hz)
f_ax  = 0.250*sqrt(A_x*E/(m*L));         % axial frequency (Hz)

%% SECTION 6: Sweep the wall thickness
A_s      = 2*pi*R*t_sweep;
sig_s    = F_worst./A_s;                                  % limit stress (Pa)
gam_s    = 1 - 0.901*(1 - exp(-(1/16)*sqrt(R./t_sweep)));
scr_s    = 0.6*gam_s.*E.*t_sweep/R;                       % buckling stress (Pa)
MS_b_s   = scr_s./(FS_u*sig_s) - 1;                       % margin against buckling
MS_y_s   = sigma_y./(FS_y*sig_s) - 1;                     % margin against yield
f_lat_s  = 0.560*sqrt(E*pi*R^3*t_sweep/(m*L^3));          % lateral frequency (Hz)

% The thinnest wall that passes every check
ok     = (MS_b_s >= 0) & (MS_y_s >= 0) & (f_lat_s >= f_lat_req);
i_ok   = find(ok, 1);
t_min  = t_sweep(i_ok);
m_cyl  = rho_m*2*pi*R*L*t_min;           % mass of that cylinder (kg)

%% SECTION 7: Monte Carlo of the buckling check
% Each trial draws every uncertain input at random from its range, then
% repeats the calculation. rand() gives numbers spread evenly from 0 to 1.
m_mc  = 430 + (500 - 430)*rand(N,1);            % launch mass (kg)
z_mc  = 0.65 + (0.80 - 0.65)*rand(N,1);         % height of the center of mass (m)
tw_mc = t_mc + 0.1e-3*(2*rand(N,1) - 1);        % wall thickness, +/- 0.1 mm (m)
E_mc  = E*(0.97 + 0.06*rand(N,1));              % Young's modulus, +/- 3% (Pa)

% Equivalent axial load at every corner, for every trial. Keep the worst.
F_mc = zeros(N,1);
for k = 1:size(corners,1)
    F_k  = m_mc*g0*corners(k,1) + 2*(m_mc*g0*corners(k,2).*z_mc)/R;
    F_mc = max(F_mc, F_k);
end

sig_mc  = F_mc./(2*pi*R*tw_mc);
gam_mc  = 1 - 0.901*(1 - exp(-(1/16)*sqrt(R./tw_mc)));
scr_mc  = 0.6*gam_mc.*E_mc.*tw_mc/R;
MS_mc   = scr_mc./(FS_u*sig_mc) - 1;            % margin against buckling

MS_sorted = sort(MS_mc);
MS_p05    = MS_sorted(round(0.05*N));           % 5% of trials fall below this
MS_p95    = MS_sorted(round(0.95*N));           % 95% of trials fall below this
share_neg = sum(MS_mc < 0)/N;                   % share of trials below zero

%% SECTION 8: Print the results
fprintf('LIMIT LOADS\n');
for k = 1:size(corners,1)
    fprintf('Corner %d (%4.1f g axial, %4.1f g lateral): F_ax %6.1f kN, M_b %6.2f kN m, F_eq %6.1f kN\n', ...
            k, n_ax(k), n_lat(k), F_ax(k)/1e3, M_b(k)/1e3, F_eq(k)/1e3);
end
fprintf('Corner %d governs: F_eq = %.1f kN\n\n', i_worst, F_worst/1e3);

fprintf('CHECKS at a wall of %.2f mm\n', t_w*1e3);
fprintf('Limit stress                = %.1f MPa\n', sigma/1e6);
fprintf('Margin of safety, yield     = %.2f\n', MS_y);
fprintf('Margin of safety, ultimate  = %.2f\n', MS_u);
fprintf('Buckling: gamma = %.3f, buckling stress = %.1f MPa\n', gamma, sigma_cr/1e6);
fprintf('Margin of safety, buckling  = %.2f\n', MS_b);
fprintf('Lateral frequency = %.1f Hz (the guide asks for more than %.0f Hz)\n', f_lat, f_lat_req);
fprintf('Axial frequency   = %.1f Hz (the guide asks for more than %.0f Hz)\n\n', f_ax, f_ax_req);

fprintf('SWEEP\n');
fprintf('Thinnest wall that passes every check = %.2f mm (cylinder mass %.1f kg)\n\n', t_min*1e3, m_cyl);

fprintf('MONTE CARLO of the buckling check at a wall of %.1f mm (%d trials)\n', t_mc*1e3, N);
fprintf('5%% to 95%% of trials: margin of safety %.2f to %.2f\n', MS_p05, MS_p95);
fprintf('Share of trials with a margin of safety below zero: %.1f%%\n', 100*share_neg);

%% SECTION 9: Plots
figure;
plot(t_sweep*1e3, FS_u*sig_s/1e6, 'r-', 'LineWidth', 2); hold on;
plot(t_sweep*1e3, scr_s/1e6, 'b-', 'LineWidth', 2);
plot([t_min t_min]*1e3, [0 100], 'k--');
xlabel('wall thickness (mm)'); ylabel('stress (MPa)');
legend('design stress, FS_u times the limit stress', 'buckling stress', 'thinnest wall that passes');
title('Stress vs. wall thickness'); grid on;

figure;
[counts, centers] = hist(MS_mc, 60);
bar(centers, counts, 1); hold on;
plot([0 0], [0 max(counts)], 'r--', 'LineWidth', 2);
xlabel('margin of safety against buckling (unitless)'); ylabel('trials');
title(sprintf('Monte Carlo at a wall of %.1f mm', t_mc*1e3));
