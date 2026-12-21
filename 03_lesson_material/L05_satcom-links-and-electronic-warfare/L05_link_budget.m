%% L05_link_budget.m
% ASTRO 331, Lesson 5 (SATCOM Links and Electronic Warfare): link budget demo
%
% PURPOSE
%   Close the link budget of a satellite downlink, step by step, and show
%   how the link margin changes during a pass as the satellite climbs from
%   the horizon to overhead.
%
% MODEL (the worked example from the Lesson 5 slides)
%   Every gain and loss is in decibels (dB). Every loss is a positive
%   number and is subtracted.
%
%   S      = sqrt((Re*sind(el))^2 + 2*Re*h + h^2) - Re*sind(el)    slant range [km]
%   L_s    = 20*log10(4*pi*S/lambda)                               path loss [dB]
%   G_r    = 10*log10(eta_a*(pi*D/lambda)^2)                       dish gain [dBi]
%   L_pt   = 12*(theta_e/theta_3dB)^2                              pointing loss [dB]
%   P_r    = P_t - L_l + G_t - L_s - L_a - L_pt - L_pol + G_r      received power [dBW]
%   EbN0   = P_r + 228.6 - 10*log10(T_s) - 10*log10(R)             [dB]
%   M_link = EbN0 - EbN0_req - L_i                                 link margin [dB]
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again.
%   Try a different data rate, a bigger dish, or a stronger code, and watch
%   the link margin and the elevation angle at which the link closes.

clear; clc; close all;

%% SECTION 1: Inputs
h        = 550;       % orbit altitude [km]
el_min   = 10;        % minimum elevation angle [deg]
f        = 8.2e9;     % carrier frequency [Hz]
R        = 50e6;      % data rate [bit/s]
P_t_W    = 4;         % transmitter output power [W]
L_l      = 1;         % line loss, transmitter to antenna [dB]
G_t      = 6;         % satellite (transmit) antenna gain [dBi]
D        = 2.4;       % ground dish diameter [m]
eta_a    = 0.55;      % ground dish efficiency [unitless]
theta_e  = 0.2;       % ground dish pointing error [deg]
L_a      = 1.0;       % loss in the atmosphere and rain [dB]
L_pol    = 0.3;       % polarization loss [dB]
T_s      = 135;       % system noise temperature [K]
EbN0_req = 4.1;       % required Eb/N0 for the chosen coding [dB]
L_i      = 2;         % implementation loss [dB]
M_min    = 3;         % link margin needed for the link to close [dB]

%% SECTION 2: Constants
c  = 2.998e8;         % speed of light [m/s]
Re = 6378;            % Earth's radius [km]

%% SECTION 3: Geometry and path loss at the minimum elevation angle
lambda = c/f;                                              % wavelength [m]
S      = sqrt((Re*sind(el_min))^2 + 2*Re*h + h^2) ...
         - Re*sind(el_min);                                % slant range [km]
L_s    = 20*log10(4*pi*(S*1000)/lambda);                   % path loss [dB] (S in m)

%% SECTION 4: Transmit end (the satellite)
P_t  = 10*log10(P_t_W);        % transmitter power [dBW]
EIRP = P_t - L_l + G_t;        % effective isotropic radiated power [dBW]

%% SECTION 5: Receive end (the ground dish)
G_r       = 10*log10(eta_a*(pi*D/lambda)^2);   % dish gain [dBi]
theta_3dB = 70*lambda/D;                       % dish beamwidth [deg]
L_pt      = 12*(theta_e/theta_3dB)^2;          % pointing loss [dB]

%% SECTION 6: Received power, Eb/N0, and link margin
P_r    = EIRP - L_s - L_a - L_pt - L_pol + G_r;        % received power [dBW]
EbN0   = P_r + 228.6 - 10*log10(T_s) - 10*log10(R);    % Eb/N0 [dB]
M_link = EbN0 - EbN0_req - L_i;                        % link margin [dB]
R_max  = R*10^((M_link - M_min)/10);                   % highest data rate that closes [bit/s]

fprintf('Slant range          = %.0f km\n', S);
fprintf('Path loss            = %.1f dB\n', L_s);
fprintf('EIRP                 = %.1f dBW\n', EIRP);
fprintf('Dish gain            = %.1f dBi\n', G_r);
fprintf('Dish beamwidth       = %.2f deg\n', theta_3dB);
fprintf('Pointing loss        = %.2f dB\n', L_pt);
fprintf('Received power       = %.1f dBW\n', P_r);
fprintf('Eb/N0                = %.1f dB\n', EbN0);
fprintf('Link margin          = %.1f dB (needs %.0f dB)\n', M_link, M_min);
fprintf('Highest data rate    = %.1f Mbit/s\n', R_max/1e6);

%% SECTION 7: Link margin during a pass (elevation from el_min to overhead)
% Only the slant range changes here. The atmospheric loss is held at its
% value for the minimum elevation angle, which is a little pessimistic.
el      = el_min:1:90;                                         % elevation angles [deg]
S_el    = sqrt((Re*sind(el)).^2 + 2*Re*h + h^2) - Re*sind(el); % slant range at each angle [km]
L_s_el  = 20*log10(4*pi*(S_el*1000)/lambda);                   % path loss at each angle [dB]
M_el    = M_link + (L_s - L_s_el);                             % margin at each angle [dB]

el_close = el(find(M_el >= M_min, 1));     % lowest elevation at which the link closes [deg]
fprintf('Link closes above    = %.0f deg elevation\n', el_close);

%% SECTION 8: Plot the margin against elevation angle
figure;
plot(el, M_el, 'LineWidth', 2); hold on;
plot([el_min 90], [M_min M_min], '--');    % the margin needed
xlabel('Elevation angle (deg)');
ylabel('Link margin (dB)');
title(sprintf('Link Margin During a Pass at %.0f Mbit/s', R/1e6));
legend('Link margin', 'Margin needed', 'Location', 'southeast');
grid on;
