%% L03_stackup_montecarlo.m
% ASTRO 331, Lesson 3 (Requirements, Margins, and Budgets): Monte Carlo demo
%
% PURPOSE
%   Compare two ways of stacking uncertainties in a budget: worst case and
%   root-sum-square (RSS). A Monte Carlo simulation runs many random cases
%   and shows how often the total really passes each stacked value.
%
% MODEL (a missile-warning timeline; all numbers are assumed for class)
%   The time from launch to report is the sum of four steps:
%       detect + process + assess + deliver
%   Each step has an expected time and a random variation. The variation of
%   each step is normal, independent of the other steps, and e(i) is its
%   3-sigma value (so sigma = e/3).
%
%   t_nom = sum(t_step)             expected total time [s]
%   e_WC  = sum(abs(e))             worst-case stack of the variations [s]
%   e_RSS = sqrt(sum(e.^2))         root-sum-square stack of the variations [s]
%
% HOW TO USE
%   Run the script. Then change the inputs in SECTION 1 and run it again.
%   Try making one step's variation much larger than the others, or adding
%   more steps, and watch the gap between worst case and RSS.

clear; clc; close all;

%% SECTION 1: Inputs (one entry per step: detect, process, assess, deliver)
N       = 100000;            % number of random trials
t_step  = [22 18 30 3];      % expected time of each step [s]
e       = [ 8  4 10 1];      % 3-sigma variation of each step [s]
t_alloc = 90;                % time allocated to the four steps together [s]

%% SECTION 2: Stack the variations two ways
t_nom = sum(t_step);         % expected total time [s]
e_WC  = sum(abs(e));         % worst case: every step is late at the same time [s]
e_RSS = sqrt(sum(e.^2));     % RSS: independent random variations [s]
t_WC  = t_nom + e_WC;        % longest total time by worst case [s]
t_RSS = t_nom + e_RSS;       % longest total time by RSS [s]

%% SECTION 3: Draw random step times (one row per trial, one column per step)
n_step = length(t_step);                 % number of steps
sigma  = e/3;                            % standard deviation of each step [s]
t_rand = t_step + sigma.*randn(N, n_step);   % random time of each step [s]

%% SECTION 4: Add the steps of each trial to get its total time
t_total = sum(t_rand, 2);                % sum across the columns [s]

%% SECTION 5: Summarize
P_over_RSS   = mean(t_total > t_RSS);    % fraction of trials longer than the RSS value
P_over_WC    = mean(t_total > t_WC);     % fraction of trials longer than the worst case
P_over_alloc = mean(t_total > t_alloc);  % fraction of trials longer than the allocation

fprintf('Expected total time    = %.1f s\n', t_nom);
fprintf('RSS stack              = %.1f s  (expected + %.1f s)\n', t_RSS, e_RSS);
fprintf('Worst-case stack       = %.1f s  (expected + %.1f s)\n', t_WC, e_WC);
fprintf('Longest trial          = %.1f s\n', max(t_total));
fprintf('Trials over RSS value  = %.2f %%\n', 100*P_over_RSS);
fprintf('Trials over worst case = %.2f %%\n', 100*P_over_WC);
fprintf('Trials over allocation = %.3f %%\n', 100*P_over_alloc);

%% SECTION 6: Plot the distribution
figure;
histogram(t_total, 60); hold on;         % histogram of all trials
xline(t_nom,   '-',  'Expected');        % vertical reference lines
xline(t_RSS,   '-',  'RSS');
xline(t_alloc, '--', 'Allocation');
xline(t_WC,    '-',  'Worst case');
xlabel('Time from launch to report (s)');
ylabel('Number of trials');
title(sprintf('%.2f%% of trials exceed the RSS value', 100*P_over_RSS));
grid on;
