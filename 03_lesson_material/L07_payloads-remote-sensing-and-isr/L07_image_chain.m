%% L07_image_chain.m
% ASTRO 331, Lesson 7 (Payloads: Remote Sensing and ISR): image chain demo
%
% PURPOSE
%   Follow one line of an image through the imaging chain:
%     scene  ->  optics (blur)  ->  detector (pixels)  ->  noise
%   and see which part of the chain limits what the image shows.
%
% MODEL
%   The scene is a "bar target": groups of three bright bars on a dark
%   background. Each group has narrower bars than the one before it.
%
%   Optics:   every point of the scene is spread into a spot. The full
%             width of the spot on the ground is the diffraction
%             resolution, Res_d = 2.44*lambda*h/D. The spot is modeled
%             as a bell curve that is half as wide as that at half of
%             its peak (a simple stand-in for the real spot shape).
%   Detector: each pixel reports the average brightness over its own
%             strip of ground, which is one GSD wide. GSD = p*h/f_l.
%   Noise:    each pixel collects n_sig electrons from a bright bar.
%             Shot noise is sqrt(signal). Read noise is n_read.
%
%   The last section checks the SNR equation from the lesson with a
%   Monte Carlo run:
%     SNR = n_sig / sqrt(n_sig + n_dark + n_read^2)
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again.
%   Try D = 0.25, or p = 11e-6, or n_sig = 300 (one change at a time).

clear; clc; close all;

%% SECTION 1: Inputs (the example imager from the lesson)
h      = 450e3;     % altitude (m)
D      = 0.5;       % aperture diameter (m)
f_l    = 2.0;       % focal length (m)
p      = 5.5e-6;    % pixel pitch (m)
lambda = 0.65e-6;   % wavelength (m)
n_sig  = 9000;      % signal one pixel collects from a bright bar (electrons)
n_dark = 0;         % dark-current signal in one pixel (electrons)
n_read = 30;        % read noise (electrons)

bar_widths = [4 2 1.5 1 0.75];   % width of the bars in each group (m)

%% SECTION 2: The two resolution numbers from the lesson
GSD   = p*h/f_l;               % ground sample distance (m)
Res_d = 2.44*lambda*h/D;       % diffraction resolution (m)

fprintf('GSD   = %.2f m\n', GSD);
fprintf('Res_d = %.2f m\n', Res_d);
if Res_d > GSD
    fprintf('Res_d is larger: diffraction-limited\n\n');
else
    fprintf('GSD is larger: pixel-limited\n\n');
end

%% SECTION 3: Build the scene on a fine grid (one point every centimeter)
dx     = 0.01;    % spacing of the grid on the ground (m)
dark   = 0.2;     % brightness of the background (bright bars are 1)
gap    = dark*ones(1, round(3/dx));          % 3 m of background

scene = gap;
for w = bar_widths
    bright = ones(1, round(w/dx));           % one bright bar
    space  = dark*ones(1, round(w/dx));      % the dark space next to it
    scene  = [scene, bright, space, bright, space, bright, gap]; %#ok<AGROW>
end
x = (0:numel(scene)-1)*dx;                   % position on the ground (m)

%% SECTION 4: Optics. Blur the scene with the spot
fwhm   = Res_d/2;              % width of the spot at half its peak (m)
sigma  = fwhm/2.355;           % the same width as a standard deviation (m)
xk     = -3*sigma:dx:3*sigma;  % positions across the spot (m)
spot   = exp(-xk.^2/(2*sigma^2));
spot   = spot/sum(spot);       % the spot must not add or remove light

% conv() slides the spot along the scene and adds up the overlap.
% Subtracting the background first keeps the two ends of the scene dark.
after_optics = dark + conv(scene - dark, spot, 'same');

%% SECTION 5: Detector. Average the blurred scene over each pixel
n_pix  = floor(x(end)/GSD);    % number of whole pixels along the line
pixels = zeros(1, n_pix);
for k = 1:n_pix
    in_this_pixel = (x >= (k-1)*GSD) & (x < k*GSD);
    pixels(k) = mean(after_optics(in_this_pixel));
end
x_pix = ((1:n_pix) - 0.5)*GSD; % center of each pixel on the ground (m)

%% SECTION 6: Noise. Convert to electrons and add random noise
signal   = n_sig*pixels;                              % electrons
noise    = sqrt(signal + n_dark + n_read^2).*randn(1, n_pix);
measured = signal + noise;                            % what is recorded

%% SECTION 7: Plot the three stages
figure;
subplot(3,1,1);
plot(x, scene, 'k');
ylabel('Brightness'); title('Scene: bar target'); ylim([0 1.2]);

subplot(3,1,2);
plot(x, after_optics, 'b');
ylabel('Brightness'); ylim([0 1.2]);
title(sprintf('After the optics (Res_d = %.2f m)', Res_d));

subplot(3,1,3);
stairs(x_pix - GSD/2, measured, 'r');
ylabel('Electrons'); xlabel('Distance on the ground (m)');
title(sprintf('What the pixels record (GSD = %.2f m)', GSD));

%% SECTION 8: Monte Carlo check of the SNR equation
% Read one bright pixel many times. Each read has its own random noise.
N_trials = 20000;
shot   = sqrt(n_sig + n_dark)*randn(N_trials, 1);   % shot noise (electrons)
read   = n_read*randn(N_trials, 1);                 % read noise (electrons)
values = n_sig + shot + read;                       % the N_trials readings

SNR_measured = mean(values)/std(values);
SNR_equation = n_sig/sqrt(n_sig + n_dark + n_read^2);

fprintf('SNR from %d simulated readings: %.1f\n', N_trials, SNR_measured);
fprintf('SNR from the lesson equation:      %.1f\n', SNR_equation);
