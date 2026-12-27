%% L11_collision_probability.m
% ASTRO 331, Lesson 11: Space Environment Effects and Radiation
%
% Probability of collision (Pc) for one close approach, found two ways:
%   1. A Monte Carlo simulation: draw many possible miss points and count
%      how many fall inside the collision circle.
%   2. The short equation from the lesson (slide 17).
%
% The picture: at the time of closest approach, look along the direction
% in which the other object flies past. In that view (the "encounter
% plane") our satellite sits at the origin, and tracking predicts that the
% other object will pass d_miss meters away. The prediction is uncertain,
% so the true miss point could be anywhere in a cloud around the predicted
% one. A collision happens if the true miss point is closer than R_HB,
% the combined radius of the two objects.
%
% Runs in MATLAB and in GNU Octave. No toolboxes are needed.

clear; clc; close all;

%% SECTION 1: Inputs (change these)
d_miss = 300;       % predicted miss distance (m)
sigma  = 150;       % position uncertainty, one standard deviation (m)
R_HB   = 10;        % combined hard-body radius of the two objects (m)
N      = 2000000;   % number of Monte Carlo trials

%% SECTION 2: Monte Carlo simulation
% randn draws from a normal (bell-shaped) distribution with a mean of 0
% and a standard deviation of 1. Multiplying by sigma gives the spread we
% want. The cloud is centered on the predicted miss point, (d_miss, 0).
x = d_miss + sigma*randn(N, 1);    % miss point, first direction (m)
y = sigma*randn(N, 1);             % miss point, second direction (m)

% Distance of each possible miss point from our satellite at the origin
miss = sqrt(x.^2 + y.^2);          % (m)

% A trial is a collision if the two objects overlap
hits  = sum(miss < R_HB);          % number of trials that collide
Pc_mc = hits/N;                    % probability of collision (unitless)

%% SECTION 3: The equation from the lesson
% Good when R_HB is much smaller than sigma, which it almost always is.
Pc_eq = (R_HB^2/(2*sigma^2))*exp(-d_miss^2/(2*sigma^2));

%% SECTION 4: Print the results
fprintf('Miss distance            = %.0f m\n', d_miss);
fprintf('Position uncertainty     = %.0f m\n', sigma);
fprintf('Hard-body radius         = %.0f m\n', R_HB);
fprintf('Trials                   = %d\n', N);
fprintf('Trials that collide      = %d\n', hits);
fprintf('Pc from the Monte Carlo  = %.2e\n', Pc_mc);
fprintf('Pc from the equation     = %.2e   (1 in %.0f)\n', Pc_eq, 1/Pc_eq);

% Compare with the two thresholds of the lesson
if Pc_eq >= 1e-4
    fprintf('At or above 1 in 10,000: plan a maneuver.\n');
elseif Pc_eq >= 1e-5
    fprintf('Between 1 in 100,000 and 1 in 10,000: watch, and ask for more tracking.\n');
else
    fprintf('Below 1 in 100,000: no action.\n');
end

%% SECTION 5: The same miss distance with better or worse tracking
% Sweep the uncertainty from 40 m to 4000 m and use the equation.
sigma_sweep = logspace(log10(40), log10(4000), 200);    % (m)
Pc_sweep = (R_HB^2./(2*sigma_sweep.^2)).*exp(-d_miss^2./(2*sigma_sweep.^2));

% The largest Pc that any uncertainty can give for this miss distance
Pc_max    = R_HB^2/(exp(1)*d_miss^2);
sigma_max = d_miss/sqrt(2);
fprintf('Largest possible Pc      = %.2e, when sigma = %.0f m\n', Pc_max, sigma_max);

figure;
loglog(sigma_sweep, Pc_sweep, 'b-', 'LineWidth', 2); hold on;
loglog(sigma, Pc_eq, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r');
loglog([40 4000], [1e-4 1e-4], 'r--');     % maneuver threshold
loglog([40 4000], [1e-5 1e-5], 'k--');     % watch threshold
axis([40 4000 1e-7 2e-3]);
grid on;
xlabel('Position uncertainty, sigma (m)');
ylabel('Probability of collision, Pc');
title('The same miss distance, tracked better or worse');
legend('equation', 'the inputs of Section 1', '1 in 10,000', '1 in 100,000', ...
       'Location', 'south');

%% SECTION 6: Picture of the encounter plane (first 2000 trials)
figure;
plot(x(1:2000), y(1:2000), 'b.'); hold on;
plot(0, 0, 'ro', 'MarkerSize', 8, 'MarkerFaceColor', 'r');     % our satellite
plot(d_miss, 0, 'kx', 'MarkerSize', 10, 'LineWidth', 2);       % predicted miss point
axis equal; grid on;
xlabel('Across the encounter plane (m)');
ylabel('(m)');
title('Possible miss points (blue), our satellite (red)');
