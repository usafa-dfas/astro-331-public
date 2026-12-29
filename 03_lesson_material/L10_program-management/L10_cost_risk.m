%% L10_cost_risk.m
% ASTRO 331, Lesson 10 (Program Management): cost-risk Monte Carlo demo
%
% PURPOSE
%   Find how sure we can be of a cost budget. Each element of the work
%   breakdown structure (WBS) has three cost estimates: the lowest credible
%   cost, the most likely cost, and the highest credible cost. A Monte Carlo
%   simulation draws a random cost for every element, adds them, and repeats.
%   The sorted totals make the S-curve, which gives the confidence level of
%   any budget.
%
% MODEL (a small satellite program; all numbers are assumed for class)
%   The cost of each element follows a triangular distribution: it is never
%   below the low value, never above the high value, and most often near
%   the most likely value. The elements are independent of each other.
%
%   C_point = sum(C_ml)                     sum of the most likely costs
%   confidence level of a budget            = share of trials at or under it
%   M       = (C_budget - C_point)/C_point  reserve as a fraction of C_point
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again.
%   Try a wider range on one element, or a higher confidence level.

clear; clc; close all;

%% SECTION 1: Inputs (one entry per WBS element, in million dollars)
N    = 20000;                               % number of random trials
%       mgmt  payload  bus   software  test  launch  ground
C_lo = [3.0   8.0      6.0   2.0       2.0   5.4     2.0];   % lowest credible cost
C_ml = [4.0  10.0      7.0   3.0       3.0   5.5     2.5];   % most likely cost
C_hi = [6.0  16.0     10.0   7.0       6.0   6.0     4.0];   % highest credible cost
CL   = 70;                                  % confidence level wanted for the budget [%]

%% SECTION 2: The point estimate
C_point = sum(C_ml);                        % sum of the most likely costs [million dollars]

%% SECTION 3: Draw a random cost for every element in every trial
% C_rand has one row per trial and one column per element.
% For each element, u is a random number between 0 and 1. The two formulas
% below turn u into a cost that follows the triangle: one formula for the
% rising side of the triangle (below the most likely cost) and one for the
% falling side (above it).
n_el   = length(C_ml);                      % number of elements
C_rand = zeros(N, n_el);                    % space for the random costs
for i = 1:n_el
    lo = C_lo(i);  ml = C_ml(i);  hi = C_hi(i);
    u  = rand(N, 1);                        % one random number per trial
    F  = (ml - lo)/(hi - lo);               % share of the triangle's area below ml
    c  = zeros(N, 1);                       % this element's cost in each trial
    below = (u < F);                        % trials that land below the most likely cost
    c(below)  = lo + sqrt(u(below)*(hi - lo)*(ml - lo));
    c(~below) = hi - sqrt((1 - u(~below))*(hi - lo)*(hi - ml));
    C_rand(:, i) = c;
end

%% SECTION 4: Add the elements of each trial to get its total cost
C_total = sum(C_rand, 2);                   % sum across the columns [million dollars]

%% SECTION 5: The S-curve and the confidence levels
C_sorted = sort(C_total);                   % totals from lowest to highest
conf     = (1:N)'/N*100;                    % share of trials at or under each total [%]

C_50     = C_sorted(round(0.50*N));         % half of the trials are at or under this cost
C_budget = C_sorted(round(CL/100*N));       % CL percent of the trials are at or under this cost
CL_point = 100*mean(C_total <= C_point);    % confidence level of the point estimate [%]
M        = (C_budget - C_point)/C_point;    % reserve needed to budget at CL [fraction]

fprintf('Sum of the most likely costs    = %.1f million dollars\n', C_point);
fprintf('Its confidence level            = %.1f %%\n', CL_point);
fprintf('Mean of all trials              = %.1f million dollars\n', mean(C_total));
fprintf('50%% confidence cost             = %.1f million dollars\n', C_50);
fprintf('%d%% confidence cost             = %.1f million dollars\n', CL, C_budget);
fprintf('Reserve to budget at %d%%        = %.1f %% of the point estimate\n', CL, 100*M);

%% SECTION 6: Plot the totals and the S-curve
figure;
subplot(2, 1, 1);
hist(C_total, 50);                          % how often each total came up
ylabel('Number of trials');
title('Total cost of all trials');
grid on;

subplot(2, 1, 2);
plot(C_sorted, conf, 'LineWidth', 2); hold on;
plot([C_point C_point],   [0 100], 'r--');                % the point estimate
plot([C_budget C_budget], [0 CL],  'k:');                 % the budget at CL
plot([min(C_sorted) C_budget], [CL CL], 'k:');
xlabel('Total cost (million dollars)');
ylabel('Confidence level (%)');
title(sprintf('S-curve: %.1f million dollars at %d%% confidence', C_budget, CL));
legend('S-curve', 'Sum of most likely costs', 'Location', 'southeast');
grid on;
